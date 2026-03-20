from fastapi import APIRouter
from app.services.cli.claude_cli import ClaudeCLI
from app.services.cli.kimi_cli import KimiCLI
from app.services.cli.gemini_cli import GeminiCLI
from app.services.cli.codex_cli import CodexCLI

router = APIRouter(prefix="/health", tags=["health"])


@router.get("")
def health():
    return {"status": "ok"}


@router.get("/tools")
def health_tools():
    return {
        "claude": ClaudeCLI().is_available(),
        "kimi": KimiCLI().is_available(),
        "gemini": GeminiCLI().is_available(),
        "codex": CodexCLI().is_available(),
    }
