import Markdown from 'react-markdown';
import remarkGfm from 'remark-gfm';

// Branded markdown renderer for agent answers. Styling lives in index.css (.md).
export default function MarkdownView({ children }: { children: string }) {
  return (
    <div className="md">
      <Markdown remarkPlugins={[remarkGfm]}>{children}</Markdown>
    </div>
  );
}
