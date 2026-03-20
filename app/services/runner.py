from __future__ import annotations

from datetime import datetime
from pathlib import Path
import json
import subprocess

from sqlalchemy.orm import Session

from app.models.job import JobRun, StepRun
from app.models.pipeline import PipelineDefinition
from app.services.prompt_service import render_template
from app.services.cli.base import StepCommandContext
from app.services.cli.claude_cli import ClaudeCLI
from app.services.cli.kimi_cli import KimiCLI
from app.services.cli.gemini_cli import GeminiCLI
from app.services.cli.codex_cli import CodexCLI

DEFAULT_STEPS = ["claude_plan", "kimi_alt", "gemini_review", "codex_implement"]


def _get_cli(step_name: str):
    mapping = {
        "claude_plan": ClaudeCLI(),
        "kimi_alt": KimiCLI(),
        "gemini_review": GeminiCLI(),
        "codex_implement": CodexCLI(),
    }
    return mapping[step_name]


def _template_path(step_name: str) -> Path:
    return Path("pipelines/templates") / f"{step_name}.md"


def run_job(db: Session, job_id: int) -> None:
    job = db.get(JobRun, job_id)
    if not job:
        return
    pipeline = db.get(PipelineDefinition, job.pipeline_id)
    if not pipeline:
        job.status = "failed"
        job.error_message = "Pipeline not found"
        db.commit()
        return

    project_path = Path(pipeline.project_path).expanduser().resolve()
    if not project_path.exists() or not project_path.is_dir():
        job.status = "failed"
        job.error_message = f"Invalid project path: {project_path}"
        job.finished_at = datetime.utcnow()
        db.commit()
        return

    steps = [s.strip() for s in pipeline.enabled_steps.split(",") if s.strip()]
    ordered_steps = [s for s in DEFAULT_STEPS if s in steps]
    if not ordered_steps:
        job.status = "failed"
        job.error_message = "No enabled steps in pipeline"
        job.finished_at = datetime.utcnow()
        db.commit()
        return

    job.status = "running"
    job.started_at = datetime.utcnow()
    db.commit()

    prior_outputs: dict[str, str] = {}
    run_dir = Path(job.run_dir)
    run_dir.mkdir(parents=True, exist_ok=True)

    for idx, step_name in enumerate(ordered_steps, start=1):
        job = db.get(JobRun, job_id)
        if not job or job.status == "cancelled":
            return
        job.current_step = step_name
        db.commit()

        step_dir = run_dir / f"step_{idx:02d}_{step_name}"
        step_dir.mkdir(parents=True, exist_ok=True)
        input_file = step_dir / "input.md"
        output_file = step_dir / "output.md"
        stdout_file = step_dir / "stdout.log"
        stderr_file = step_dir / "stderr.log"
        meta_file = step_dir / "meta.json"

        step = StepRun(
            job_id=job_id,
            step_name=step_name,
            order_index=idx,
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
        prompt = render_template(_template_path(step_name), template_vars)
        input_file.write_text(prompt, encoding="utf-8")

        cli = _get_cli(step_name)
        if not cli.is_available():
            step.status = "failed"
            step.error_message = f"Missing CLI binary: {cli.binary}"
            step.finished_at = datetime.utcnow()
            job.status = "failed"
            job.error_message = step.error_message
            job.finished_at = datetime.utcnow()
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
            db.commit()
            return

        step.status = "succeeded"
        step.finished_at = datetime.utcnow()
        prior_outputs[step_name] = normalized
        db.commit()

    job.status = "succeeded"
    job.current_step = ordered_steps[-1]
    job.finished_at = datetime.utcnow()
    db.commit()
