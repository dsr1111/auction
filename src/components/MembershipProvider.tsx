"use client";

import { createContext, useCallback, useContext, useEffect, useRef, useState } from 'react';
import { useSession } from 'next-auth/react';
import { auctionNickname, bidBlockReason, hasAuctionAccess, userGuilds, type GuildType, type MembershipSettings } from '@/lib/membership';

// 길드 소속은 디스코드 역할(세션)로 정해지고, 여기서는 입찰 일시정지 설정만 서버에서 받아옵니다.
type MembershipContextValue = {
  guilds: GuildType[];
  nickname: string;
  settings: MembershipSettings | null;
  loading: boolean;
  refresh: () => Promise<void>;
  blockReason: (guild: GuildType) => string | null;
};
const MembershipContext = createContext<MembershipContextValue | null>(null);

export function MembershipProvider({ children }: { children: React.ReactNode }) {
  const { data: session, status } = useSession();
  const user = session?.user;
  const eligible = hasAuctionAccess(user);
  const [settings, setSettings] = useState<MembershipSettings | null>(null);
  const [loading, setLoading] = useState(true);
  const controller = useRef<AbortController | null>(null);

  const refresh = useCallback(async () => {
    controller.current?.abort();
    const abort = new AbortController();
    controller.current = abort;
    if (!eligible) { setSettings(null); setLoading(false); return; }
    try {
      const response = await fetch('/api/membership', { cache: 'no-store', signal: abort.signal });
      const data = await response.json();
      if (!abort.signal.aborted && response.ok) setSettings(data.settings ?? null);
    } catch {
      // 다음 자동 갱신 때 다시 시도
    } finally {
      if (!abort.signal.aborted) setLoading(false);
    }
  }, [eligible]);

  useEffect(() => {
    void refresh();
    const onFocus = () => { void refresh(); };
    const interval = window.setInterval(onFocus, 30_000);
    window.addEventListener('focus', onFocus);
    return () => { controller.current?.abort(); window.clearInterval(interval); window.removeEventListener('focus', onFocus); };
  }, [refresh]);

  const blockReason = (guild: GuildType) => {
    if (status === 'loading') return '로그인 확인 중';
    return bidBlockReason(user, guild, settings);
  };

  return (
    <MembershipContext.Provider value={{ guilds: userGuilds(user), nickname: auctionNickname(user), settings, loading, refresh, blockReason }}>
      {children}
    </MembershipContext.Provider>
  );
}

export function useMembership() {
  const context = useContext(MembershipContext);
  if (!context) throw new Error('MembershipProvider is required');
  return context;
}
