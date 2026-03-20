import { useState } from "react";
import type { Job, StepRun } from "../types";
import { FileViewer } from "./FileViewer";

export function JobDetail({
  job,
  steps,
  onRetry,
  onCancel,
  onReadFile,
}: {
  job: Job | null;
  steps: StepRun[];
  onRetry: (id: number) => void;
  onCancel: (id: number) => void;
  onReadFile: (path: string) => Promise<string>;
}) {
  const [content, setContent] = useState<string>("");
  const [activePath, setActivePath] = useState<string>("");

  if (!job) return <div>Select a job to inspect step logs and files.</div>;

  return (
    <div>
      <h3>Job #{job.id}</h3>
      <div>Status: {job.status}</div>
      <div>Current step: {job.current_step || "-"}</div>
      <div>
        <button onClick={() => onRetry(job.id)} disabled={!["failed", "cancelled"].includes(job.status)}>
          Retry Failed Step(s)
        </button>
        <button onClick={() => onCancel(job.id)} disabled={["succeeded", "failed", "cancelled"].includes(job.status)}>
          Cancel
        </button>
      </div>

      {steps.map((s) => (
        <div key={s.id} style={{ border: "1px solid #ddd", marginTop: 10, padding: 8 }}>
          <div>
            {s.order_index}. {s.step_name} - {s.status}
          </div>
          <div>Exit: {s.exit_code ?? "-"}</div>
          <div style={{ display: "flex", gap: 8, marginTop: 8 }}>
            {[s.input_file, s.output_file, s.stdout_file, s.stderr_file].map((p) => (
              <button
                key={p}
                onClick={async () => {
                  setActivePath(p);
                  setContent(await onReadFile(p));
                }}
              >
                View {p.split("/").pop()}
              </button>
            ))}
          </div>
        </div>
      ))}

      {activePath && <FileViewer title={activePath} content={content} />}
    </div>
  );
}
