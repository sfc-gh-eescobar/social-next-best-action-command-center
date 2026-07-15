import { createContext, useContext, useState, type ReactNode } from 'react';

type Seed = { text: string; n: number };
type Ctx = {
  open: boolean;
  seed?: Seed;
  resetKey: number;
  openChat: (prompt?: string) => void;
  close: () => void;
  newChat: () => void;
  launcherHidden: boolean;
  setLauncherHidden: (v: boolean) => void;
};

const ChatCtx = createContext<Ctx>({ open: false, resetKey: 0, openChat: () => {}, close: () => {}, newChat: () => {}, launcherHidden: false, setLauncherHidden: () => {} });
export const useChat = () => useContext(ChatCtx);

export function ChatProvider({ children }: { children: ReactNode }) {
  const [open, setOpen] = useState(false);
  const [seed, setSeed] = useState<Seed | undefined>();
  const [n, setN] = useState(0);
  const [resetKey, setResetKey] = useState(0);
  const [launcherHidden, setLauncherHidden] = useState(false);
  const openChat = (prompt?: string) => {
    setOpen(true);
    if (prompt) { const nn = n + 1; setN(nn); setSeed({ text: prompt, n: nn }); }
  };
  // clear the conversation: drop any pending seed so it can't re-fire, bump resetKey
  const newChat = () => { setSeed(undefined); setResetKey((k) => k + 1); };
  return (
    <ChatCtx.Provider value={{ open, seed, resetKey, openChat, close: () => setOpen(false), newChat, launcherHidden, setLauncherHidden }}>
      {children}
    </ChatCtx.Provider>
  );
}
