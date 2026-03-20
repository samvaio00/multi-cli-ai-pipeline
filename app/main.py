from pathlib import Path
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.db import Base, engine
from app.models import job as _job_models  # noqa: F401
from app.models import pipeline as _pipe_models  # noqa: F401
from app.routes.health import router as health_router
from app.routes.pipelines import router as pipelines_router
from app.routes.jobs import router as jobs_router
from app.routes.files import router as files_router
from app.workers.job_worker import job_worker

app = FastAPI(title="Multi-CLI AI Pipeline")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.on_event("startup")
def startup():
    Path("data").mkdir(parents=True, exist_ok=True)
    Path("runs").mkdir(parents=True, exist_ok=True)
    Base.metadata.create_all(bind=engine)
    job_worker.start()


app.include_router(health_router)
app.include_router(pipelines_router)
app.include_router(jobs_router)
app.include_router(files_router)
