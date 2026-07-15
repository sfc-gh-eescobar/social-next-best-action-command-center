import { useEffect, useState } from 'react';
import { X, MessageSquare, BadgeCheck, ShieldAlert } from 'lucide-react';
import { api, fmtNum } from '../lib/api';
import { useChat } from './chatContext';
import { SkeletonDrawerBody } from './Skeleton';

type Section = { title: string; columns: string[]; rows: any[][] };

function SectionTable({ s }: { s: Section }) {
  return (
    <div className="md my-3">
      <div className="text-[11px] font-semibold uppercase tracking-wide text-mocha mb-1">{s.title}</div>
      <div className="overflow-x-auto">
        <table>
          <thead><tr>{s.columns.map((c, i) => <th key={i}>{c.replace(/_/g, ' ')}</th>)}</tr></thead>
          <tbody>
            {s.rows.map((r, i) => (
              <tr key={i}>{r.map((cell, j) => <td key={j}>{cell == null ? '' : typeof cell === 'number' ? fmtNum(cell) : String(cell)}</td>)}</tr>
            ))}
          </tbody>
        </table>
      </div>
    </div>
  );
}

export default function NBADetail({ recId, onClose }: { recId: number | null; onClose: () => void }) {
  const [data, setData] = useState<any>(null);
  const [loading, setLoading] = useState(false);
  const { openChat, setLauncherHidden } = useChat();

  useEffect(() => {
    if (recId == null) { setData(null); return; }
    setLoading(true);
    api.nbaDetail(recId).then(setData).finally(() => setLoading(false));
  }, [recId]);

  // Hide the floating "Ask the agent" launcher while this drawer is open
  // (its own "Ask the agent about this" button would otherwise overlap it).
  useEffect(() => {
    setLauncherHidden(recId != null);
    return () => setLauncherHidden(false);
  }, [recId, setLauncherHidden]);

  if (recId == null) return null;
  const rec = data?.rec;
  const metrics = data?.metrics || {};
  const sections: Section[] = data?.sections || [];
  const ev = data?.evidence;

  const askAgent = () => {
    if (!rec) return;
    const scope = [rec.PRODUCT_NAME && `product ${rec.PRODUCT_NAME}`, rec.MARKET_NAME && `market ${rec.MARKET_NAME}`, rec.CREATOR_NAME && `creator ${rec.CREATOR_NAME}`].filter(Boolean).join(', ');
    openChat(`Give me a deeper analysis and the recommended next steps for this action: "${rec.HEADLINE}" (trigger: ${rec.TRIGGER_TYPE}${scope ? `, ${scope}` : ''}). What's the cost of inaction?`);
    onClose();
  };

  return (
    <div className="fixed inset-0 z-40" onClick={onClose}>
      <div className="absolute inset-0 bg-ink/30" />
      <aside
        className="absolute right-0 top-0 h-full w-[560px] max-w-[92vw] bg-paper border-l border-edge shadow-2xl overflow-y-auto"
        onClick={(e) => e.stopPropagation()}
      >
        <div className="sticky top-0 bg-paper/95 backdrop-blur border-b border-edge px-6 py-4 flex items-start justify-between gap-3">
          <div>
            <div className="text-[11px] font-semibold uppercase tracking-wide text-gold">{rec?.TRIGGER_TYPE?.replace(/_/g, ' ') || (loading ? 'Loading' : 'Detail')} · {rec?.URGENCY}</div>
            {rec ? (
              <h2 className="text-lg font-extrabold mt-1 leading-snug">{rec.HEADLINE}</h2>
            ) : (
              <div className="shimmer rounded-md h-5 w-72 mt-2" />
            )}
          </div>
          <button onClick={onClose} className="text-muted hover:text-ink shrink-0"><X size={20} /></button>
        </div>

        {!rec && loading && <SkeletonDrawerBody />}

        {rec && (
          <div className="px-6 py-5">
            <ol className="space-y-2 text-sm mb-4">
              {[rec.ACTION_1, rec.ACTION_2, rec.ACTION_3].filter(Boolean).map((a: string, i: number) => (
                <li key={i} className="flex gap-2"><span className="text-gold font-bold">{i + 1}.</span><span>{a}</span></li>
              ))}
            </ol>
            <div className="flex flex-wrap gap-2 mb-4 text-xs">
              {rec.PROJECTED_ROI_UPLIFT && <span className="pill bg-lime/12 text-lime">{rec.PROJECTED_ROI_UPLIFT}</span>}
              {rec.CONFIDENCE && <span className="pill bg-panel2 text-muted">{rec.CONFIDENCE} confidence</span>}
            </div>
            {rec.RISK_NOTE && <div className="text-xs text-muted border-t border-edge pt-3 mb-4">⚠ {rec.RISK_NOTE}</div>}

            {Object.keys(metrics).length > 0 && (
              <div className="mb-2">
                <div className="text-[11px] font-semibold uppercase tracking-wide text-mocha mb-1">Supporting metrics</div>
                <div className="grid grid-cols-2 gap-2 text-sm">
                  {Object.entries(metrics).map(([k, v]) => (
                    <div key={k} className="card px-3 py-2">
                      <div className="text-[11px] text-muted">{k.replace(/_/g, ' ')}</div>
                      <div className="font-semibold">{v == null ? '-' : String(v)}</div>
                    </div>
                  ))}
                </div>
              </div>
            )}

            {sections.map((s, i) => <SectionTable key={i} s={s} />)}

            {ev && (
              <div className="mt-3">
                <div className="text-[11px] font-semibold uppercase tracking-wide text-mocha mb-1">Evidence post</div>
                <div className="card p-3">
                  <div className="flex items-center justify-between">
                    <span className="text-xs text-muted">{ev.PLATFORM} · {ev.USERNAME} · {ev.POST_KEY}</span>
                    {ev.DETECTED_PRODUCT && ev.CAMPAIGN_PRODUCT && ev.DETECTED_PRODUCT.includes(ev.CAMPAIGN_PRODUCT)
                      ? <span className="pill bg-lime/12 text-lime"><BadgeCheck size={11} /> verified</span>
                      : <span className="pill bg-mocha/12 text-mocha"><ShieldAlert size={11} /> check</span>}
                  </div>
                  <div className="text-sm font-medium mt-1">{ev.CAMPAIGN_PRODUCT}</div>
                  {ev.AI_DESCRIPTION && <div className="text-xs text-ink/75 italic mt-1">“{ev.AI_DESCRIPTION}”</div>}
                </div>
              </div>
            )}

            <button onClick={askAgent} className="btn bg-gold text-white w-full mt-5 flex items-center justify-center gap-2">
              <MessageSquare size={16} /> Ask the agent about this
            </button>
          </div>
        )}
      </aside>
    </div>
  );
}
