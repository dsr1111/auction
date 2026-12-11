// 길드 소속 = 디스코드 서버 역할 (사이트 가입 신청·승인 없음)
//   세계수 역할(DISCORD_GUILD1_ROLE_ID) → guild1, 크랙 역할(DISCORD_GUILD2_ROLE_ID) → guild2
// 입찰·거래 닉네임 = 디스코드 서버 닉네임 (session.user.displayName)

export type GuildType = 'guild1' | 'guild2';
export const GUILD_NAMES: Record<GuildType, string> = { guild1: '세계수', guild2: '크랙' };
export const GUILD_PATHS: Record<GuildType, string> = { guild1: '/', guild2: '/crack' };

export type MembershipSettings = { bidding_paused: boolean };

type AccessUser = {
  canUseAuction?: boolean;
  isAdmin?: boolean;
  guilds?: GuildType[];
  displayName?: string;
  name?: string | null;
} | null | undefined;

export function userGuilds(user: AccessUser): GuildType[] {
  return Array.isArray(user?.guilds) ? user.guilds.filter((g): g is GuildType => g === 'guild1' || g === 'guild2') : [];
}

/** 사이트 이용 가능: 관리자이거나 세계수/크랙 역할 중 하나라도 있음 */
export function hasAuctionAccess(user: AccessUser): boolean {
  if (!user) return false;
  return user.isAdmin === true || userGuilds(user).length > 0;
}

/** 해당 길드 경매 페이지를 볼 수 있음 (관리자는 둘 다) */
export function canViewGuild(user: AccessUser, guild: GuildType): boolean {
  return !!user && (user.isAdmin === true || userGuilds(user).includes(guild));
}

/** 입찰·거래에 표시할 닉네임: 디스코드 서버 닉네임 */
export function auctionNickname(user: AccessUser): string {
  return (user?.displayName || user?.name || '').trim().slice(0, 100);
}

/** 입찰할 수 없는 이유 (없으면 null). 입찰은 관리자도 해당 길드 역할이 있어야 가능 */
export function bidBlockReason(user: AccessUser, guild: GuildType, settings: MembershipSettings | null): string | null {
  if (!user) return '로그인이 필요합니다.';
  if (settings?.bidding_paused) return '신규 입찰이 일시 중지되었습니다.';
  if (!userGuilds(user).includes(guild)) return `${GUILD_NAMES[guild]} 디스코드 역할이 있어야 입찰할 수 있습니다.`;
  if (!auctionNickname(user)) return '디스코드 서버 닉네임을 확인할 수 없습니다.';
  return null;
}
