// Shimmer skeleton primitives for loading states.
export function Skel({ className = '', style }: { className?: string; style?: React.CSSProperties }) {
  return <div className={`shimmer rounded-md ${className}`} style={style} />;
}

// One NBA recommendation card placeholder.
export function SkeletonNBACard() {
  return (
    <div className="card p-4">
      <div className="flex items-start gap-3">
        <Skel className="h-4 w-4 rounded-full shrink-0 mt-0.5" />
        <div className="flex-1">
          <Skel className="h-2.5 w-40" />
          <Skel className="h-4 w-3/4 mt-2" />
        </div>
      </div>
      <div className="mt-3 space-y-2">
        <Skel className="h-3 w-full" />
        <Skel className="h-3 w-11/12" />
        <Skel className="h-3 w-2/3" />
      </div>
      <div className="mt-3 flex gap-2">
        <Skel className="h-5 w-24 rounded-full" />
        <Skel className="h-5 w-28 rounded-full" />
      </div>
    </div>
  );
}

// Three-column Command Center placeholder (mirrors the real bucket layout).
export function SkeletonNBABoard() {
  return (
    <div className="grid grid-cols-1 lg:grid-cols-3 gap-5">
      {[0, 1, 2].map((c) => (
        <div key={c}>
          <Skel className="h-10 w-full rounded-xl mb-3" />
          <div className="space-y-3">
            {Array.from({ length: c === 0 ? 3 : 2 }).map((_, i) => <SkeletonNBACard key={i} />)}
          </div>
        </div>
      ))}
    </div>
  );
}

// KPI tile row placeholder.
export function SkeletonKpis({ n = 6 }: { n?: number }) {
  return (
    <div className="grid grid-cols-2 lg:grid-cols-6 gap-4 mb-7">
      {Array.from({ length: n }).map((_, i) => (
        <div key={i} className="card p-4">
          <Skel className="h-2.5 w-24" />
          <Skel className="h-7 w-20 mt-3" />
        </div>
      ))}
    </div>
  );
}

// Horizontal-bar chart card placeholder.
export function SkeletonChart() {
  return (
    <div className="card p-5">
      <Skel className="h-4 w-72" />
      <Skel className="h-2.5 w-48 mt-2 mb-5" />
      <div className="space-y-3">
        {Array.from({ length: 9 }).map((_, i) => (
          <div key={i} className="flex items-center gap-3">
            <Skel className="h-3 w-48 shrink-0" />
            <Skel className="h-5 rounded" style={{ width: `${80 - i * 7}%` }} />
          </div>
        ))}
      </div>
    </div>
  );
}

// Generic table-in-a-card placeholder.
export function SkeletonTable({ rows = 8, cols = 7 }: { rows?: number; cols?: number }) {
  return (
    <div className="card overflow-hidden">
      <div className="bg-panel2/50 px-4 py-3 flex gap-6">
        {Array.from({ length: cols }).map((_, i) => <Skel key={i} className="h-3 flex-1" />)}
      </div>
      {Array.from({ length: rows }).map((_, r) => (
        <div key={r} className="border-t border-edge px-4 py-3.5 flex gap-6 items-center">
          {Array.from({ length: cols }).map((_, i) => <Skel key={i} className="h-3.5 flex-1" />)}
        </div>
      ))}
    </div>
  );
}

// Card-grid placeholder (Content Verification).
export function SkeletonCardGrid({ n = 8 }: { n?: number }) {
  return (
    <div className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-4 gap-4">
      {Array.from({ length: n }).map((_, i) => (
        <div key={i} className="card p-4">
          <div className="flex justify-between">
            <Skel className="h-3 w-28" />
            <Skel className="h-5 w-16 rounded-full" />
          </div>
          <Skel className="h-4 w-40 mt-3" />
          <Skel className="h-2.5 w-32 mt-2" />
          <Skel className="h-3 w-full mt-3" />
          <Skel className="h-3 w-5/6 mt-2" />
        </div>
      ))}
    </div>
  );
}

// Drawer body placeholder (NBA detail).
export function SkeletonDrawerBody() {
  return (
    <div className="px-6 py-5">
      <div className="space-y-2.5 mb-5">
        <Skel className="h-3.5 w-full" />
        <Skel className="h-3.5 w-11/12" />
        <Skel className="h-3.5 w-3/4" />
      </div>
      <div className="flex gap-2 mb-5">
        <Skel className="h-6 w-24 rounded-full" />
        <Skel className="h-6 w-28 rounded-full" />
      </div>
      <div className="grid grid-cols-2 gap-2 mb-5">
        {Array.from({ length: 4 }).map((_, i) => (
          <div key={i} className="card px-3 py-2">
            <Skel className="h-2.5 w-20" />
            <Skel className="h-4 w-16 mt-2" />
          </div>
        ))}
      </div>
      <Skel className="h-3 w-40 mb-2" />
      <SkeletonTable rows={5} cols={5} />
    </div>
  );
}
