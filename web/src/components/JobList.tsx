import type { Job } from "../types";

export function JobList({ jobs, selectedId, onSelect }: { jobs: Job[]; selectedId?: number; onSelect: (id: number) => void }) {
  return (
    <div>
      <h3>Jobs</h3>
      <table>
        <thead>
          <tr>
            <th>ID</th>
            <th>Status</th>
            <th>Step</th>
            <th>Created</th>
          </tr>
        </thead>
        <tbody>
          {jobs.map((j) => (
            <tr
              key={j.id}
              style={{ background: j.id === selectedId ? "#e8f2ff" : "transparent", cursor: "pointer" }}
              onClick={() => onSelect(j.id)}
            >
              <td>{j.id}</td>
              <td>{j.status}</td>
              <td>{j.current_step || "-"}</td>
              <td>{new Date(j.created_at).toLocaleString()}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}
