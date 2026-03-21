import SwiftUI

struct ModelAttribute: Identifiable {
    let id: String          // unique key
    let label: String       // display name
    let icon: String        // SF Symbol
    let keywords: [String]  // task keywords that trigger this attribute
}

struct AIModel: Identifiable {
    let id: String          // step name key e.g. "claude_plan"
    let name: String        // display name
    let icon: String        // SF Symbol
    let color: Color
    let role: String        // one-word role
    let strength: String    // primary strength summary
    let description: String // why it's assigned this step
    let attributes: [ModelAttribute]
}

let aiModels: [AIModel] = [
    AIModel(
        id: "claude_plan",
        name: "Claude",
        icon: "brain.head.profile",
        color: .orange,
        role: "Architect",
        strength: "Planning & Reasoning",
        description: "Excels at analyzing codebases, designing architecture, and producing structured implementation plans.",
        attributes: [
            ModelAttribute(
                id: "claude_architecture",
                label: "System Architecture",
                icon: "building.columns",
                keywords: ["architect", "design", "structure", "system", "organize", "layout", "schema", "database", "api design"]
            ),
            ModelAttribute(
                id: "claude_planning",
                label: "Implementation Planning",
                icon: "list.bullet.clipboard",
                keywords: ["plan", "roadmap", "strategy", "breakdown", "steps", "approach", "scope", "estimate"]
            ),
            ModelAttribute(
                id: "claude_complex_reasoning",
                label: "Complex Problem Solving",
                icon: "puzzlepiece.extension",
                keywords: ["complex", "algorithm", "logic", "optimize", "performance", "concurrency", "async", "state machine", "tricky"]
            ),
        ]
    ),
    AIModel(
        id: "kimi_alt",
        name: "Kimi",
        icon: "arrow.triangle.branch",
        color: .purple,
        role: "Explorer",
        strength: "Alternative Approaches",
        description: "Generates creative alternative solutions and highlights trade-offs the primary plan may miss.",
        attributes: [
            ModelAttribute(
                id: "kimi_alternatives",
                label: "Alternative Solutions",
                icon: "arrow.triangle.swap",
                keywords: ["alternative", "option", "compare", "trade-off", "versus", "which approach", "different way", "pros cons"]
            ),
            ModelAttribute(
                id: "kimi_refactoring",
                label: "Refactoring Strategy",
                icon: "arrow.3.trianglepath",
                keywords: ["refactor", "restructure", "rearchitect", "redesign", "clean up", "simplify", "decouple", "modular"]
            ),
            ModelAttribute(
                id: "kimi_performance",
                label: "Performance Optimization",
                icon: "gauge.with.dots.needle.67percent",
                keywords: ["performance", "optimize", "speed", "memory", "cache", "efficient", "scalable", "bottleneck", "profile"]
            ),
        ]
    ),
    AIModel(
        id: "gemini_review",
        name: "Gemini",
        icon: "eye.trianglebadge.exclamationmark",
        color: .blue,
        role: "Reviewer",
        strength: "Code Review & Analysis",
        description: "Thorough at finding gaps, edge cases, security issues, and validating plans against best practices.",
        attributes: [
            ModelAttribute(
                id: "gemini_code_review",
                label: "Code Review",
                icon: "magnifyingglass.circle",
                keywords: ["review", "audit", "check", "inspect", "quality", "standards", "best practice", "lint"]
            ),
            ModelAttribute(
                id: "gemini_security",
                label: "Security Auditing",
                icon: "lock.shield",
                keywords: ["security", "vulnerability", "injection", "xss", "auth", "permission", "sanitize", "encrypt", "owasp"]
            ),
            ModelAttribute(
                id: "gemini_bug_detection",
                label: "Bug Detection",
                icon: "ladybug",
                keywords: ["bug", "fix", "error", "crash", "fail", "broken", "wrong", "issue", "regression", "edge case", "troubleshoot", "debug"]
            ),
        ]
    ),
    AIModel(
        id: "codex_implement",
        name: "Codex",
        icon: "hammer",
        color: .green,
        role: "Builder",
        strength: "Implementation & Testing",
        description: "Strongest at translating plans into working code, writing tests, and executing file-level changes.",
        attributes: [
            ModelAttribute(
                id: "codex_implementation",
                label: "Code Implementation",
                icon: "chevron.left.forwardslash.chevron.right",
                keywords: ["implement", "build", "create", "add", "feature", "write code", "develop", "scaffold", "generate", "new file"]
            ),
            ModelAttribute(
                id: "codex_testing",
                label: "Test Writing",
                icon: "checkmark.seal",
                keywords: ["test", "unit test", "integration test", "coverage", "spec", "assert", "mock", "fixture", "tdd", "e2e"]
            ),
            ModelAttribute(
                id: "codex_debugging",
                label: "Debugging & Fixes",
                icon: "wrench.and.screwdriver",
                keywords: ["debug", "fix", "patch", "hotfix", "repair", "resolve", "workaround", "troubleshoot", "stack trace"]
            ),
        ]
    ),
]

func modelFor(stepName: String) -> AIModel? {
    aiModels.first { $0.id == stepName }
}

/// Analyzes the task description and returns which attributes each model matched on.
func matchedAttributes(for task: String) -> [(model: AIModel, matched: [ModelAttribute])] {
    let lower = task.lowercased()
    return aiModels.map { model in
        let matched = model.attributes.filter { attr in
            attr.keywords.contains { lower.contains($0) }
        }
        return (model: model, matched: matched)
    }
}

/// Returns recommended steps based on attribute matching against task keywords.
/// Always includes claude_plan. Other models are included if any of their attributes match.
/// If nothing specific matches, returns the full pipeline.
func recommendedSteps(for task: String) -> [String] {
    let lower = task.lowercased()
    if lower.trimmingCharacters(in: .whitespaces).isEmpty {
        return ["claude_plan", "kimi_alt", "gemini_review", "codex_implement"]
    }

    let matches = matchedAttributes(for: task)
    var steps: [String] = []

    // Claude always participates (planning is always useful)
    steps.append("claude_plan")

    // Include other models if they have matching attributes
    for (model, matched) in matches where model.id != "claude_plan" {
        if !matched.isEmpty {
            steps.append(model.id)
        }
    }

    // If only claude matched, fall back to full pipeline
    if steps.count == 1 {
        return ["claude_plan", "kimi_alt", "gemini_review", "codex_implement"]
    }

    // Preserve canonical order
    let order = ["claude_plan", "kimi_alt", "gemini_review", "codex_implement"]
    return order.filter { steps.contains($0) }
}
