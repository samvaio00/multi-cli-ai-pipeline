from datetime import datetime
from pathlib import Path

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session

from app.db import get_db
from app.models.job import ChatMessage, JobRun, StepRun
from app.models.pipeline import PipelineDefinition
from app.schemas.job import (
    ChatMessageCreate,
    ChatMessageOut,
    JobRunCreate,
    JobRunOut,
    JobRunUpdate,
    StepRunOut,
)
from app.services.followup_service import follow_up_steps, is_question
from app.services.pipeline_service import run_dir_for_job
from app.workers.job_worker import job_worker

router = APIRouter(prefix="/jobs", tags=["jobs"])


@router.post("/run", response_model=JobRunOut)
def run_job(payload: JobRunCreate, db: Session = Depends(get_db)):
    pipeline = db.get(PipelineDefinition, payload.pipeline_id)
    if not pipeline:
        raise HTTPException(status_code=404, detail="Pipeline not found")

    job = JobRun(
        pipeline_id=payload.pipeline_id,
        task_text=payload.task_text,
        status="queued",
        current_step="",
        run_dir="pending",
    )
    db.add(job)
    db.commit()
    db.refresh(job)
    job.run_dir = run_dir_for_job(job.id)
    Path(job.run_dir).mkdir(parents=True, exist_ok=True)
    db.commit()
    db.refresh(job)

    # Record the initial user message
    msg = ChatMessage(job_id=job.id, role="user", content=payload.task_text, step_round=1)
    db.add(msg)
    db.commit()

    job_worker.enqueue(job.id)
    return job


@router.get("", response_model=list[JobRunOut])
def list_jobs(db: Session = Depends(get_db)):
    return db.query(JobRun).order_by(JobRun.id.desc()).all()


@router.get("/{job_id}", response_model=JobRunOut)
def get_job(job_id: int, db: Session = Depends(get_db)):
    job = db.get(JobRun, job_id)
    if not job:
        raise HTTPException(status_code=404, detail="Job not found")
    return job


@router.get("/{job_id}/steps", response_model=list[StepRunOut])
def get_steps(job_id: int, db: Session = Depends(get_db)):
    return (
        db.query(StepRun)
        .filter(StepRun.job_id == job_id)
        .order_by(StepRun.order_index.asc())
        .all()
    )


# --- Chat messages ---

@router.get("/{job_id}/messages", response_model=list[ChatMessageOut])
def get_messages(job_id: int, db: Session = Depends(get_db)):
    return (
        db.query(ChatMessage)
        .filter(ChatMessage.job_id == job_id)
        .order_by(ChatMessage.id.asc())
        .all()
    )


@router.post("/{job_id}/messages", response_model=ChatMessageOut)
def send_message(job_id: int, payload: ChatMessageCreate, db: Session = Depends(get_db)):
    """Send a follow-up message to a job.

    - Questions are answered by Claude only (no code changes).
    - Coding follow-ups run only the implementation step, continuing from prior context.
    """
    job = db.get(JobRun, job_id)
    if not job:
        raise HTTPException(status_code=404, detail="Job not found")
    if job.status in {"running", "queued"}:
        raise HTTPException(status_code=400, detail="Job is still running")

    pipeline = db.get(PipelineDefinition, job.pipeline_id)
    available = [s.strip() for s in (pipeline.enabled_steps.split(",") if pipeline else [])]

    # Determine the next round number
    last_round = (
        db.query(ChatMessage.step_round)
        .filter(ChatMessage.job_id == job_id, ChatMessage.step_round.isnot(None))
        .order_by(ChatMessage.step_round.desc())
        .first()
    )
    next_round = (last_round[0] + 1) if last_round and last_round[0] else 2

    # Classify and pick steps
    steps_to_run = follow_up_steps(payload.content, available)

    # Save user message
    msg = ChatMessage(
        job_id=job_id, role="user", content=payload.content, step_round=next_round
    )
    db.add(msg)

    # Append follow-up to task text so templates have full context
    job.task_text = job.task_text + "\n\n--- Follow-up ---\n" + payload.content
    job.status = "queued"
    job.current_step = ""
    job.error_message = ""
    job.started_at = None
    job.finished_at = None
    job.override_steps = ",".join(steps_to_run)
    db.commit()
    db.refresh(msg)

    job_worker.enqueue(job.id)
    return msg


# --- Edit / Redo / Retry / Cancel ---

@router.put("/{job_id}", response_model=JobRunOut)
def update_job(job_id: int, payload: JobRunUpdate, db: Session = Depends(get_db)):
    job = db.get(JobRun, job_id)
    if not job:
        raise HTTPException(status_code=404, detail="Job not found")
    if job.status in {"running", "queued"}:
        raise HTTPException(status_code=400, detail="Cannot edit a running/queued job")
    job.task_text = payload.task_text
    db.commit()
    db.refresh(job)
    return job


@router.post("/{job_id}/redo", response_model=JobRunOut)
def redo_job(
    job_id: int, payload: JobRunUpdate | None = None, db: Session = Depends(get_db)
):
    """Clone a job (optionally with edited task text) and re-run it."""
    original = db.get(JobRun, job_id)
    if not original:
        raise HTTPException(status_code=404, detail="Job not found")
    pipeline = db.get(PipelineDefinition, original.pipeline_id)
    if not pipeline:
        raise HTTPException(status_code=404, detail="Pipeline not found")

    task = (
        payload.task_text
        if payload and payload.task_text.strip()
        else original.task_text
    )
    new_job = JobRun(
        pipeline_id=original.pipeline_id,
        task_text=task,
        status="queued",
        current_step="",
        run_dir="pending",
    )
    db.add(new_job)
    db.commit()
    db.refresh(new_job)
    new_job.run_dir = run_dir_for_job(new_job.id)
    Path(new_job.run_dir).mkdir(parents=True, exist_ok=True)
    db.commit()
    db.refresh(new_job)

    msg = ChatMessage(job_id=new_job.id, role="user", content=task, step_round=1)
    db.add(msg)
    db.commit()

    job_worker.enqueue(new_job.id)
    return new_job


@router.post("/{job_id}/retry", response_model=JobRunOut)
def retry_job(job_id: int, db: Session = Depends(get_db)):
    job = db.get(JobRun, job_id)
    if not job:
        raise HTTPException(status_code=404, detail="Job not found")
    if job.status not in {"failed", "cancelled"}:
        raise HTTPException(status_code=400, detail="Only failed/cancelled jobs can be retried")
    db.query(StepRun).filter(StepRun.job_id == job.id).delete()
    job.status = "queued"
    job.current_step = ""
    job.error_message = ""
    job.started_at = None
    job.finished_at = None
    db.commit()
    job_worker.enqueue(job.id)
    db.refresh(job)
    return job


@router.post("/{job_id}/cancel", response_model=JobRunOut)
def cancel_job(job_id: int, db: Session = Depends(get_db)):
    job = db.get(JobRun, job_id)
    if not job:
        raise HTTPException(status_code=404, detail="Job not found")
    if job.status in {"succeeded", "failed", "cancelled"}:
        return job
    job.status = "cancelled"
    job.finished_at = datetime.utcnow()
    db.commit()
    db.refresh(job)
    return job
