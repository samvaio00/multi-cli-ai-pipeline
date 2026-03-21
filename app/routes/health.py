import threading
import subprocess
import shutil
from fastapi import APIRouter

router = APIRouter(prefix="/health", tags=["health"])

# Session-level tool status — populated by /health/check, read by /health/tools.
_tool_status: dict[str, dict] = {}
_check_lock = threading.Lock()

# CLI binary names and version commands
_CLI_DEFS = {
    "claude": {"bin": "claude", "args": ["--version"]},
    "kimi":   {"bin": "kimi",   "args": ["--version"]},
    "gemini": {"bin": "gemini", "args": ["--version"]},
    "codex":  {"bin": "codex",  "args": ["--version"]},
}


@router.get("")
def health():
    return {"status": "ok"}


@router.get("/tools")
def health_tools():
    """Return current tool status. If auth check has run, returns those results."""
    result = {}
    for name, defn in _CLI_DEFS.items():
        if name in _tool_status:
            result[name] = _tool_status[name]
        else:
            available = shutil.which(defn["bin"]) is not None
            result[name] = {"available": available, "ready": available, "error": None}
    return result


@router.post("/check")
def health_check():
    """Run --version for each CLI to verify it's installed and responsive.
    Fast and non-interactive. Results cached for the session."""
    results = {}

    def check_one(name: str, defn: dict):
        binary = defn["bin"]
        if not shutil.which(binary):
            status = {"available": False, "ready": False, "error": "Not installed"}
        else:
            try:
                result = subprocess.run(
                    [binary] + defn["args"],
                    capture_output=True, text=True, timeout=10,
                )
                if result.returncode == 0:
                    version = result.stdout.strip().split("\n")[0][:80]
                    status = {"available": True, "ready": True, "error": None, "version": version}
                else:
                    stderr = result.stderr.strip()[:200]
                    status = {"available": True, "ready": False, "error": stderr or f"Exit code {result.returncode}"}
            except subprocess.TimeoutExpired:
                status = {"available": True, "ready": False, "error": "Timed out"}
            except Exception as exc:
                status = {"available": True, "ready": False, "error": str(exc)[:200]}

        with _check_lock:
            _tool_status[name] = status
            results[name] = status

    threads = [threading.Thread(target=check_one, args=(n, d)) for n, d in _CLI_DEFS.items()]
    for t in threads:
        t.start()
    for t in threads:
        t.join(timeout=15)

    return _tool_status
