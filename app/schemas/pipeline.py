from datetime import datetime
from pydantic import BaseModel


class PipelineBase(BaseModel):
    name: str
    description: str = ""
    project_path: str
    enabled_steps: list[str]


class PipelineCreate(PipelineBase):
    pass


class PipelineUpdate(PipelineBase):
    pass


class PipelineOut(PipelineBase):
    id: int
    created_at: datetime
    updated_at: datetime

    class Config:
        from_attributes = True
