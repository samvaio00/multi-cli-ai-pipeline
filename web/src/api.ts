import type { Job, Pipeline, StepRun } from "./types";

const API_BASE = import.meta.env.VITE_API_BASE ?? `http://${window.location.hostname}:8000`;

async function req<T>(path: string, init?: RequestInit): Promise<T> {
  const res = await fetch(`${API_BASE}${path}`, {
    headers: { "Content-Type": "application/json" },
    ...init,
  });
  if (!res.ok) {
    throw new Error(await res.text());
  }
  return res.json();
}

export const api = {
  health: () => req<{ status: string }>("/health"),
  tools: () => req<Record<string, boolean>>("/health/tools"),
  listPipelines: () => req<Pipeline[]>("/pipelines"),
  createPipeline: (body: Omit<Pipeline, "id" | "created_at" | "updated_at">) =>
    req<Pipeline>("/pipelines", { method: "POST", body: JSON.stringify(body) }),
  updatePipeline: (id: number, body: Omit<Pipeline, "id" | "created_at" | "updated_at">) =>
    req<Pipeline>(`/pipelines/${id}`, { method: "PUT", body: JSON.stringify(body) }),
  runJob: (pipeline_id: number, task_text: string) =>
    req<Job>("/jobs/run", { method: "POST", body: JSON.stringify({ pipeline_id, task_text }) }),
  listJobs: () => req<Job[]>("/jobs"),
  getJob: (id: number) => req<Job>(`/jobs/${id}`),
  getJobSteps: (id: number) => req<StepRun[]>(`/jobs/${id}/steps`),
  retryJob: (id: number) => req<Job>(`/jobs/${id}/retry`, { method: "POST" }),
  cancelJob: (id: number) => req<Job>(`/jobs/${id}/cancel`, { method: "POST" }),
  viewFile: async (path: string) => {
    const res = await fetch(`${API_BASE}/files/view?path=${encodeURIComponent(path)}`);
    if (!res.ok) throw new Error(await res.text());
    return res.text();
  },
  listTemplates: () => req<Record<string, string>>("/files/templates"),
  saveTemplate: (name: string, content: string) =>
    req<{ ok: boolean }>("/files/templates", { method: "POST", body: JSON.stringify({ name, content }) }),
};
