export function FileViewer({ title, content }: { title: string; content: string }) {
  return (
    <div>
      <h4>{title}</h4>
      <pre style={{ maxHeight: 260, overflow: "auto", border: "1px solid #ddd", padding: 8 }}>{content}</pre>
    </div>
  );
}
