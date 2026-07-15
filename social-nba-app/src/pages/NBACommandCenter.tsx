import { useEffect, useState } from 'react';
import { AlertTriangle, CalendarClock, CalendarRange, TrendingUp, Package, Users, Globe, Clapperboard } from 'lucide-react';
import NBADetail from '../components/NBADetail';
import { SkeletonNBABoard } from '../components/Skeleton';
import { useLive, type NbaRec } from '../components/liveSignalContext';

const triggerIcon: Record<string, any> = {
  STOCKOUT: Package, ASCENDING_TREND: TrendingUp, TAPERING_TREND: TrendingUp,
  AUDIENCE_SPILLOVER: Globe, CREATOR_DROP: Users, MARKET_UNDERPERFORMANCE: Globe,
};
const buckets = [
  { key: 'Immediate', label: 'Immediate', sub: 'Act within 24 hours', icon: AlertTriangle, accent: 'text-brand2 border-brand2/40 bg-brand2/10' },
  { key: 'This Week', label: 'This Week', sub: 'Reinforce & reallocate', icon: CalendarClock, accent: 'text-amber border-amber/40 bg-amber/10' },
  { key: 'This Month', label: 'This Month', sub: 'Strategic bets', icon: CalendarRange, accent: 'text-brand border-brand/40 bg-brand/10' },
];

function Card({ n, onOpen, isNew }: { n: NbaRec; onOpen: () => void; isNew?: boolean }) {
  const Icon = triggerIcon[n.TRIGGER_TYPE] || TrendingUp;
  const subject = n.PRODUCT_NAME || n.CREATOR_NAME || n.MARKET_NAME || '';
  const conf = (n.CONFIDENCE || '').toLowerCase();
  const confColor = conf === 'high' ? 'text-lime' : conf === 'medium' ? 'text-amber' : 'text-muted';
  return (
    <div onClick={onOpen} className={`card p-4 hover:border-gold/50 hover:shadow-lg transition group cursor-pointer ${isNew ? 'ring-1 ring-lime/60 nba-new-in' : ''}`}>
      <div className="flex items-start gap-3">
        <div className="mt-0.5 text-brand"><Icon size={18} /></div>
        <div className="flex-1 min-w-0">
          <div className="flex items-center gap-2 text-[11px] text-muted font-semibold uppercase tracking-wide">
            {isNew && <span className="pill bg-lime/20 text-lime font-bold tracking-wide">NEW</span>}
            <span>{n.TRIGGER_TYPE.replace(/_/g, ' ')}</span>
            {subject && <span className="text-muted/60">|</span>}
            <span className="truncate text-muted/90 normal-case font-medium">{subject}{n.MARKET_NAME && n.PRODUCT_NAME ? ` · ${n.MARKET_NAME}` : ''}</span>
          </div>
          <div className="font-semibold mt-1 leading-snug">{n.HEADLINE}</div>
        </div>
      </div>
      <ol className="mt-3 space-y-1.5 text-sm">
        {[n.ACTION_1, n.ACTION_2, n.ACTION_3].filter(Boolean).map((a, i) => (
          <li key={i} className="flex gap-2 text-ink/80">
            <span className="text-gold font-bold">{i + 1}.</span><span>{a}</span>
          </li>
        ))}
      </ol>
      <div className="mt-3 flex items-center gap-3 flex-wrap text-xs">
        {n.PROJECTED_ROI_UPLIFT && <span className="pill bg-lime/15 text-lime">{n.PROJECTED_ROI_UPLIFT}</span>}
        {n.CONFIDENCE && <span className={`pill bg-panel2 ${confColor}`}>{n.CONFIDENCE} confidence</span>}
        {n.EVIDENCE_POST_KEY != null && (
          <span className="pill bg-panel2 text-muted"><Clapperboard size={12} /> post {n.EVIDENCE_POST_KEY}</span>
        )}
      </div>
      {n.RISK_NOTE && (
        <div className="mt-2 text-xs text-muted/80 border-t border-edge pt-2 flex gap-1.5">
          <AlertTriangle size={13} className="shrink-0 mt-0.5 text-amber/70" /> {n.RISK_NOTE}
        </div>
      )}
    </div>
  );
}

export default function NBACommandCenter() {
  const { nbas, loading, isNew, markAllSeen } = useLive();
  const [detailId, setDetailId] = useState<number | null>(null);
  // viewing the board acknowledges the bell (NEW badges persist via isNew)
  useEffect(() => { markAllSeen(); }, [markAllSeen, nbas.length]);
  const by = (k: string) =>
    nbas.filter((n) => n.URGENCY === k).sort((a, b) => Number(isNew(b.REC_ID)) - Number(isNew(a.REC_ID)));
  const source = nbas.find((n) => n.SOURCE && n.SOURCE !== 'sim')?.SOURCE || nbas[0]?.SOURCE || '-';

  return (
    <div className="p-7">
      <div className="flex items-end justify-between mb-6">
        <div>
          <h1 className="text-2xl font-extrabold">Next Best Actions</h1>
          <p className="text-muted text-sm mt-1">
            Today&apos;s ranked moves from the Social Signal Engine — pushed every morning, not waited for.
          </p>
        </div>
        <div className="text-xs text-muted">{nbas.length} recommendations · source: {source}</div>
      </div>

      {loading ? (
        <SkeletonNBABoard />
      ) : (
        <div className="grid grid-cols-1 lg:grid-cols-3 gap-5">
          {buckets.map((b) => (
            <div key={b.key}>
              <div className={`flex items-center gap-2 px-3 py-2 rounded-xl border ${b.accent} mb-3`}>
                <b.icon size={16} />
                <span className="font-bold">{b.label}</span>
                <span className="text-xs opacity-70">· {b.sub}</span>
                <span className="ml-auto text-sm font-semibold">{by(b.key).length}</span>
              </div>
              <div className="space-y-3">
                {by(b.key).map((n) => <Card key={n.REC_ID} n={n} isNew={isNew(n.REC_ID)} onOpen={() => setDetailId(n.REC_ID)} />)}
                {by(b.key).length === 0 && <div className="text-muted/60 text-sm px-1">No actions in this window.</div>}
              </div>
            </div>
          ))}
        </div>
      )}
      <NBADetail recId={detailId} onClose={() => setDetailId(null)} />
    </div>
  );
}
