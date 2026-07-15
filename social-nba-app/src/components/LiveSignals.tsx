import { useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { Bell, X, Radio, Zap, RotateCcw, TrendingUp, Package, Globe, Users } from 'lucide-react';
import { useLive } from './liveSignalContext';

const triggerIcon: Record<string, any> = {
  STOCKOUT: Package, ASCENDING_TREND: TrendingUp, TAPERING_TREND: TrendingUp,
  AUDIENCE_SPILLOVER: Globe, CREATOR_DROP: Users, MARKET_UNDERPERFORMANCE: Globe,
};

// Pulsing "LIVE" status chip for the sidebar.
export function LiveChip() {
  const { live } = useLive();
  return (
    <div className={`flex items-center gap-2 px-2.5 py-1.5 rounded-lg text-[11px] font-semibold border ${live ? 'border-lime/40 bg-lime/10 text-lime' : 'border-edge bg-panel2 text-muted'}`}>
      <span className={`relative flex h-2 w-2`}>
        {live && <span className="live-ping absolute inline-flex h-full w-full rounded-full bg-lime/60" />}
        <span className={`relative inline-flex rounded-full h-2 w-2 ${live ? 'bg-lime' : 'bg-muted'}`} />
      </span>
      {live ? 'LIVE - monitoring feed' : 'Signal feed offline'}
    </div>
  );
}

// Bell with unseen-count badge; click jumps to the command center and clears the count.
export function NotificationBell() {
  const { unseenCount, markAllSeen } = useLive();
  const navigate = useNavigate();
  return (
    <button
      onClick={() => { navigate('/'); markAllSeen(); }}
      className="relative flex items-center justify-center w-9 h-9 rounded-xl text-muted hover:text-ink hover:bg-panel2 transition"
      title="New signals"
    >
      <Bell size={18} />
      {unseenCount > 0 && (
        <span className="badge-pop absolute -top-0.5 -right-0.5 min-w-[16px] h-4 px-1 rounded-full bg-lime text-[10px] font-bold text-white flex items-center justify-center">
          {unseenCount}
        </span>
      )}
    </button>
  );
}

// Top-right toast stack fired on each new detection.
export function Toaster() {
  const { toasts, dismissToast } = useLive();
  const navigate = useNavigate();
  if (!toasts.length) return null;
  return (
    <div className="fixed top-4 right-4 z-50 flex flex-col gap-2 w-80 max-w-[calc(100vw-2rem)]">
      {toasts.map((t) => {
        const Icon = triggerIcon[t.trigger] || Zap;
        return (
          <div key={t.id} className="toast-in card shadow-lg border-lime/40 p-3 flex items-start gap-3 cursor-pointer"
            onClick={() => { navigate('/'); dismissToast(t.id); }}>
            <div className="mt-0.5 text-lime"><Icon size={18} /></div>
            <div className="flex-1 min-w-0">
              <div className="text-[10px] font-bold uppercase tracking-wide text-lime flex items-center gap-1">
                <Radio size={11} /> New signal detected
              </div>
              <div className="text-sm font-semibold text-ink leading-snug mt-0.5 break-words">{t.headline}</div>
            </div>
            <button onClick={(e) => { e.stopPropagation(); dismissToast(t.id); }} className="text-muted hover:text-ink shrink-0"><X size={14} /></button>
          </div>
        );
      })}
    </div>
  );
}

// Hidden demo control: only renders when the app is loaded at ?demo=1.
export function DemoControl() {
  const { simulate, reset } = useLive();
  const [busy, setBusy] = useState<'sim' | 'reset' | null>(null);
  const enabled = new URLSearchParams(window.location.search).get('demo') === '1';
  if (!enabled) return null;
  const run = async (which: 'sim' | 'reset') => {
    if (busy) return;
    setBusy(which);
    try { which === 'sim' ? await simulate() : await reset(); } finally { setBusy(null); }
  };
  return (
    <div className="fixed bottom-4 left-4 z-50 card shadow-lg p-2.5 flex items-center gap-2">
      <span className="text-[10px] font-bold uppercase tracking-wide text-muted px-1">Demo</span>
      <button onClick={() => run('sim')} disabled={!!busy}
        className="btn bg-gold text-white text-xs disabled:opacity-50 flex items-center gap-1.5">
        <Zap size={13} /> {busy === 'sim' ? 'Detecting…' : 'Simulate live signal'}
      </button>
      <button onClick={() => run('reset')} disabled={!!busy}
        className="btn bg-panel2 text-muted text-xs disabled:opacity-50 flex items-center gap-1.5">
        <RotateCcw size={13} /> {busy === 'reset' ? 'Resetting…' : 'Reset'}
      </button>
    </div>
  );
}
