"""Classify follow-up messages and decide which steps to run."""

import re

# Patterns that indicate a question rather than a coding command
_QUESTION_PATTERNS = [
    r"^\s*(what|why|how|where|when|which|who|can you explain|could you explain|tell me|describe|is it|are there|does it|do we|should I|would it)",
    r"\?\s*$",
    r"^\s*(explain|summarize|clarify|elaborate|what's the|what is the|how does|how do|why does|why do|list the|show me)",
]

_QUESTION_RES = [re.compile(p, re.IGNORECASE | re.MULTILINE) for p in _QUESTION_PATTERNS]


def is_question(text: str) -> bool:
    """Return True if the follow-up looks like a question, not a coding command."""
    stripped = text.strip()
    # Short messages ending with ? are almost always questions
    if stripped.endswith("?"):
        return True
    for pattern in _QUESTION_RES:
        if pattern.search(stripped):
            return True
    return False


def follow_up_steps(text: str, available_steps: list[str]) -> list[str]:
    """Decide which steps to run for a follow-up message.

    - Questions → claude_plan only (for answering)
    - Coding follow-ups → codex_implement only (to continue building)
    - If codex not available, fall back to claude_plan
    """
    if is_question(text):
        if "claude_plan" in available_steps:
            return ["claude_plan"]
        return available_steps[:1]  # fallback to first available

    # Coding continuation
    if "codex_implement" in available_steps:
        return ["codex_implement"]
    if "claude_plan" in available_steps:
        return ["claude_plan"]
    return available_steps[:1]
