from __future__ import annotations

from datetime import datetime
from pathlib import Path
import json
import subprocess

from sqlalchemy.orm import Session

from app.models.job import ChatMessage, JobRun, StepRun
from app.models.pipeline import PipelineDefinition
from app.services.prompt_service import render_template
from app.services.cli.base import StepCommandContext
from app.services.cli.claude_cli import ClaudeCLI
from app.services.cli.kimi_cli import KimiCLI
from app.services.cli.gemini_cli import GeminiCLI
from app.services.cli.codex_cli import CodexCLI
from app.services.followup_service import is_question

DEFAULT_STEPS = ["claude_plan", "kimi_alt", "gemini_review", "codex_implement"]

STEP_SYNOPSIS = {
    "claude_plan": "Analyzing the codebase and creating an implementation plan…",
    "kimi_alt": "Exploring alternative approaches and trade-offs…",
    "gemini_review": "Reviewing the plan for gaps, edge cases, and security issues…",
    "codex_implement": "Implementing the changes and writing tests…",
}

FOLLOWUP_SYNOPSIS = {
    "claude_plan": "Answering your question…",
    "codex_implement": "Continuing implementation with your follow-up…",
}


def _get_cli(step_name: str):
    mapping = {
        "claude_plan": ClaudeCLI(),
        "kimi_alt": KimiCLI(),
        "gemini_review": GeminiCLI(),
        "codex_implement": CodexCLI(),
    }
    return mapping[step_name]


def _template_path(step_name: str, is_followup: bool = False, is_qa: bool = False) -> Path:
    """Pick the right template based on context."""
    if is_followup:
        if is_qa and step_name == "claude_plan":
            return Path("pipelines/templates/claude_answer.md")
        if step_name == "codex_implement":
            return Path("pipelines/templates/codex_continue.md")
    return Path("pipelines/templates") / f"{step_name}.md"


def _post_assistant_message(db: Session, job_id: int, content: str, step_round: int | None = None):
    msg = ChatMessage(job_id=job_id, role="assistant", content=content, step_round=step_round)
    db.add(msg)
    db.commit()


def run_job(db: Session, job_id: int) -> None:
    job = db.get(JobRun, job_id)
    if not job:
        return
    pipeline = db.get(PipelineDefinition, job.pipeline_id)
    if not pipeline:
        job.status = "failed"
        job.error_message = "Pipeline not found"
        _post_assistant_message(db, job_id, "Failed: pipeline not found.")
        db.commit()
        return

    project_path = Path(pipeline.project_path).expanduser().resolve()
    if not project_path.exists() or not project_path.is_dir():
        job.status = "failed"
        job.error_message = f"Invalid project path: {project_path}"
        job.finished_at = datetime.utcnow()
        _post_assistant_message(db, job_id, f"Failed: invalid project path `{project_path}`.")
        db.commit()
        return

    # Use override_steps if set (follow-up), otherwise use pipeline's enabled_steps
    if job.override_steps and job.override_steps.strip():
        override = [s.strip() for s in job.override_steps.split(",") if s.strip()]
        ordered_steps = [s for s in DEFAULT_STEPS if s in override]
        job.override_steps = ""  # Clear after use
        db.commit()
    else:
        steps = [s.strip() for s in pipeline.enabled_steps.split(",") if s.strip()]
        ordered_steps = [s for s in DEFAULT_STEPS if s in steps]

    if not ordered_steps:
        job.status = "failed"
        job.error_message = "No enabled steps in pipeline"
        job.finished_at = datetime.utcnow()
        _post_assistant_message(db, job_id, "Failed: no steps enabled in this pipeline.")
        db.commit()
        return

    # Determine the current round and index offset (for follow-up runs)
    existing_steps = db.query(StepRun).filter(StepRun.job_id == job_id).count()
    idx_offset = existing_steps
    is_followup = idx_offset > 0
    current_round_row = (
        db.query(ChatMessage.step_round)
        .filter(ChatMessage.job_id == job_id, ChatMessage.role == "user")
        .order_by(ChatMessage.step_round.desc())
        .first()
    )
    current_round = current_round_row[0] if current_round_row and current_round_row[0] else 1

    # For follow-ups, extract the latest user message to classify
    latest_followup = ""
    if is_followup:
        last_msg = (
            db.query(ChatMessage)
            .filter(ChatMessage.job_id == job_id, ChatMessage.role == "user")
            .order_by(ChatMessage.id.desc())
            .first()
        )
        latest_followup = last_msg.content if last_msg else ""
    is_qa = is_followup and is_question(latest_followup)

    job.status = "running"
    job.started_at = datetime.utcnow()
    db.commit()

    # Post a synopsis of what we're about to do
    if is_followup:
        synopsis_map = FOLLOWUP_SYNOPSIS if is_followup else STEP_SYNOPSIS
        step_names = [synopsis_map.get(s, STEP_SYNOPSIS.get(s, s)) for s in ordered_steps]
    else:
        step_names = [STEP_SYNOPSIS.get(s, s) for s in ordered_steps]
    synopsis = ("Continuing:\n" if is_followup else "Starting pipeline:\n") + "\n".join(f"  {i+1}. {s}" for i, s in enumerate(step_names))
    _post_assistant_message(db, job_id, synopsis, step_round=current_round)

    prior_outputs: dict[str, str] = {}

    # Gather outputs from previous rounds so templates have context
    for prev_step in (
        db.query(StepRun)
        .filter(StepRun.job_id == job_id, StepRun.status == "succeeded")
        .order_by(StepRun.order_index.asc())
        .all()
    ):
        out_path = Path(prev_step.output_file)
        if out_path.exists():
            prior_outputs[prev_step.step_name] = out_path.read_text(encoding="utf-8", errors="ignore")

    run_dir = Path(job.run_dir)
    run_dir.mkdir(parents=True, exist_ok=True)

    for idx, step_name in enumerate(ordered_steps, start=1):
        global_idx = idx_offset + idx
        job = db.get(JobRun, job_id)
        if not job or job.status == "cancelled":
            return
        job.current_step = step_name
        db.commit()

        step_dir = run_dir / f"step_{global_idx:02d}_{step_name}"
        step_dir.mkdir(parents=True, exist_ok=True)
        input_file = step_dir / "input.md"
        output_file = step_dir / "output.md"
        stdout_file = step_dir / "stdout.log"
        stderr_file = step_dir / "stderr.log"
        meta_file = step_dir / "meta.json"

        step = StepRun(
            job_id=job_id,
            step_name=step_name,
            order_index=global_idx,
            status="running",
            started_at=datetime.utcnow(),
            input_file=str(input_file),
            output_file=str(output_file),
            stdout_file=str(stdout_file),
            stderr_file=str(stderr_file),
        )
        db.add(step)
        db.commit()
        db.refresh(step)

        template_vars = {
            "TASK": job.task_text,
            "PROJECT_PATH": str(project_path),
            "CLAUDE_PLAN": prior_outputs.get("claude_plan", ""),
            "KIMI_ALT": prior_outputs.get("kimi_alt", ""),
            "GEMINI_REVIEW": prior_outputs.get("gemini_review", ""),
        }
        prompt = render_template(_template_path(step_name, is_followup=is_followup, is_qa=is_qa), template_vars)
        input_file.write_text(prompt, encoding="utf-8")

        cli = _get_cli(step_name)
        if not cli.is_available():
            step.status = "failed"
            step.error_message = f"Missing CLI binary: {cli.binary}"
            step.finished_at = datetime.utcnow()
            job.status = "failed"
            job.error_message = step.error_message
            job.finished_at = datetime.utcnow()
            _post_assistant_message(
                db, job_id,
                f"Step **{step_name}** failed: CLI `{cli.binary}` not found in PATH.",
                step_round=current_round,
            )
            db.commit()
            return

        cmd_ctx = StepCommandContext(prompt_file=input_file, project_path=project_path, output_file=output_file)
        command = cli.build_command(cmd_ctx)
        step.command = " ".join(command)
        db.commit()

        try:
            with open(stdout_file, "wb") as out_f, open(stderr_file, "wb") as err_f:
                proc = subprocess.Popen(command, cwd=str(project_path), stdout=out_f, stderr=err_f)
                proc.wait()
                step.exit_code = proc.returncode
        except Exception as exc:
            step.status = "failed"
            step.error_message = f"Launch error: {exc}"
            step.finished_at = datetime.utcnow()
            job.status = "failed"
            job.error_message = step.error_message
            job.finished_at = datetime.utcnow()
            _post_assistant_message(
                db, job_id,
                f"Step **{step_name}** failed to launch: {exc}",
                step_round=current_round,
            )
            db.commit()
            return

        stdout_text = stdout_file.read_text(encoding="utf-8", errors="ignore") if stdout_file.exists() else ""
        normalized = cli.parse_output(stdout_text)
        output_file.write_text(normalized, encoding="utf-8")

        meta_file.write_text(
            json.dumps(
                {
                    "step_name": step_name,
                    "command": command,
                    "exit_code": step.exit_code,
                    "round": current_round,
                    "finished_at": datetime.utcnow().isoformat(),
                },
                indent=2,
            ),
            encoding="utf-8",
        )

        if step.exit_code != 0:
            step.status = "failed"
            step.error_message = f"Command exited with code {step.exit_code}"
            step.finished_at = datetime.utcnow()
            job.status = "failed"
            job.error_message = step.error_message
            job.finished_at = datetime.utcnow()
            stderr_text = stderr_file.read_text(encoding="utf-8", errors="ignore").strip()[:200]
            _post_assistant_message(
                db, job_id,
                f"Step **{step_name}** failed (exit {step.exit_code}). {stderr_text}",
                step_round=current_round,
            )
            db.commit()
            return

        step.status = "succeeded"
        step.finished_at = datetime.utcnow()
        prior_outputs[step_name] = normalized
        db.commit()

        # Post a brief summary of what this step produced
        summary = normalized[:300].strip()
        if len(normalized) > 300:
            summary += "…"
        model_name = {"claude_plan": "Claude", "kimi_alt": "Kimi", "gemini_review": "Gemini", "codex_implement": "Codex"}.get(step_name, step_name)
        _post_assistant_message(
            db, job_id,
            f"**{model_name}** completed:\n{summary}",
            step_round=current_round,
        )

    job.status = "succeeded"
    job.current_step = ordered_steps[-1]
    job.finished_at = datetime.utcnow()
    db.commit()

    done_msg = "Done. Send a follow-up to continue or ask questions." if not is_followup else "Done."
    _post_assistant_message(db, job_id, done_msg, step_round=current_round)
