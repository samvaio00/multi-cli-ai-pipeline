# Multi-CLI AI Pipeline

Local orchestration app for macOS that runs:

1. Claude Code
2. Kimi Code
3. Gemini CLI
4. Codex CLI

This app assumes all four CLIs are already installed and already authenticated locally.

## Stack

- Backend: FastAPI + SQLAlchemy + SQLite
- Worker: in-process background queue + subprocess jobs
- Frontend: React + Vite + TypeScript
- Storage: local `data/app.db`
- Run artifacts: local `runs/`

## Project Layout

- `app/`: backend source
- `pipelines/templates/`: editable markdown prompt templates
- `runs/`: per-job outputs/logs
- `web/`: React app
- `data/`: SQLite DB location

## Install

### Backend

```bash
cd multi-cli-ai-pipeline
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env
```

### Frontend

```bash
npm run web:install
```

## Run

### Start backend

```bash
cd multi-cli-ai-pipeline
source .venv/bin/activate
uvicorn app.main:app --reload --port 8000
```

### Start frontend

```bash
cd multi-cli-ai-pipeline
npm run web:dev
```

Open the UI at `http://127.0.0.1:5173`.

## Background Job System

- `POST /jobs/run` creates a `JobRun` row and returns immediately.
- Worker thread (`app/workers/job_worker.py`) dequeues jobs in the background.
- Each step runs via `subprocess.Popen(...)` and writes:
  - `input.md`
  - `output.md`
  - `stdout.log`
  - `stderr.log`
  - `meta.json`
- Job and step status are persisted to SQLite through the full lifecycle.

## Runs Folder Structure

```text
runs/
  job_<id>/
    step_01_claude_plan/
      input.md
      output.md
      stdout.log
      stderr.log
      meta.json
```

## CLI Detection

- Check `GET /health/tools`
- UI top bar also shows detection status for `claude`, `kimi`, `gemini`, `codex`

## First Pipeline Run

1. Create pipeline in UI:
   - Name
   - Project path (target repo you want tools to work in)
   - Enabled steps
2. Enter task text and run pipeline.
3. Watch status in Jobs.
4. Open Job details to inspect step files and logs.
5. Retry failed runs with the retry action.

## Command Builder Customization (important)

CLI flag syntax can vary by local version. All command building is centralized in:

- `app/services/cli/base.py`
- `app/services/cli/claude_cli.py`
- `app/services/cli/kimi_cli.py`
- `app/services/cli/gemini_cli.py`
- `app/services/cli/codex_cli.py`

You can customize in two ways:

1. Edit defaults in those Python files.
2. Set environment templates in `.env`:
   - `CLAUDE_COMMAND_TEMPLATE`
   - `KIMI_COMMAND_TEMPLATE`
   - `GEMINI_COMMAND_TEMPLATE`
   - `CODEX_COMMAND_TEMPLATE`

Template placeholders:

- `{bin}`
- `{prompt_file}`
- `{project_path}`
- `{output_file}`

Example:

```text
CLAUDE_COMMAND_TEMPLATE={bin} -p {prompt_file} --cwd {project_path}
```

## Prompt Templates

Editable template files:

- `pipelines/templates/claude_plan.md`
- `pipelines/templates/kimi_alt.md`
- `pipelines/templates/gemini_review.md`
- `pipelines/templates/codex_implement.md`

Supported placeholders:

- `{{TASK}}`
- `{{PROJECT_PATH}}`
- `{{CLAUDE_PLAN}}`
- `{{KIMI_ALT}}`
- `{{GEMINI_REVIEW}}`

## API Endpoints

- `GET /health`
- `GET /health/tools`
- `GET /pipelines`
- `POST /pipelines`
- `GET /pipelines/{id}`
- `PUT /pipelines/{id}`
- `POST /jobs/run`
- `GET /jobs`
- `GET /jobs/{id}`
- `POST /jobs/{id}/retry`
- `POST /jobs/{id}/cancel`
- `GET /jobs/{id}/steps`
- `GET /files/view?path=...`
- `GET /files/download?path=...`
