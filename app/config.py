from pathlib import Path
from pydantic import BaseModel
from dotenv import load_dotenv
import os

load_dotenv()


class Settings(BaseModel):
    app_env: str = os.getenv("APP_ENV", "development")
    host: str = os.getenv("HOST", "127.0.0.1")
    port: int = int(os.getenv("PORT", "8000"))
    database_url: str = os.getenv("DATABASE_URL", "sqlite:///./data/app.db")
    runs_dir: str = os.getenv("RUNS_DIR", "./runs")
    default_poll_seconds: int = int(os.getenv("DEFAULT_POLL_SECONDS", "3"))

    claude_cli_bin: str = os.getenv("CLAUDE_CLI_BIN", "claude")
    kimi_cli_bin: str = os.getenv("KIMI_CLI_BIN", "kimi")
    gemini_cli_bin: str = os.getenv("GEMINI_CLI_BIN", "gemini")
    codex_cli_bin: str = os.getenv("CODEX_CLI_BIN", "codex")

    claude_command_template: str = os.getenv("CLAUDE_COMMAND_TEMPLATE", "")
    kimi_command_template: str = os.getenv("KIMI_COMMAND_TEMPLATE", "")
    gemini_command_template: str = os.getenv("GEMINI_COMMAND_TEMPLATE", "")
    codex_command_template: str = os.getenv("CODEX_COMMAND_TEMPLATE", "")


settings = Settings()

BASE_DIR = Path(__file__).resolve().parents[1]
