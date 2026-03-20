from pathlib import Path
from app.config import settings


def run_dir_for_job(job_id: int) -> str:
    return str((Path(settings.runs_dir) / f"job_{job_id}").resolve())
