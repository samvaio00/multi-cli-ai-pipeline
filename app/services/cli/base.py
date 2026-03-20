from dataclasses import dataclass
from pathlib import Path
import shlex
import shutil


@dataclass
class StepCommandContext:
    prompt_file: Path
    project_path: Path
    output_file: Path


class BaseCLI:
    name: str = "base"
    binary: str = ""
    command_template: str = ""

    def is_available(self) -> bool:
        return shutil.which(self.binary) is not None

    def build_command(self, ctx: StepCommandContext) -> list[str]:
        if self.command_template.strip():
            rendered = self.command_template.format(
                bin=self.binary,
                prompt_file=str(ctx.prompt_file),
                project_path=str(ctx.project_path),
                output_file=str(ctx.output_file),
            )
            return shlex.split(rendered)
        return [self.binary, "--help"]

    def parse_output(self, stdout_text: str) -> str:
        return stdout_text.strip() + "\n"
