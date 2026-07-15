import { useEffect, useState } from 'react';
import { BadgeCheck, ShieldAlert, Search, Clapperboard, Sparkles } from 'lucide-react';
import { api, fmtNum, fmtUSD } from '../lib/api';
import { SkeletonCardGrid } from '../components/Skeleton';

function PostCard({ v, isSearch }: { v: any; isSearch?: boolean }) {
  const verified = v.IS_VERIFIED;
  return (
    <div className="card p-4">
      <div className="flex items-start justify-between gap-2">
        <div className="flex items-center gap-2 text-brand text-xs font-semibold">
          <Clapperboard size={14} /> {v.PLATFORM || 'tiktok'} · {v.POST_KEY}
        </div>
        {verified ? (
          <span className="pill bg-lime/15 text-lime"><BadgeCheck size={12} /> Verified</span>
        ) : (
          <span className="pill bg-brand2/15 text-brand2"><ShieldAlert size={12} /> Not featured</span>
        )}
      </div>
      <div className="mt-2 font-semibold leading-snug">Tagged: {v.CAMPAIGN_PRODUCT}</div>
      <div className="text-xs text-muted">{v.USERNAME} · {v.MARKET_NAME || v.HOME_REGION}</div>
      {v.DETECTED_PRODUCT && v.DETECTED_PRODUCT !== v.CAMPAIGN_PRODUCT && (
        <div className="text-xs text-amber mt-1">Detected: {v.DETECTED_PRODUCT}</div>
      )}
      {v.MISMATCH_REASON && <div className="text-sm text-brand2/90 mt-2 italic">⚠ {v.MISMATCH_REASON}</div>}
      {v.AI_DESCRIPTION && !v.MISMATCH_REASON && <div className="text-sm text-ink/75 mt-2 italic">“{v.AI_DESCRIPTION}”</div>}
      <div className="mt-3 flex items-center gap-3 text-xs text-muted flex-wrap">
        {v.TOTAL_IMPRESSIONS != null && <span>{fmtNum(v.TOTAL_IMPRESSIONS)} impressions</span>}
        {v.EMV != null && <span>· {fmtUSD(v.EMV)} EMV</span>}
        {v.PRODUCT_CONFIDENCE && <span>· {v.PRODUCT_CONFIDENCE} conf.</span>}
        {isSearch && <span className="pill bg-brand/15 text-brand"><Sparkles size={11} /> match</span>}
      </div>
    </div>
  );
}

export default function VideoEvidence() {
  const [tab, setTab] = useState<'all' | 'true' | 'false'>('all');
  const [posts, setPosts] = useState<any[]>([]);
  const [loadingPosts, setLoadingPosts] = useState(true);
  const [q, setQ] = useState('');
  const [results, setResults] = useState<any[] | null>(null);
  const [searching, setSearching] = useState(false);

  useEffect(() => {
    setLoadingPosts(true);
    api.content(tab === 'all' ? undefined : tab).then(setPosts).finally(() => setLoadingPosts(false));
  }, [tab]);

  const runSearch = async () => {
    if (!q.trim()) { setResults(null); return; }
    setSearching(true);
    try { setResults(await api.contentSearch(q)); } finally { setSearching(false); }
  };

  return (
    <div className="p-7">
      <h1 className="text-2xl font-extrabold">Content Verification</h1>
      <p className="text-muted text-sm mt-1 mb-5">
        Cross-checks every SignalIQ creator post: does the detected product match the tagged campaign product? Powers semantic search across post content (AI description, caption, hook).
      </p>

      <div className="card p-3 mb-6 flex items-center gap-2">
        <Search size={18} className="text-muted ml-1" />
        <input
          value={q}
          onChange={(e) => setQ(e.target.value)}
          onKeyDown={(e) => e.key === 'Enter' && runSearch()}
          placeholder="Semantic search — e.g. 'frozen protein dessert at home', 'salon blowout', 'red light skincare'"
          className="flex-1 bg-transparent outline-none text-sm py-2"
        />
        <button onClick={runSearch} className="btn bg-brand/20 text-brand">{searching ? 'Searching…' : 'Search'}</button>
        {results && <button onClick={() => { setResults(null); setQ(''); }} className="btn text-muted hover:bg-panel2">Clear</button>}
      </div>

      {results ? (
        <>
          <div className="text-sm text-muted mb-3">{results.length} semantically matched posts</div>
          <div className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-4 gap-4">
            {results.map((v) => <PostCard key={v.POST_KEY} v={v} isSearch />)}
          </div>
        </>
      ) : searching ? (
        <SkeletonCardGrid n={8} />
      ) : (
        <>
          <div className="flex gap-1 mb-4">
            {[['all', 'All'], ['true', 'Verified'], ['false', 'Not featured (flagged)']].map(([k, l]) => (
              <button key={k} onClick={() => setTab(k as any)}
                className={`btn ${tab === k ? 'bg-brand/20 text-brand' : 'text-muted hover:bg-panel2'}`}>{l}</button>
            ))}
          </div>
          {loadingPosts ? (
            <SkeletonCardGrid n={8} />
          ) : (
            <div className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-4 gap-4">
              {posts.map((v) => <PostCard key={v.POST_KEY} v={v} />)}
            </div>
          )}
        </>
      )}
    </div>
  );
}
