import { useState } from "react";

const ALL_STEPS = ["claude_plan", "kimi_alt", "gemini_review", "codex_implement"];

export function PipelineForm({
  onSubmit,
}: {
  onSubmit: (payload: { name: string; description: string; project_path: string; enabled_steps: string[] }) => void;
}) {
  const [name, setName] = useState("Default Pipeline");
  const [description, setDescription] = useState("Local multi-CLI orchestration pipeline");
  const [projectPath, setProjectPath] = useState("");
  const [enabled, setEnabled] = useState<string[]>([...ALL_STEPS]);

  return (
    <div>
      <h3>Create / Update Pipeline</h3>
      <input value={name} onChange={(e) => setName(e.target.value)} placeholder="Name" />
      <input value={description} onChange={(e) => setDescription(e.target.value)} placeholder="Description" />
      <input value={projectPath} onChange={(e) => setProjectPath(e.target.value)} placeholder="/path/to/project" />
      <div>
        {ALL_STEPS.map((s) => (
          <label key={s} style={{ marginRight: 12 }}>
            <input
              type="checkbox"
              checked={enabled.includes(s)}
              onChange={(e) =>
                setEnabled((prev) => (e.target.checked ? [...prev, s] : prev.filter((x) => x !== s)))
              }
            />
            {s}
          </label>
        ))}
      </div>
      <button onClick={() => onSubmit({ name, description, project_path: projectPath, enabled_steps: enabled })}>
        Save Pipeline
      </button>
    </div>
  );
}
