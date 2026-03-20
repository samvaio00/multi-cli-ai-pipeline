from app.config import settings
from app.services.cli.base import BaseCLI, StepCommandContext


class KimiCLI(BaseCLI):
    name = "kimi"
    binary = settings.kimi_cli_bin
    command_template = settings.kimi_command_template

    def build_command(self, ctx: StepCommandContext) -> list[str]:
        if self.command_template.strip():
            return super().build_command(ctx)
        # Adjust this default if your local Kimi CLI syntax differs.
        return [self.binary, "-p", str(ctx.prompt_file), "--cwd", str(ctx.project_path)]
