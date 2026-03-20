import { useEffect, useMemo, useState } from "react";
import { api } from "./api";
import type { Job, Pipeline, StepRun } from "./types";
import { PipelineForm } from "./components/PipelineForm";
import { RunControls } from "./components/RunControls";
import { JobList } from "./components/JobList";
import { JobDetail } from "./components/JobDetail";
import { StepEditor } from "./components/StepEditor";

export default function App() {
  const [pipelines, setPipelines] = useState<Pipeline[]>([]);
  const [jobs, setJobs] = useState<Job[]>([]);
  const [selectedJobId, setSelectedJobId] = useState<number | undefined>();
  const [steps, setSteps] = useState<StepRun[]>([]);
  const [tools, setTools] = useState<Record<string, boolean>>({});
  const [templates, setTemplates] = useState<Record<string, string>>({});

  const selectedJob = useMemo(() => jobs.find((j) => j.id === selectedJobId) || null, [jobs, selectedJobId]);

  async function refresh() {
    const [p, j, t, tmpls] = await Promise.all([
      api.listPipelines(),
      api.listJobs(),
      api.tools(),
      fetch("http://127.0.0.1:8000/files/templates").then((r) => r.json()),
    ]);
    setPipelines(p);
    setJobs(j);
    setTools(t);
    setTemplates(tmpls);
    if (selectedJobId) {
      setSteps(await api.getJobSteps(selectedJobId));
    }
  }

  useEffect(() => {
    refresh().catch(console.error);
    const timer = setInterval(() => refresh().catch(console.error), 3000);
    return () => clearInterval(timer);
  }, [selectedJobId]);

  return (
    <div style={{ maxWidth: 1200, margin: "0 auto", fontFamily: "sans-serif", padding: 12 }}>
      <h1>Multi-CLI AI Pipeline</h1>
      <div style={{ marginBottom: 10 }}>
        Tool health:{" "}
        {["claude", "kimi", "gemini", "codex"].map((k) => (
          <span key={k} style={{ marginRight: 10 }}>
            {k}:{tools[k] ? "ok" : "missing"}
          </span>
        ))}
      </div>

      <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 16 }}>
        <PipelineForm onSubmit={async (payload) => { await api.createPipeline(payload); await refresh(); }} />
        <RunControls pipelines={pipelines} onRun={async (pid, task) => { await api.runJob(pid, task); await refresh(); }} />
      </div>

      <div style={{ marginTop: 16 }}>
        <StepEditor
          templates={templates}
          onSave={async (name, content) => {
            await fetch("http://127.0.0.1:8000/files/templates", {
              method: "POST",
              headers: { "Content-Type": "application/json" },
              body: JSON.stringify({ name, content }),
            });
            await refresh();
          }}
        />
      </div>

      <div style={{ display: "grid", gridTemplateColumns: "1fr 1fr", gap: 16, marginTop: 16 }}>
        <JobList jobs={jobs} selectedId={selectedJobId} onSelect={setSelectedJobId} />
        <JobDetail
          job={selectedJob}
          steps={steps}
          onRetry={async (id) => { await api.retryJob(id); await refresh(); }}
          onCancel={async (id) => { await api.cancelJob(id); await refresh(); }}
          onReadFile={api.viewFile}
        />
      </div>
    </div>
  );
}
