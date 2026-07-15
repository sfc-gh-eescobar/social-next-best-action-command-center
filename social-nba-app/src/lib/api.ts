const J = (r: Response) => r.json().then((d) => (d.error ? Promise.reject(d.error) : d.data));

export const api = {
  kpis: () => fetch('/api/kpis').then(J),
  nba: () => fetch('/api/nba').then(J),
  nbaDetail: (recId: number) => fetch(`/api/nba-detail?recId=${recId}`).then(J),
  virality: () => fetch('/api/virality').then(J),
  spillover: () => fetch('/api/spillover').then(J),
  creators: () => fetch('/api/creators').then(J),
  content: (verified?: 'true' | 'false') => fetch(`/api/content${verified ? `?verified=${verified}` : ''}`).then(J),
  contentSearch: (q: string) => fetch(`/api/content-search?q=${encodeURIComponent(q)}`).then(J),
  simulate: () => fetch('/api/simulate', { method: 'POST' }).then(J),
  resetSim: () => fetch('/api/simulate/reset', { method: 'POST' }).then(J),
};

export type ChatTable = { type: 'table'; title?: string; columns: string[]; rows: any[][] };
export type ChatEvent =
  | { type: 'text'; text: string }
  | { type: 'thinking'; text: string }
  | { type: 'status'; text: string }
  | { type: 'tool'; name: string }
  | ChatTable
  | { type: 'warning'; text: string }
  | { type: 'error'; text: string }
  | { type: 'done' };

export async function streamChat(
  message: string,
  history: { role: string; content: string }[],
  onEvent: (e: ChatEvent) => void
) {
  const res = await fetch('/api/chat', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ message, history }),
  });
  if (!res.body) return;
  const reader = res.body.getReader();
  const dec = new TextDecoder();
  let buf = '';
  while (true) {
    const { done, value } = await reader.read();
    if (done) break;
    buf += dec.decode(value, { stream: true });
    const lines = buf.split('\n');
    buf = lines.pop() || '';
    for (const line of lines) {
      const t = line.trim();
      if (!t.startsWith('data:')) continue;
      const p = t.slice(5).trim();
      if (p === '[DONE]') return;
      try {
        const evt = JSON.parse(p) as ChatEvent;
        if (evt.type === 'done') return;
        onEvent(evt);
      } catch {}
    }
  }
}

export const fmtUSD = (n: number, c = 'USD') => {
  if (n == null || isNaN(n)) return '-';
  const abs = Math.abs(n);
  const sym = c === 'USD' ? '$' : '';
  if (abs >= 1e9) return `${sym}${(n / 1e9).toFixed(2)}B`;
  if (abs >= 1e6) return `${sym}${(n / 1e6).toFixed(1)}M`;
  if (abs >= 1e3) return `${sym}${(n / 1e3).toFixed(1)}K`;
  return `${sym}${n.toFixed(0)}`;
};
export const fmtNum = (n: number) => (n == null || isNaN(n) ? '-' : Intl.NumberFormat('en').format(Math.round(n)));
