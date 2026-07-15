import { useRef, useState } from 'react';
import { MessageSquare, X, Sparkles, SquarePen } from 'lucide-react';
import { useLocation } from 'react-router-dom';
import { useChat } from './chatContext';
import ChatPanel from './ChatPanel';

const suggestions = [
  'What are the next three best actions for the social team this morning?',
  'Which products are going viral right now and are we about to stock out anywhere?',
  'What is the ROI variance across our markets (US, UK, DE, FR, MX), and what local factors explain the differences?',
];

const MIN_W = 360;
const MIN_H = 420;
const DEFAULT_SIZE = { w: 400, h: 600 };

function loadSize() {
  try {
    const s = JSON.parse(localStorage.getItem('chatSize') || '');
    if (s && typeof s.w === 'number' && typeof s.h === 'number') return s;
  } catch { /* ignore */ }
  return DEFAULT_SIZE;
}

export default function FloatingChat() {
  const { open, seed, resetKey, openChat, close, newChat, launcherHidden } = useChat();
  const loc = useLocation();
  const [size, setSize] = useState(loadSize);
  const sizeRef = useRef(size);
  const drag = useRef<{ x: number; y: number; w: number; h: number } | null>(null);

  // The /ask route already is the full chat; hide the launcher there.
  if (loc.pathname === '/ask') return null;

  const apply = (s: { w: number; h: number }) => { sizeRef.current = s; setSize(s); };

  // Panel is anchored bottom-right, so the top-left corner grows it up/left.
  const onResizeDown = (e: React.PointerEvent) => {
    e.preventDefault();
    drag.current = { x: e.clientX, y: e.clientY, w: size.w, h: size.h };
    const onMove = (ev: PointerEvent) => {
      if (!drag.current) return;
      const maxW = window.innerWidth - 48;
      const maxH = Math.round(window.innerHeight * 0.9);
      const w = Math.min(maxW, Math.max(MIN_W, drag.current.w + (drag.current.x - ev.clientX)));
      const h = Math.min(maxH, Math.max(MIN_H, drag.current.h + (drag.current.y - ev.clientY)));
      apply({ w, h });
    };
    const onUp = () => {
      drag.current = null;
      window.removeEventListener('pointermove', onMove);
      window.removeEventListener('pointerup', onUp);
      try { localStorage.setItem('chatSize', JSON.stringify(sizeRef.current)); } catch { /* ignore */ }
    };
    window.addEventListener('pointermove', onMove);
    window.addEventListener('pointerup', onUp);
  };

  return (
    <>
      {!open && !launcherHidden && (
        <button
          onClick={() => openChat()}
          className="fixed bottom-6 right-6 z-40 flex items-center gap-2 px-4 py-3 rounded-full bg-gold text-white font-semibold shadow-card hover:bg-goldDark transition"
        >
          <MessageSquare size={18} /> Ask the agent
        </button>
      )}
      {/* Keep the panel mounted (just hidden) so the conversation persists across
          close/reopen and a seeded prompt is never re-fired on remount. */}
      <div
        style={{ width: size.w, height: size.h }}
        className={`fixed bottom-6 right-6 z-50 max-w-[calc(100vw-2rem)] max-h-[90vh] card flex-col overflow-hidden shadow-2xl ${open ? 'flex' : 'hidden'}`}
      >
        {/* Drag-to-resize grip (top-left corner) */}
        <div
          onPointerDown={onResizeDown}
          title="Drag to resize"
          className="absolute top-0 left-0 z-10 w-6 h-6 cursor-nwse-resize flex items-start justify-start p-1.5"
        >
          <svg width="11" height="11" viewBox="0 0 11 11" className="text-muted/50">
            <path d="M0 5 L5 0 M0 10 L10 0" stroke="currentColor" strokeWidth="1.3" fill="none" />
          </svg>
        </div>
        <header className="flex items-center justify-between pl-7 pr-4 py-3 border-b border-edge bg-white">
          <div className="flex items-center gap-2 font-bold text-ink"><Sparkles size={16} className="text-gold" /> Social Signal Engine</div>
          <div className="flex items-center gap-1">
            <button onClick={newChat} title="New chat" className="flex items-center gap-1 px-2 py-1 rounded-lg text-xs font-semibold text-muted hover:text-ink hover:bg-panel2 transition">
              <SquarePen size={15} /> New chat
            </button>
            <button onClick={close} title="Close" className="text-muted hover:text-ink p-1"><X size={18} /></button>
          </div>
        </header>
        <div className="flex-1 min-h-0">
          <ChatPanel compact seed={seed} resetKey={resetKey} suggestions={suggestions} />
        </div>
      </div>
    </>
  );
}
