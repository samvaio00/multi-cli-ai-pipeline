import { useEffect, useState } from "react";

export function StepEditor({
  templates,
  onSave,
}: {
  templates: Record<string, string>;
  onSave: (name: string, content: string) => void;
}) {
  const names = Object.keys(templates);
  const [selected, setSelected] = useState(names[0] || "");
  const [draft, setDraft] = useState(templates[selected] || "");

  useEffect(() => {
    if (!selected && names[0]) {
      setSelected(names[0]);
      setDraft(templates[names[0]] || "");
    }
  }, [selected, names, templates]);

  return (
    <div>
      <h3>Prompt Templates</h3>
      <select
        value={selected}
        onChange={(e) => {
          setSelected(e.target.value);
          setDraft(templates[e.target.value] || "");
        }}
      >
        {names.map((n) => (
          <option key={n} value={n}>
            {n}
          </option>
        ))}
      </select>
      <textarea rows={12} value={draft} onChange={(e) => setDraft(e.target.value)} />
      <button onClick={() => onSave(selected, draft)}>Save Template File</button>
    </div>
  );
}
