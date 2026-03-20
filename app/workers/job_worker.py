from __future__ import annotations

import queue
import threading
from pathlib import Path

from app.config import settings
from app.db import SessionLocal
from app.services.runner import run_job


class JobWorker:
    def __init__(self) -> None:
        self._queue: queue.Queue[int] = queue.Queue()
        self._thread = threading.Thread(target=self._loop, daemon=True)
        self._started = False

    def start(self) -> None:
        if self._started:
            return
        Path(settings.runs_dir).mkdir(parents=True, exist_ok=True)
        self._thread.start()
        self._started = True

    def enqueue(self, job_id: int) -> None:
        self._queue.put(job_id)

    def _loop(self) -> None:
        while True:
            job_id = self._queue.get()
            db = SessionLocal()
            try:
                run_job(db, job_id)
            finally:
                db.close()
                self._queue.task_done()


job_worker = JobWorker()
