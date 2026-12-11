"use client";

import { useEffect } from 'react';
import { useSession } from 'next-auth/react';
import { useRouter } from 'next/navigation';
import Link from 'next/link';
import { canViewGuild, GUILD_NAMES, GUILD_PATHS, hasAuctionAccess, userGuilds, GuildType } from '@/lib/membership';
import { useMembership } from './MembershipProvider';

// 길드 경매 페이지 접근: 해당 길드 디스코드 역할이 있거나 관리자
export default function GuildAccessGate({ children, allowedGuild }: { children: React.ReactNode; allowedGuild: GuildType }) {
  const { data: session, status } = useSession();
  const membership = useMembership();
  const router = useRouter();
  const blocked = !!session && hasAuctionAccess(session.user) && !canViewGuild(session.user, allowedGuild);
  const otherGuild = blocked ? userGuilds(session?.user)[0] : undefined;

  // 다른 길드 역할만 있으면 그 길드 경매로 바로 이동 (예: 크랙 길드원이 세계수 메인 주소로 접속)
  useEffect(() => {
    if (otherGuild) router.replace(GUILD_PATHS[otherGuild]);
  }, [otherGuild, router]);

  if (status === 'loading') return <div className="py-20 text-center text-gray-600">로그인 확인 중...</div>;
  if (!session) return <div className="py-20 text-center"><h2 className="text-2xl font-bold">로그인이 필요합니다</h2><p className="mt-4 text-gray-600">상단에서 Discord 계정으로 로그인해주세요.</p></div>;
  if (!hasAuctionAccess(session.user)) return <div className="py-20 text-center"><h2 className="text-2xl font-bold">접근 권한이 없습니다</h2><p className="mt-4 text-gray-600">디스코드 서버에서 세계수 또는 크랙 역할을 받은 뒤 다시 로그인해주세요.</p></div>;

  if (!canViewGuild(session.user, allowedGuild)) {
    const mine = userGuilds(session.user)[0];
    return <div className="py-20 text-center">
      <h2 className="text-2xl font-bold">접근 권한이 없습니다</h2>
      <p className="mt-4 text-gray-600">{GUILD_NAMES[allowedGuild]} 디스코드 역할이 있어야 이용할 수 있습니다.</p>
      {mine && <Link href={GUILD_PATHS[mine]} className="mt-4 inline-block text-blue-600 underline">{GUILD_NAMES[mine]} 경매로 이동</Link>}
    </div>;
  }

  // 관리자가 다른 길드 경매를 보는 경우 등: 볼 수는 있지만 입찰 불가 사유 안내
  const reason = membership.blockReason(allowedGuild);
  return <>
    {reason && <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 pt-4">
      <div className="rounded-2xl border border-blue-100 bg-blue-50 p-4 text-sm text-blue-900" role="status">
        <p>{reason}</p>
        <p className="mt-1">경매 품목과 마감된 낙찰 내역은 계속 확인할 수 있습니다.</p>
      </div>
    </div>}
    {children}
  </>;
}
