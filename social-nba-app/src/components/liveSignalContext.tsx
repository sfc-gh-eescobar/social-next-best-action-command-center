import { createContext, useCallback, useContext, useEffect, useRef, useState, type ReactNode } from 'react';
import { api } from '../lib/api';

export type NbaRec = {
  REC_ID: number; URGENCY: string; TRIGGER_TYPE: string;
  PRODUCT_NAME?: string; MARKET_NAME?: string; CREATOR_NAME?: string;
  HEADLINE: string; ACTION_1: string; ACTION_2: string; ACTION_3: string;
  PROJECTED_ROI_UPLIFT?: string; CONFIDENCE?: string; RISK_NOTE?: string;
  EVIDENCE_POST_KEY?: string; SOURCE?: string;
};

export type FeedEvent = { recId: number; ts: number; headline: string; trigger: string; subject: string };
export type Toast = { id: number; headline: string; trigger: string };

type Ctx = {
  nbas: NbaRec[];
  loading: boolean;
  live: boolean;
  feed: FeedEvent[];
  unseenCount: number;
  isNew: (id: number) => boolean;
  markAllSeen: () => void;
  simulate: () => Promise<void>;
  reset: () => Promise<void>;
  toasts: Toast[];
  dismissToast: (id: number) => void;
};

const LiveCtx = createContext<Ctx>(null as any);
export const useLive = () => useContext(LiveCtx);

const POLL_MS = 10_000;

export function LiveSignalProvider({ children }: { children: ReactNode }) {
  const [nbas, setNbas] = useState<NbaRec[]>([]);
  const [loading, setLoading] = useState(true);
  const [live, setLive] = useState(false);
  const [feed, setFeed] = useState<FeedEvent[]>([]);
  const [unseenCount, setUnseenCount] = useState(0);
  const [newIds, setNewIds] = useState<Set<number>>(new Set());
  const [toasts, setToasts] = useState<Toast[]>([]);

  const baseline = useRef<Set<number> | null>(null);
  const newIdsRef = useRef<Set<number>>(new Set());
  const toastSeq = useRef(0);

  const dismissToast = useCallback((id: number) => setToasts((t) => t.filter((x) => x.id !== id)), []);
  const addToast = useCallback((headline: string, trigger: string) => {
    const id = ++toastSeq.current;
    setToasts((t) => [...t, { id, headline, trigger }].slice(-3));
    setTimeout(() => dismissToast(id), 6500);
  }, [dismissToast]);

  // single poll: refresh the feed, then diff new REC_IDs against the baseline
  const poll = useCallback(async () => {
    try {
      const rows: NbaRec[] = await api.nba();
      setNbas(rows);
      setLive(true);
      setLoading(false);
      const ids = rows.map((r) => r.REC_ID);
      if (baseline.current == null) {
        baseline.current = new Set(ids); // first successful load = the "already seen" set
        return;
      }
      const fresh = rows.filter((r) => !baseline.current!.has(r.REC_ID) && !newIdsRef.current.has(r.REC_ID));
      if (fresh.length) {
        const next = new Set(newIdsRef.current);
        fresh.forEach((r) => next.add(r.REC_ID));
        newIdsRef.current = next;
        setNewIds(next);
        setFeed((f) => [
          ...fresh.map((r) => ({
            recId: r.REC_ID, ts: Date.now(), headline: r.HEADLINE, trigger: r.TRIGGER_TYPE,
            subject: r.PRODUCT_NAME || r.CREATOR_NAME || r.MARKET_NAME || '',
          })),
          ...f,
        ].slice(0, 20));
        setUnseenCount((c) => c + fresh.length);
        fresh.forEach((r) => addToast(r.HEADLINE, r.TRIGGER_TYPE));
      }
    } catch {
      setLive(false);
      setLoading(false);
    }
  }, [addToast]);

  useEffect(() => {
    poll();
    const t = setInterval(poll, POLL_MS);
    return () => clearInterval(t);
  }, [poll]);

  const isNew = useCallback((id: number) => newIds.has(id), [newIds]);
  const markAllSeen = useCallback(() => setUnseenCount(0), []);

  const simulate = useCallback(async () => {
    try { await api.simulate(); } catch { /* off-engine; poll will no-op */ }
    await poll();
  }, [poll]);

  const reset = useCallback(async () => {
    try { await api.resetSim(); } catch { /* ignore */ }
    baseline.current = null;        // re-baseline against the cleaned feed
    newIdsRef.current = new Set();
    setNewIds(new Set());
    setFeed([]);
    setUnseenCount(0);
    setToasts([]);
    await poll();
  }, [poll]);

  return (
    <LiveCtx.Provider value={{ nbas, loading, live, feed, unseenCount, isNew, markAllSeen, simulate, reset, toasts, dismissToast }}>
      {children}
    </LiveCtx.Provider>
  );
}
