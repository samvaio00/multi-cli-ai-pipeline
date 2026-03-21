from datetime import datetime
from sqlalchemy import DateTime, ForeignKey, Integer, String, Text
from sqlalchemy.orm import Mapped, mapped_column, relationship
from app.db import Base


class JobRun(Base):
    __tablename__ = "job_runs"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, index=True)
    pipeline_id: Mapped[int] = mapped_column(ForeignKey("pipeline_definitions.id"), nullable=False)
    task_text: Mapped[str] = mapped_column(Text, default="", nullable=False)
    status: Mapped[str] = mapped_column(String(30), default="queued")
    current_step: Mapped[str] = mapped_column(String(120), default="")
    created_at: Mapped[datetime] = mapped_column(DateTime, default=datetime.utcnow)
    started_at: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)
    finished_at: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)
    error_message: Mapped[str] = mapped_column(Text, default="", nullable=False)
    run_dir: Mapped[str] = mapped_column(String(600), nullable=False)
    override_steps: Mapped[str] = mapped_column(Text, default="", nullable=False)

    pipeline = relationship("PipelineDefinition", back_populates="jobs")
    steps = relationship("StepRun", back_populates="job", cascade="all, delete-orphan")
    messages = relationship("ChatMessage", back_populates="job", cascade="all, delete-orphan")


class StepRun(Base):
    __tablename__ = "step_runs"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, index=True)
    job_id: Mapped[int] = mapped_column(ForeignKey("job_runs.id"), nullable=False)
    step_name: Mapped[str] = mapped_column(String(120), nullable=False)
    order_index: Mapped[int] = mapped_column(Integer, nullable=False)
    status: Mapped[str] = mapped_column(String(30), default="pending")
    started_at: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)
    finished_at: Mapped[datetime | None] = mapped_column(DateTime, nullable=True)
    command: Mapped[str] = mapped_column(Text, default="", nullable=False)
    input_file: Mapped[str] = mapped_column(String(600), default="", nullable=False)
    output_file: Mapped[str] = mapped_column(String(600), default="", nullable=False)
    stdout_file: Mapped[str] = mapped_column(String(600), default="", nullable=False)
    stderr_file: Mapped[str] = mapped_column(String(600), default="", nullable=False)
    exit_code: Mapped[int | None] = mapped_column(Integer, nullable=True)
    error_message: Mapped[str] = mapped_column(Text, default="", nullable=False)

    job = relationship("JobRun", back_populates="steps")


class ChatMessage(Base):
    __tablename__ = "chat_messages"

    id: Mapped[int] = mapped_column(Integer, primary_key=True, index=True)
    job_id: Mapped[int] = mapped_column(ForeignKey("job_runs.id"), nullable=False)
    role: Mapped[str] = mapped_column(String(20), nullable=False)  # "user" or "assistant"
    content: Mapped[str] = mapped_column(Text, default="", nullable=False)
    created_at: Mapped[datetime] = mapped_column(DateTime, default=datetime.utcnow)
    # For assistant messages, optionally link to a step round
    step_round: Mapped[int | None] = mapped_column(Integer, nullable=True)

    job = relationship("JobRun", back_populates="messages")
