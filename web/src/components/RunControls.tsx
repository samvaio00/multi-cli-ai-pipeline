import { useState } from "react";
import type { Pipeline } from "../types";

export function RunControls({
  pipelines,
  onRun,
}: {
  pipelines: Pipeline[];
  onRun: (pipelineId: number, task: string) => void;
}) {
  const [pipelineId, setPipelineId] = useState<number>(pipelines[0]?.id ?? 0);
  const [task, setTask] = useState("");

  return (
    <div>
      <h3>Start Run</h3>
      <select value={pipelineId} onChange={(e) => setPipelineId(Number(e.target.value))}>
        {pipelines.map((p) => (
          <option key={p.id} value={p.id}>
            {p.name} ({p.project_path})
          </option>
        ))}
      </select>
      <textarea value={task} onChange={(e) => setTask(e.target.value)} placeholder="Describe the work..." rows={5} />
      <button disabled={!pipelineId || !task.trim()} onClick={() => onRun(pipelineId, task)}>
        Run Pipeline
      </button>
      <button
        disabled={!pipelineId}
        onClick={() => {
          const selected = pipelines.find((p) => p.id === pipelineId);
          if (selected) window.open(`file://${selected.project_path}`, "_blank");
        }}
      >
        Open Project Folder
      </button>
    </div>
  );
}
