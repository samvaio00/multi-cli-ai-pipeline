from datetime import datetime
from sqlalchemy import DateTime, Integer, String, Text
from sqlalchemy.orm import Mapped, mapped_column, relationship
from app.db import Base


class PipelineDefinition(Base):
    __tablename__ = "pipeline_definitions"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, index=True)
    name: Mapped[str] = mapped_column(String(120), nullable=False)
    description: Mapped[str] = mapped_column(Text, default="", nullable=False)
    project_path: Mapped[str] = mapped_column(String(500), nullable=False)
    enabled_steps: Mapped[str] = mapped_column(Text, default="claude_plan,kimi_alt,gemini_review,codex_implement")
    created_at: Mapped[datetime] = mapped_column(DateTime, default=datetime.utcnow)
    updated_at: Mapped[datetime] = mapped_column(DateTime, default=datetime.utcnow, onupdate=datetime.utcnow)

    jobs = relationship("JobRun", back_populates="pipeline")
