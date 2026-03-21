from app.config import settings
from app.services.cli.base import BaseCLI, StepCommandContext


class ClaudeCLI(BaseCLI):
    name = "claude"
    binary = settings.claude_cli_bin
    command_template = settings.claude_command_template

    def build_command(self, ctx: StepCommandContext) -> list[str]:
        if self.command_template.strip():
            return super().build_command(ctx)
        # Adjust this default if your local Claude CLI syntax differs.
        prompt_text = ctx.prompt_file.read_text(encoding="utf-8")
        return [self.binary, "-p", prompt_text, "--print"]
