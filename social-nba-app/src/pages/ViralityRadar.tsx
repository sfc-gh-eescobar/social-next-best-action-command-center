import { useEffect, useState } from 'react';
import { ArrowUpRight, ArrowDownRight, Minus, AlertTriangle } from 'lucide-react';
import { fmtNum, api } from '../lib/api';
import { SkeletonTable } from '../components/Skeleton';

const trendBadge = (t: string) => {
  if (t === 'Ascending') return <span className="pill bg-lime/15 text-lime"><ArrowUpRight size={12} /> Ascending</span>;
  if (t === 'Peak') return <span className="pill bg-flame/15 text-flame">Peak</span>;
  if (t === 'Tapering') return <span className="pill bg-amber/15 text-amber"><Minus size={12} /> Tapering</span>;
  return <span className="pill bg-panel2 text-muted"><ArrowDownRight size={12} /> Declining</span>;
};

export default function ViralityRadar() {
  const [rows, setRows] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  useEffect(() => { api.virality().then(setRows).finally(() => setLoading(false)); }, []);

  return (
    <div className="p-7">
      <h1 className="text-2xl font-extrabold">Virality Radar</h1>
      <p className="text-muted text-sm mt-1 mb-6">Live product × market trends. Red rows are surging while supply-constrained; the spillover badge flags audience bleeding abroad.</p>

      {loading ? (
        <SkeletonTable rows={10} cols={9} />
      ) : (
      <div className="card overflow-hidden">
        <table className="w-full text-sm">
          <thead className="text-muted text-xs uppercase tracking-wide bg-panel2/50">
            <tr>
              {['Product', 'Market', 'Virality', 'Velocity', 'Trend', '7d Impressions', 'Days Supply', 'Spillover', ''].map((h) => (
                <th key={h} className="text-left font-semibold px-4 py-3">{h}</th>
              ))}
            </tr>
          </thead>
          <tbody>
            {rows.map((r, i) => (
              <tr key={i} className={`border-t border-edge ${r.STOCKOUT_RISK ? 'bg-brand2/5' : ''}`}>
                <td className="px-4 py-3 font-medium">{r.PRODUCT_NAME}</td>
                <td className="px-4 py-3 text-muted">{r.MARKET_NAME}</td>
                <td className="px-4 py-3">
                  <div className="flex items-center gap-2">
                    <div className="w-20 h-2 rounded-full bg-panel2 overflow-hidden">
                      <div className="h-full rounded-full" style={{ width: `${r.VIRALITY_SCORE}%`, background: r.STOCKOUT_RISK ? '#75291A' : '#A37C06' }} />
                    </div>
                    <span className="font-bold">{r.VIRALITY_SCORE}</span>
                  </div>
                </td>
                <td className="px-4 py-3 text-muted">{r.VELOCITY_RATIO}x</td>
                <td className="px-4 py-3">{trendBadge(r.TREND_DIRECTION)}</td>
                <td className="px-4 py-3 text-muted">{fmtNum(r.IMPRESSIONS_7D)}</td>
                <td className="px-4 py-3">
                  <span className={r.DAYS_OF_SUPPLY < 14 ? 'text-brand2 font-bold' : 'text-muted'}>
                    {r.DAYS_OF_SUPPLY}d
                  </span>
                </td>
                <td className="px-4 py-3">
                  {r.IS_SPILLING && <span className="pill bg-brand/15 text-brand">{Math.round(r.AVG_SPILLOVER_PCT * 100)}% abroad</span>}
                </td>
                <td className="px-4 py-3">
                  {r.STOCKOUT_RISK && <span className="pill bg-brand2/15 text-brand2"><AlertTriangle size={12} /> Stockout</span>}
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      )}
    </div>
  );
}
