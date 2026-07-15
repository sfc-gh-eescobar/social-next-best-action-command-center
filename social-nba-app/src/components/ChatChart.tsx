import { BarChart, Bar, XAxis, YAxis, CartesianGrid, Tooltip, Legend, ResponsiveContainer } from 'recharts';
import type { ChatTable } from '../lib/api';

// Brand palette (gold / mocha / muted / olive) — matches the dashboard.
const PALETTE = ['#A37C06', '#75291A', '#7A7264', '#A88B2D'];

// Strict numeric parse: accepts plain numbers / numeric strings (with thousands
// commas) only. Rejects "$5.0M", "41.31x", "50%" so those tables stay tabular.
function toNum(v: any): number | null {
  if (v == null) return null;
  if (typeof v === 'number') return Number.isFinite(v) ? v : null;
  const s = String(v).trim().replace(/,/g, '');
  if (s === '' || !/^-?\d*\.?\d+$/.test(s)) return null;
  const n = Number(s);
  return Number.isFinite(n) ? n : null;
}

export type ChartSpec = { data: any[]; series: string[]; labelKey: string };

// Decide whether a table is chartable and prepare the chart data.
export function analyzeTable(t: ChatTable): ChartSpec | null {
  const cols = t.columns || [];
  const rows = t.rows || [];
  if (cols.length < 2 || rows.length < 2) return null;

  // A column is "numeric" if every non-empty cell parses and it has >=2 values.
  const colIsNum = cols.map((_, j) => {
    let count = 0;
    for (const r of rows) {
      const v = r[j];
      if (v == null || String(v).trim() === '') continue;
      if (toNum(v) == null) return false;
      count++;
    }
    return count >= 2;
  });

  // Label = first non-numeric column; fall back to the first column.
  let labelIdx = colIsNum.findIndex((x) => !x);
  if (labelIdx === -1) labelIdx = 0;

  const seriesIdx = cols.map((_, j) => j).filter((j) => j !== labelIdx && colIsNum[j]).slice(0, 3);
  if (seriesIdx.length === 0) return null;

  // Magnitude compatibility: a bar chart shares one X axis, so mixing a ratio
  // (~5) with revenue (~30K) makes the small series vanish. Keep the primary
  // series, then only additional series whose scale is within ~25x of it.
  const magOf = (j: number) => {
    let m = 0;
    for (const r of rows) { const n = toNum(r[j]); if (n != null) m = Math.max(m, Math.abs(n)); }
    return m;
  };
  const primaryMag = magOf(seriesIdx[0]) || 1;
  const keptIdx = [
    seriesIdx[0],
    ...seriesIdx.slice(1).filter((j) => {
      const m = magOf(j);
      if (m === 0) return true;
      const ratio = m > primaryMag ? m / primaryMag : primaryMag / m;
      return ratio <= 25;
    }),
  ];

  const limited = rows.slice(0, 15);
  const data = limited.map((r) => {
    const o: any = { __label: r[labelIdx] == null ? '' : String(r[labelIdx]) };
    for (const j of keptIdx) o[cols[j]] = toNum(r[j]);
    return o;
  });
  const series = keptIdx.map((j) => cols[j]);
  // Single-series reads best sorted descending.
  if (series.length === 1) data.sort((a, b) => (b[series[0]] ?? -Infinity) - (a[series[0]] ?? -Infinity));
  return { data, series, labelKey: '__label' };
}

const fmtAxis = (n: number) => {
  const a = Math.abs(n);
  if (a >= 1e9) return (n / 1e9).toFixed(1) + 'B';
  if (a >= 1e6) return (n / 1e6).toFixed(1) + 'M';
  if (a >= 1e3) return (n / 1e3).toFixed(0) + 'K';
  return String(n);
};
const fmtVal = (n: any) => (typeof n === 'number' ? n.toLocaleString() : String(n));

export default function ChatChart({ spec, compact = false }: { spec: ChartSpec; compact?: boolean }) {
  const { data, series, labelKey } = spec;
  const rowH = series.length > 1 ? 30 : 26;
  const height = Math.min(380, Math.max(130, data.length * series.length * rowH + 40));
  const labelW = compact ? 92 : 150;
  const maxLabel = compact ? 15 : 24;
  return (
    <div className="rounded-lg border border-edge bg-panel2/30 p-2">
      <ResponsiveContainer width="100%" height={height}>
        <BarChart data={data} layout="vertical" margin={{ top: 4, right: 18, bottom: 4, left: 4 }} barCategoryGap={series.length > 1 ? '18%' : '24%'}>
          <CartesianGrid horizontal={false} stroke="#E7E0D5" />
          <XAxis type="number" stroke="#7A7264" fontSize={10} tickFormatter={fmtAxis} />
          <YAxis
            type="category"
            dataKey={labelKey}
            width={labelW}
            stroke="#7A7264"
            fontSize={10}
            tickFormatter={(s: string) => (s.length > maxLabel ? s.slice(0, maxLabel - 1) + '…' : s)}
          />
          <Tooltip
            contentStyle={{ background: '#FFFFFF', border: '1px solid #E7E0D5', borderRadius: 10, color: '#1A1410', fontSize: 12 }}
            formatter={fmtVal}
          />
          {series.length > 1 && <Legend wrapperStyle={{ fontSize: 11 }} />}
          {series.map((s, i) => (
            <Bar key={s} dataKey={s} fill={PALETTE[i % PALETTE.length]} radius={[0, 4, 4, 0]} />
          ))}
        </BarChart>
      </ResponsiveContainer>
    </div>
  );
}
