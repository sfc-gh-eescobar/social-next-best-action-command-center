import { useEffect, useState } from 'react';
import { Star, BadgeCheck } from 'lucide-react';
import { api, fmtUSD, fmtNum } from '../lib/api';
import { SkeletonTable } from '../components/Skeleton';

const verdictPill = (v: string) => {
  const map: Record<string, string> = {
    Renew: 'bg-lime/15 text-lime', Watch: 'bg-amber/15 text-amber', Drop: 'bg-brand2/15 text-brand2',
  };
  return <span className={`pill ${map[v] || 'bg-panel2 text-muted'}`}>{v}</span>;
};

export default function InfluencerROI() {
  const [rows, setRows] = useState<any[]>([]);
  const [filter, setFilter] = useState('All');
  const [loading, setLoading] = useState(true);
  useEffect(() => { api.creators().then(setRows).finally(() => setLoading(false)); }, []);
  const shown = filter === 'All' ? rows : rows.filter((r) => r.VERDICT === filter);

  return (
    <div className="p-7">
      <div className="flex items-end justify-between mb-6">
        <div>
          <h1 className="text-2xl font-extrabold">Creator ROI</h1>
          <p className="text-muted text-sm mt-1">Is the juice worth the squeeze? Earned media value (EMV) vs cost, trailing 30 days.</p>
        </div>
        <div className="flex gap-1">
          {['All', 'Renew', 'Watch', 'Drop'].map((f) => (
            <button key={f} onClick={() => setFilter(f)}
              className={`btn ${filter === f ? 'bg-brand/20 text-brand' : 'text-muted hover:bg-panel2'}`}>{f}</button>
          ))}
        </div>
      </div>

      {loading ? (
        <SkeletonTable rows={9} cols={8} />
      ) : (
      <div className="card overflow-hidden">
        <table className="w-full text-sm">
          <thead className="text-muted text-xs uppercase tracking-wide bg-panel2/50">
            <tr>
              {['Creator', 'Tier', 'Posts', 'Impressions', 'EMV (30d)', 'Cost', 'ROI', 'Verdict'].map((h) => (
                <th key={h} className="text-left font-semibold px-4 py-3">{h}</th>
              ))}
            </tr>
          </thead>
          <tbody>
            {shown.map((r, i) => (
              <tr key={i} className="border-t border-edge hover:bg-panel2/30">
                <td className="px-4 py-3">
                  <div className="flex items-center gap-2 font-medium">
                    {r.IS_NAMED_TALENT && <Star size={14} className="text-amber fill-amber" />}
                    {r.DISPLAY_NAME}
                  </div>
                  <div className="text-xs text-muted">{r.USERNAME} · {fmtNum(r.FOLLOWER_COUNT)} followers</div>
                </td>
                <td className="px-4 py-3 text-muted">{r.CREATOR_TIER}</td>
                <td className="px-4 py-3 text-muted">{fmtNum(r.POSTS_30D)}</td>
                <td className="px-4 py-3 text-muted">{fmtNum(r.IMPRESSIONS_30D)}</td>
                <td className="px-4 py-3 font-semibold">{fmtUSD(r.EMV_30D)}</td>
                <td className="px-4 py-3 text-muted">{fmtUSD(r.COST_30D)}</td>
                <td className="px-4 py-3 font-bold">{r.ROI_RATIO}x</td>
                <td className="px-4 py-3">{verdictPill(r.VERDICT)}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      )}
    </div>
  );
}
