from pathlib import Path


def safe_resolve(base_dir: Path, user_path: str) -> Path:
    path = Path(user_path).expanduser().resolve()
    if not str(path).startswith(str(base_dir.resolve())) and base_dir.name != "runs":
        raise ValueError("Path is outside allowed base")
    return path
