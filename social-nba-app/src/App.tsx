import { useState } from 'react';
import { NavLink, Route, Routes } from 'react-router-dom';
import { Activity, Radar, Users, Clapperboard, MessageSquare, Zap } from 'lucide-react';
import Dashboard from './pages/Dashboard';
import NBACommandCenter from './pages/NBACommandCenter';
import ViralityRadar from './pages/ViralityRadar';
import InfluencerROI from './pages/InfluencerROI';
import VideoEvidence from './pages/VideoEvidence';
import AskAgent from './pages/AskAgent';
import { ChatProvider } from './components/chatContext';
import FloatingChat from './components/FloatingChat';
import { LiveSignalProvider } from './components/liveSignalContext';
import { LiveChip, NotificationBell, Toaster, DemoControl } from './components/LiveSignals';

const nav = [
  { to: '/', label: 'Command Center', icon: Zap, end: true },
  { to: '/dashboard', label: 'Signal Dashboard', icon: Activity },
  { to: '/virality', label: 'Virality Radar', icon: Radar },
  { to: '/influencers', label: 'Creator ROI', icon: Users },
  { to: '/videos', label: 'Content Verification', icon: Clapperboard },
  { to: '/ask', label: 'Ask the Agent', icon: MessageSquare },
];

// Drop your brand wordmark at social-nba-app/public/logo.svg (PNG or SVG).
// Falls back to a styled text lockup if the file is absent.
function BrandLockup() {
  const [ok, setOk] = useState(true);
  return (
    <div className="mb-8">
      {ok ? (
        <img
          src="/logo.svg"
          alt="Aeris + Novo"
          className="h-7 w-auto"
          onError={() => setOk(false)}
        />
      ) : (
        <div className="text-xl font-extrabold tracking-tight text-ink">
          Aeris<span className="text-brand font-black"> + Novo</span>
        </div>
      )}
      <div className="text-xs text-muted mt-2 font-semibold uppercase tracking-[0.18em]">
        Social Signal Engine
      </div>
    </div>
  );
}

export default function App() {
  return (
    <ChatProvider>
    <LiveSignalProvider>
    <div className="flex h-screen overflow-hidden bg-paper">
      <aside className="w-64 shrink-0 border-r border-edge bg-white/70 p-5 flex flex-col">
        <BrandLockup />
        <div className="flex items-center justify-between mb-4">
          <LiveChip />
          <NotificationBell />
        </div>
        <nav className="flex flex-col gap-1">
          {nav.map((n) => (
            <NavLink
              key={n.to}
              to={n.to}
              end={(n as any).end}
              className={({ isActive }) =>
                `flex items-center gap-3 px-3 py-2.5 rounded-xl text-sm font-medium transition ${
                  isActive
                    ? 'bg-gold/12 text-gold ring-1 ring-gold/20'
                    : 'text-muted hover:text-ink hover:bg-panel2'
                }`
              }
            >
              <n.icon size={18} />
              {n.label}
            </NavLink>
          ))}
        </nav>
        <div className="mt-auto text-[11px] text-muted leading-relaxed">
          Next Best Action engine grounded in the SignalIQ social feed, inventory, and media ROI.
        </div>
      </aside>
      <main className="flex-1 overflow-y-auto">
        <Routes>
          <Route path="/" element={<NBACommandCenter />} />
          <Route path="/dashboard" element={<Dashboard />} />
          <Route path="/virality" element={<ViralityRadar />} />
          <Route path="/influencers" element={<InfluencerROI />} />
          <Route path="/videos" element={<VideoEvidence />} />
          <Route path="/ask" element={<AskAgent />} />
        </Routes>
      </main>
      <FloatingChat />
      <Toaster />
      <DemoControl />
    </div>
    </LiveSignalProvider>
    </ChatProvider>
  );
}
