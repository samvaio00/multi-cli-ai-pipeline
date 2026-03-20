from datetime import datetime
from pathlib import Path

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session

from app.db import get_db
from app.models.job import JobRun, StepRun
from app.models.pipeline import PipelineDefinition
from app.schemas.job import JobRunCreate, JobRunOut, StepRunOut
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
    return db.query(StepRun).filter(StepRun.job_id == job_id).order_by(StepRun.order_index.asc()).all()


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
