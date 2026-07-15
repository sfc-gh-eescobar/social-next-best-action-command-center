import { useEffect, useState } from 'react';
import { DollarSign, TrendingUp, Package, Users, Flame, Zap, Globe, Radio } from 'lucide-react';
import { BarChart, Bar, XAxis, YAxis, ResponsiveContainer, Tooltip, Cell, ReferenceLine } from 'recharts';
import { api, fmtUSD, fmtNum } from '../lib/api';
import { SkeletonKpis, SkeletonChart } from '../components/Skeleton';
import { useLive } from '../components/liveSignalContext';

const tIcon: Record<string, any> = {
  STOCKOUT: Package, ASCENDING_TREND: TrendingUp, TAPERING_TREND: TrendingUp,
  AUDIENCE_SPILLOVER: Globe, CREATOR_DROP: Users, MARKET_UNDERPERFORMANCE: Globe,
};

// Momentum bar colors — Command Center brand palette + live-feed green, uniform medium opacity (CC ≈ 80%)
const trendColor: Record<string, string> = {
  Ascending: '#15803DCC', // lime — matches live signal feed, building
  Peak: '#A37C06CC',      // brand gold — at the top
  Declining: '#B45309CC', // amber burnt-orange — cooling
  Tapering: '#75291ACC',  // brand2 mocha/maroon — faded
};

const KpiTile = ({ icon: Icon, label, value, accent }: any) => (
  <div className="card p-4">
    <div className="flex items-center gap-2 text-muted text-xs font-semibold uppercase tracking-wide">
      <Icon size={15} className={accent} /> {label}
    </div>
    <div className="text-2xl font-extrabold mt-2">{value}</div>
  </div>
);

function LiveSignalFeed() {
  const { feed, live } = useLive();
  return (
    <div className="card p-5 mb-7">
      <div className="flex items-center gap-2">
        <span className="relative flex h-2.5 w-2.5">
          {live && <span className="live-ping absolute inline-flex h-full w-full rounded-full bg-lime/60" />}
          <span className={`relative inline-flex rounded-full h-2.5 w-2.5 ${live ? 'bg-lime' : 'bg-muted'}`} />
        </span>
        <span className="font-bold">Live Signal Feed</span>
        <span className="text-xs text-muted ml-1">{live ? 'monitoring 80k+ posts in real time' : 'feed offline'}</span>
      </div>
      {feed.length === 0 ? (
        <div className="text-sm text-muted/70 mt-3">No new signals this session — the engine is watching the feed.</div>
      ) : (
        <div className="mt-3 space-y-1.5">
          {feed.slice(0, 6).map((e, i) => {
            const Icon = tIcon[e.trigger] || Zap;
            const time = new Date(e.ts).toLocaleTimeString([], { hour: '2-digit', minute: '2-digit', second: '2-digit' });
            return (
              <div key={e.recId} className={`flex items-center gap-3 text-sm border-l-2 border-lime/50 pl-3 py-1 ${i === 0 ? 'feed-row-in' : ''}`}>
                <span className="text-[11px] text-muted tabular-nums w-20 shrink-0">{time}</span>
                <Icon size={15} className="text-lime shrink-0" />
                <span className="font-medium text-ink truncate">{e.headline}</span>
                <span className="pill bg-lime/15 text-lime ml-auto shrink-0"><Radio size={11} /> detected</span>
              </div>
            );
          })}
        </div>
      )}
    </div>
  );
}

export default function Dashboard() {
  const [k, setK] = useState<any>({});
  const [vir, setVir] = useState<any[]>([]);
  const [loading, setLoading] = useState(true);
  const { feed } = useLive();
  useEffect(() => {
    Promise.all([
      api.kpis().then(setK),
      api.virality()
        .then((d) => [...d].sort((a: any, b: any) => b.VELOCITY_RATIO - a.VELOCITY_RATIO).slice(0, 10))
        .then(setVir),
    ]).finally(() => setLoading(false));
  }, []);
  // a new detection means the counts moved — refresh KPI tiles
  useEffect(() => { if (feed.length) api.kpis().then(setK); }, [feed.length]);

  return (
    <div className="p-7">
      <h1 className="text-2xl font-extrabold">Signal Dashboard</h1>
      <p className="text-muted text-sm mt-1 mb-6">Trailing 30 days. Live from Snowflake.</p>

      {loading ? (
        <>
          <SkeletonKpis n={6} />
          <SkeletonChart />
        </>
      ) : (
      <>
      <div className="grid grid-cols-2 lg:grid-cols-6 gap-4 mb-7">
        <KpiTile icon={DollarSign} label="TikTok Shop GMV" value={fmtUSD(k.TIKTOK_GMV_30D)} accent="text-brand2" />
        <KpiTile icon={TrendingUp} label="Blended ROAS" value={k.BLENDED_ROAS ? `${k.BLENDED_ROAS}x` : '-'} accent="text-lime" />
        <KpiTile icon={DollarSign} label="Creator Spend" value={fmtUSD(k.INFLUENCER_SPEND_30D)} accent="text-amber" />
        <KpiTile icon={Flame} label="Trending Now" value={fmtNum(k.TRENDING_COUNT)} accent="text-flame" />
        <KpiTile icon={Package} label="Stockout Risks" value={fmtNum(k.STOCKOUT_COUNT)} accent="text-brand2" />
        <KpiTile icon={Zap} label="Immediate NBAs" value={fmtNum(k.IMMEDIATE_NBA)} accent="text-brand" />
      </div>

      <LiveSignalFeed />

      <div className="card p-5">
        <div className="font-bold mb-1">Top product × market by momentum</div>
        <div className="text-xs text-muted mb-4">7-day posting velocity vs 30-day baseline (1.0× = normal pace)</div>
        <ResponsiveContainer width="100%" height={320}>
          <BarChart data={vir} layout="vertical" margin={{ left: 40, right: 40 }}>
            <XAxis type="number" domain={[0, 'dataMax']} stroke="#7A7264" fontSize={12} tickFormatter={(v: number) => `${v}×`} />
            <YAxis type="category" dataKey={(d: any) => `${d.PRODUCT_NAME} · ${d.MARKET_NAME}`} width={230} stroke="#7A7264" fontSize={11} />
            <Tooltip
              contentStyle={{ background: '#FFFFFF', border: '1px solid #E7E0D5', borderRadius: 12, color: '#1A1410' }}
              formatter={(v: number, _n: any, p: any) => [`${v}× baseline · ${p?.payload?.TREND_DIRECTION ?? ''}`, 'Velocity']}
            />
            <ReferenceLine x={1} stroke="#B9B0A2" strokeDasharray="4 4" />
            <Bar dataKey="VELOCITY_RATIO" radius={[0, 6, 6, 0]}>
              {vir.map((d, i) => <Cell key={i} fill={trendColor[d.TREND_DIRECTION] ?? '#7A7264'} />)}
            </Bar>
          </BarChart>
        </ResponsiveContainer>
        <div className="text-xs text-muted mt-2 flex flex-wrap gap-4">
          <span className="flex items-center gap-1"><span className="w-3 h-3 rounded inline-block" style={{ background: trendColor.Ascending }} /> Ascending</span>
          <span className="flex items-center gap-1"><span className="w-3 h-3 rounded inline-block" style={{ background: trendColor.Peak }} /> Peak</span>
          <span className="flex items-center gap-1"><span className="w-3 h-3 rounded inline-block" style={{ background: trendColor.Declining }} /> Declining</span>
          <span className="flex items-center gap-1"><span className="w-3 h-3 rounded inline-block" style={{ background: trendColor.Tapering }} /> Tapering</span>
        </div>
      </div>
      </>
      )}
    </div>
  );
}
