from pathlib import Path
from pydantic import BaseModel
from fastapi import APIRouter, HTTPException, Query
from fastapi.responses import FileResponse, PlainTextResponse

router = APIRouter(prefix="/files", tags=["files"])
class TemplateUpdate(BaseModel):
    name: str
    content: str



ROOT = Path(".").resolve()


def _allowed(path: Path) -> bool:
    allowed_roots = [Path("runs").resolve(), Path("pipelines").resolve()]
    return any(str(path).startswith(str(root)) for root in allowed_roots)


@router.get("/view")
def view_file(path: str = Query(...)):
    file_path = Path(path).expanduser().resolve()
    if not file_path.exists() or not file_path.is_file():
        raise HTTPException(status_code=404, detail="File not found")
    if not _allowed(file_path):
        raise HTTPException(status_code=403, detail="Path not allowed")
    text = file_path.read_text(encoding="utf-8", errors="ignore")
    return PlainTextResponse(text)


@router.get("/download")
def download_file(path: str = Query(...)):
    file_path = Path(path).expanduser().resolve()
    if not file_path.exists() or not file_path.is_file():
        raise HTTPException(status_code=404, detail="File not found")
    if not _allowed(file_path):
        raise HTTPException(status_code=403, detail="Path not allowed")
    return FileResponse(path=str(file_path), filename=file_path.name)


@router.get("/templates")
def list_templates():
    tdir = Path("pipelines/templates").resolve()
    if not tdir.exists():
        return {}
    out: dict[str, str] = {}
    for p in tdir.glob("*.md"):
        out[p.name] = p.read_text(encoding="utf-8", errors="ignore")
    return out


@router.post("/templates")
def save_template(payload: TemplateUpdate):
    allowed = {
        "claude_plan.md",
        "claude_answer.md",
        "kimi_alt.md",
        "gemini_review.md",
        "codex_implement.md",
        "codex_continue.md",
    }
    if payload.name not in allowed:
        raise HTTPException(status_code=400, detail="Template not allowed")
    path = (Path("pipelines/templates") / payload.name).resolve()
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(payload.content, encoding="utf-8")
    return {"ok": True}
