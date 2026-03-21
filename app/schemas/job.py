from datetime import datetime
from pydantic import BaseModel


class JobRunCreate(BaseModel):
    pipeline_id: int
    task_text: str


class JobRunUpdate(BaseModel):
    task_text: str


class StepRunOut(BaseModel):
    id: int
    job_id: int
    step_name: str
    order_index: int
    status: str
    started_at: datetime | None
    finished_at: datetime | None
    command: str
    input_file: str
    output_file: str
    stdout_file: str
    stderr_file: str
    exit_code: int | None
    error_message: str

    class Config:
        from_attributes = True


class JobRunOut(BaseModel):
    id: int
    pipeline_id: int
    task_text: str
    status: str
    current_step: str
    created_at: datetime
    started_at: datetime | None
    finished_at: datetime | None
    error_message: str
    run_dir: str

    class Config:
        from_attributes = True


class ChatMessageCreate(BaseModel):
    content: str


class ChatMessageOut(BaseModel):
    id: int
    job_id: int
    role: str
    content: str
    created_at: datetime
    step_round: int | None

    class Config:
        from_attributes = True
