import { useState } from 'react';
import { Sparkles, SquarePen } from 'lucide-react';
import ChatPanel from '../components/ChatPanel';

const suggestions = [
  'What are the next three best actions for the social team this morning?',
  'Which products are going viral right now and are we about to stock out anywhere?',
  'What is the cost of inaction on the LumaGlow ascending trend - what happens to our ROAS if we don\'t add paid spend within 24 hours?',
  'What is the ROI variance across our markets (US, UK, DE, FR, MX), and what local factors explain the differences?',
  'If we reallocate 15% of Germany\'s media budget to the US Northeast, what is the projected ROI uplift?',
  'The FlowStyle Germany campaign is underperforming - how fast can you surface a recommended corrective action?',
  'What is the optimal phased investment plan for scaling LumaGlow into the UK as its audience spills over?',
  'For a 15% budget shift into the US Northeast, give me the data-backed justification - projected ROI, confidence level, and risk assessment.',
];

export default function AskAgent() {
  const [resetKey, setResetKey] = useState(0);
  return (
    <div className="flex flex-col h-full min-h-0">
      <div className="px-7 py-5 border-b border-edge flex items-start justify-between gap-4">
        <div>
          <h1 className="text-2xl font-extrabold flex items-center gap-2 text-ink"><Sparkles className="text-gold" /> Ask the Agent</h1>
          <p className="text-muted text-sm mt-1">Same agent that powers the daily briefing — ask anything about virality, inventory, creators, or media ROI.</p>
        </div>
        <button onClick={() => setResetKey((k) => k + 1)} className="btn bg-panel2 text-muted hover:text-ink text-sm flex items-center gap-1.5 shrink-0">
          <SquarePen size={15} /> New chat
        </button>
      </div>
      <div className="flex-1 min-h-0">
        <ChatPanel suggestions={suggestions} resetKey={resetKey} />
      </div>
    </div>
  );
}
