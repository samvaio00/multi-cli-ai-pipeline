from app.config import settings
from app.services.cli.base import BaseCLI, StepCommandContext


class GeminiCLI(BaseCLI):
    name = "gemini"
    binary = settings.gemini_cli_bin
    command_template = settings.gemini_command_template

    def build_command(self, ctx: StepCommandContext) -> list[str]:
        if self.command_template.strip():
            return super().build_command(ctx)
        # Adjust this default if your local Gemini CLI syntax differs.
        prompt_text = ctx.prompt_file.read_text(encoding="utf-8")
        return [self.binary, "-p", prompt_text]
