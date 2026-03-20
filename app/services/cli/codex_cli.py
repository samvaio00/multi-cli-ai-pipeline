from app.config import settings
from app.services.cli.base import BaseCLI, StepCommandContext


class CodexCLI(BaseCLI):
    name = "codex"
    binary = settings.codex_cli_bin
    command_template = settings.codex_command_template

    def build_command(self, ctx: StepCommandContext) -> list[str]:
        if self.command_template.strip():
            return super().build_command(ctx)
        # Adjust this default if your local Codex CLI syntax differs.
        return [self.binary, "exec", str(ctx.prompt_file), "--cwd", str(ctx.project_path)]
