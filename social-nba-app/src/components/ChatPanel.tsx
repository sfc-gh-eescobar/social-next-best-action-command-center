import { useEffect, useMemo, useRef, useState } from 'react';
import { Send, Sparkles, Brain, ChevronDown, ChevronRight, AlertTriangle, Wrench, BarChart3, Table as TableIcon } from 'lucide-react';
import { streamChat, type ChatTable } from '../lib/api';
import MarkdownView from './Markdown';
import ChatChart, { analyzeTable } from './ChatChart';

type Turn =
  | { role: 'user'; content: string }
  | {
      role: 'assistant';
      text: string;
      thinking: string;
      tools: string[];
      tables: ChatTable[];
      status: string;
      error?: string;
      warning?: string;
    };

const emptyAssistant = (): Turn => ({ role: 'assistant', text: '', thinking: '', tools: [], tables: [], status: 'Thinking…' });

function ReasoningPanel({ text }: { text: string }) {
  const [open, setOpen] = useState(false);
  if (!text) return null;
  return (
    <div className="mb-2 rounded-lg border border-edge bg-panel2/60">
      <button onClick={() => setOpen((o) => !o)} className="flex items-center gap-1.5 w-full px-3 py-1.5 text-[11px] font-semibold uppercase tracking-wide text-muted">
        {open ? <ChevronDown size={13} /> : <ChevronRight size={13} />}
        <Brain size={13} /> Reasoning
      </button>
      {open && <div className="px-3 pb-2 text-xs text-muted italic whitespace-pre-wrap leading-relaxed">{text}</div>}
    </div>
  );
}

const fmtCell = (v: any) => {
  if (v == null) return '';
  const s = String(v);
  // round float-noise (e.g. 5.0700000000000003) to 2 decimals; leave ints/short decimals/ids alone
  if (/^-?\d+\.\d{5,}$/.test(s)) { const n = Number(s); if (Number.isFinite(n)) return String(Math.round(n * 100) / 100); }
  return s;
};

function TableInner({ t }: { t: ChatTable }) {
  return (
    <div className="overflow-x-auto max-w-full rounded-lg border border-edge">
      <table className="text-xs">
        <thead><tr>{t.columns.map((c, i) => <th key={i}>{c}</th>)}</tr></thead>
        <tbody>
          {t.rows.slice(0, 50).map((r, i) => (
            <tr key={i}>{r.map((cell, j) => <td key={j}>{fmtCell(cell)}</td>)}</tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}

function TableOrChart({ t, compact = false }: { t: ChatTable; compact?: boolean }) {
  const spec = useMemo(() => analyzeTable(t), [t]);
  const [view, setView] = useState<'chart' | 'table'>(spec ? 'chart' : 'table');
  const toggleBtn = (v: 'chart' | 'table', Icon: any) => (
    <button
      onClick={() => setView(v)}
      className={`flex items-center justify-center w-6 h-6 rounded-md transition ${view === v ? 'bg-gold/15 text-gold' : 'text-muted hover:bg-panel2'}`}
      title={v === 'chart' ? 'Chart' : 'Table'}
    >
      <Icon size={13} />
    </button>
  );
  return (
    <div className="md my-2 min-w-0">
      <div className="flex items-start justify-between gap-2 mb-1">
        {t.title
          ? <div className="text-[11px] font-semibold uppercase tracking-wide text-mocha break-words">{t.title}</div>
          : <span />}
        {spec && <div className="flex gap-0.5 shrink-0">{toggleBtn('chart', BarChart3)}{toggleBtn('table', TableIcon)}</div>}
      </div>
      {view === 'chart' && spec ? <ChatChart spec={spec} compact={compact} /> : <TableInner t={t} />}
    </div>
  );
}

function AssistantBubble({ m, compact = false }: { m: Extract<Turn, { role: 'assistant' }>; compact?: boolean }) {
  const showStatus = m.status && !m.text && !m.tables.length;
  return (
    <div className={`card px-4 py-3 min-w-0 ${compact ? 'w-full' : 'max-w-2xl'}`}>
      <ReasoningPanel text={m.thinking} />
      {m.tools.length > 0 && (
        <div className="flex flex-wrap gap-1.5 mb-2">
          {[...new Set(m.tools)].map((name) => (
            <span key={name} className="pill bg-gold/10 text-gold"><Wrench size={11} /> {name}</span>
          ))}
        </div>
      )}
      {m.text && <div className="min-w-0 break-words"><MarkdownView>{m.text}</MarkdownView></div>}
      {m.tables.map((t, i) => <TableOrChart key={i} t={t} compact={compact} />)}
      {m.warning && (
        <div className="mt-2 text-xs text-amber flex gap-1.5"><AlertTriangle size={13} className="shrink-0 mt-0.5" /> {m.warning}</div>
      )}
      {m.error && (
        <div className="mt-2 text-xs text-danger flex gap-1.5"><AlertTriangle size={13} className="shrink-0 mt-0.5" /> {m.error}</div>
      )}
      {showStatus && <div className="text-sm text-muted flex items-center gap-2"><span className="animate-pulse">●</span> {m.status}</div>}
    </div>
  );
}

export default function ChatPanel({
  suggestions = [],
  seed,
  compact = false,
  resetKey = 0,
}: {
  suggestions?: string[];
  seed?: { text: string; n: number };
  compact?: boolean;
  resetKey?: number;
}) {
  const [msgs, setMsgs] = useState<Turn[]>([]);
  const [input, setInput] = useState('');
  const [busy, setBusy] = useState(false);
  const endRef = useRef<HTMLDivElement>(null);
  const lastSeed = useRef(0);
  const firstReset = useRef(resetKey);

  useEffect(() => { endRef.current?.scrollIntoView({ behavior: 'smooth' }); }, [msgs]);

  const send = async (text: string) => {
    if (!text.trim() || busy) return;
    const history = msgs.map((m) => ({ role: m.role, content: m.role === 'user' ? m.content : m.text }));
    setMsgs((m) => [...m, { role: 'user', content: text }, emptyAssistant()]);
    setInput(''); setBusy(true);

    const patch = (fn: (a: Extract<Turn, { role: 'assistant' }>) => void) => {
      setMsgs((m) => {
        const c = [...m];
        const last = c[c.length - 1];
        if (last?.role === 'assistant') { const copy = { ...last, tools: [...last.tools], tables: [...last.tables] }; fn(copy); c[c.length - 1] = copy; }
        return c;
      });
    };

    await streamChat(text, history, (e) => {
      if (e.type === 'text') patch((a) => { a.text += e.text; a.status = ''; });
      else if (e.type === 'thinking') patch((a) => { a.thinking += e.text; });
      else if (e.type === 'status') patch((a) => { a.status = e.text; });
      else if (e.type === 'tool') patch((a) => { a.tools.push(e.name); a.status = `Querying ${e.name}…`; });
      else if (e.type === 'table') patch((a) => { a.tables.push(e); a.status = ''; });
      else if (e.type === 'warning') patch((a) => { a.warning = e.text; });
      else if (e.type === 'error') patch((a) => { a.error = e.text; a.status = ''; });
    });
    setBusy(false);
    patch((a) => { if (a.status) a.status = ''; });
  };

  // auto-send a seeded prompt (from "Ask the agent about this")
  useEffect(() => {
    if (seed && seed.n !== lastSeed.current) { lastSeed.current = seed.n; send(seed.text); }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [seed?.n]);

  // "New chat": clear the conversation when the parent bumps resetKey
  useEffect(() => {
    if (resetKey !== firstReset.current) {
      firstReset.current = resetKey;
      setMsgs([]); setInput(''); setBusy(false);
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [resetKey]);

  return (
    <div className="flex flex-col h-full min-h-0">
      <div className="flex-1 overflow-y-auto overflow-x-hidden px-4 py-4 space-y-4">
        {msgs.length === 0 && suggestions.length > 0 && (
          <div className={compact ? '' : 'max-w-2xl'}>
            <div className="text-muted text-sm mb-3">Try:</div>
            <div className={`grid gap-2 ${compact ? '' : 'sm:grid-cols-2'}`}>
              {suggestions.map((s) => (
                <button key={s} onClick={() => send(s)} className="card p-3 text-left text-sm hover:border-gold/50 transition">{s}</button>
              ))}
            </div>
          </div>
        )}
        {msgs.map((m, i) => (
          <div key={i} className={`flex min-w-0 ${m.role === 'user' ? 'justify-end' : 'justify-start'}`}>
            {m.role === 'user' ? (
              <div className={`rounded-2xl px-4 py-2.5 text-sm bg-gold/15 text-ink border border-gold/20 break-words ${compact ? 'max-w-[85%]' : 'max-w-2xl'}`}>{m.content}</div>
            ) : (
              <AssistantBubble m={m} compact={compact} />
            )}
          </div>
        ))}
        <div ref={endRef} />
      </div>

      <div className="px-4 py-3 border-t border-edge">
        <div className="card flex items-center gap-2 px-3 shadow-none">
          <Sparkles size={16} className="text-gold shrink-0" />
          <input
            value={input}
            onChange={(e) => setInput(e.target.value)}
            onKeyDown={(e) => e.key === 'Enter' && send(input)}
            placeholder="Ask the Social Signal Engine…"
            className="flex-1 bg-transparent outline-none text-sm py-2.5"
          />
          <button onClick={() => send(input)} disabled={busy} className="btn bg-gold text-white disabled:opacity-50"><Send size={16} /></button>
        </div>
      </div>
    </div>
  );
}
