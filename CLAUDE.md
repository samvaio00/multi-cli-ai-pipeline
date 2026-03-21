# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What This Is

Multi-CLI AI Pipeline — a local macOS app that orchestrates four AI CLI tools (Claude Code, Kimi Code, Gemini CLI, Codex CLI) to run multi-step processing pipelines against target repositories. FastAPI backend + React frontend + SQLite persistence.

## Development Commands

### Backend
```bash
source .venv/bin/activate
pip install -r requirements.txt
uvicorn app.main:app --reload --port 8000
```

### Frontend
```bash
npm run web:install    # install deps
npm run web:dev        # dev server on port 5173
npm run web:build      # production build
```

### Docker
```bash
docker build -t multi-cli-ai-pipeline .
docker run -p 8000:8000 multi-cli-ai-pipeline
```

### Tests
No test suite exists yet. No pytest or jest configuration.

## Architecture

### Backend (`app/`)

FastAPI app with SQLAlchemy ORM over SQLite (`data/app.db`, auto-created on startup).

**Execution flow:**
1. `POST /jobs/run` creates a `JobRun` and enqueues it to an in-process threading-based worker (`app/workers/job_worker.py`)
2. Worker calls `run_job()` in `app/services/runner.py`
3. For each enabled step: render prompt template → build CLI command via wrapper class → execute with `subprocess.Popen()` → capture output → update DB
4. Step failures cascade to job failure; retry via `POST /jobs/{id}/retry`

**Key relationships:** `PipelineDefinition` (1) → `JobRun` (N) → `StepRun` (N)

**CLI wrappers** (`app/services/cli/`): Each CLI extends `BaseCLI` with `is_available()`, `build_command()`, `parse_output()`. Command templates support variables: `{bin}`, `{prompt_file}`, `{project_path}`, `{output_file}`. Override per-CLI via env vars like `CLAUDE_COMMAND_TEMPLATE`.

**Prompt templates** (`pipelines/templates/`): Markdown files with `{{TASK}}`, `{{PROJECT_PATH}}`, `{{CLAUDE_PLAN}}`, `{{KIMI_ALT}}`, `{{GEMINI_REVIEW}}` placeholders. Editable via the `/files/templates` API endpoints. Rendered by `app/services/prompt_service.py`.

**Job artifacts:** Written to `runs/job_{id}/step_{idx}_{name}/` containing `input.md`, `output.md`, `stdout.log`, `stderr.log`, `meta.json`.

### Frontend (`web/`)

React 18 + Vite + TypeScript. Single-page app with polling-based updates (3s interval, no WebSocket).

- `App.tsx` is the state orchestrator
- `api.ts` wraps fetch calls to `http://127.0.0.1:8000`
- Types in `types.ts` mirror backend Pydantic schemas

### Cross-Cutting

- **CORS:** Permissive (`allow_origins=["*"]`), assumes local/trusted use
- **No authentication** — designed for local single-user operation
- **Path security:** File access restricted to `runs/` and `pipelines/` directories via `safe_resolve()` in `app/services/file_service.py`

## Environment

Copy `.env.example` to `.env`. Key variables:
- `DATABASE_URL` — SQLite path (default: `sqlite:///./data/app.db`)
- `RUNS_DIR` — job artifact directory (default: `./runs`)
- `*_CLI_BIN` — binary names for each CLI tool (defaults assume in PATH)
- `*_COMMAND_TEMPLATE` — optional per-CLI command template overrides
