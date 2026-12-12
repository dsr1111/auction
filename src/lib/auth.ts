/* eslint-disable @typescript-eslint/no-explicit-any */
import DiscordProvider from 'next-auth/providers/discord';
import { isCorrectionApprover } from '@/lib/correction-approvers';
import type { GuildType } from '@/lib/membership';

interface DiscordGuildMember {
  user: {
    id: string;
    username: string;
    global_name?: string;
  };
  nick?: string;
  roles: string[];
}

interface ExtendedUser {
  id: string;
  name?: string | null;
  email?: string | null;
  image?: string | null;
  displayName?: string;
  isAdmin?: boolean;
  canUseAuction?: boolean;
  canApproveCorrections?: boolean;
  guilds?: GuildType[];
}

interface DiscordAccount {
  provider: string;
  access_token?: string;
}

/**
 * 디스코드 서버 역할 → 사이트 권한
 * - DISCORD_GUILD1_ROLE_ID: 세계수 길드원 (세계수 경매 입찰)
 * - DISCORD_GUILD2_ROLE_ID: 크랙 길드원 (크랙 경매 입찰)
 * - DISCORD_ADMIN_ROLE_ID(_2): 관리자 (두 경매 모두 관리, 입찰은 길드 역할이 있어야 가능)
 * 표시 이름(입찰·거래 닉네임)은 디스코드 서버 닉네임을 씁니다.
 */
type DiscordAccess = { displayName: string; isAdmin: boolean; guilds: GuildType[] };

function accessFromMember(member: DiscordGuildMember): DiscordAccess {
  const has = (roleId?: string) => !!roleId && member.roles.includes(roleId);
  const guilds: GuildType[] = [];
  if (has(process.env.DISCORD_GUILD1_ROLE_ID)) guilds.push('guild1');
  if (has(process.env.DISCORD_GUILD2_ROLE_ID)) guilds.push('guild2');
  return {
    displayName: (member.nick || member.user.global_name || member.user.username || '').trim(),
    isAdmin: has(process.env.DISCORD_ADMIN_ROLE_ID) || has(process.env.DISCORD_ADMIN_ROLE_ID_2),
    guilds,
  };
}

/** 봇으로 서버 멤버 정보를 조회. 서버를 나갔으면 'gone', 확인 실패면 null */
async function fetchMemberWithBot(userId: string): Promise<DiscordGuildMember | 'gone' | null> {
  const guildId = process.env.DISCORD_GUILD_ID;
  const botToken = process.env.DISCORD_BOT_TOKEN;
  if (!guildId || !botToken) return null;
  try {
    const res = await fetch(`https://discord.com/api/v10/guilds/${guildId}/members/${userId}`, {
      headers: { Authorization: `Bot ${botToken}` },
      cache: 'no-store',
    });
    if (res.ok) return (await res.json()) as DiscordGuildMember;
    const body = (await res.json().catch(() => null)) as { code?: number; message?: string } | null;
    // 10007 Unknown Member = 서버를 나간 사람 → 권한 제거.
    // 그 밖의 404(10004 Unknown Guild: 봇이 서버에 없거나 서버 ID가 틀림)나 401/403 등은
    // 설정 문제이므로 권한을 지우지 않고 기존 권한을 유지합니다.
    // (10013 Unknown User = 삭제된 계정도 같은 처리)
    if (res.status === 404 && (body?.code === 10007 || body?.code === 10013)) return 'gone';
    console.error('Discord bot member lookup failed:', res.status, body?.code, body?.message);
    return null;
  } catch (error) {
    console.error('Discord bot member lookup failed:', error);
    return null;
  }
}

// 로그인 후 디스코드 역할이 바뀌어도 다시 로그인하지 않고 반영되도록 주기적으로 다시 확인합니다.
const ROLE_REFRESH_MS = 5 * 60 * 1000;
// 같은 사람에 대한 조회가 몰리지 않도록 서버 메모리에 잠깐 보관
const recentLookups = new Map<string, { at: number; result: Promise<DiscordGuildMember | 'gone' | null> }>();

function lookupMemberCached(userId: string) {
  const now = Date.now();
  const cached = recentLookups.get(userId);
  if (cached && now - cached.at < 60_000) return cached.result;
  const result = fetchMemberWithBot(userId);
  recentLookups.set(userId, { at: now, result });
  if (recentLookups.size > 2000) {
    for (const [key, value] of recentLookups) if (now - value.at >= 60_000) recentLookups.delete(key);
  }
  return result;
}

function applyAccess(target: any, access: DiscordAccess) {
  target.displayName = access.displayName;
  target.isAdmin = access.isAdmin;
  target.guilds = access.guilds;
  target.canUseAuction = access.isAdmin || access.guilds.length > 0;
}

export const authOptions = {
  providers: [
    DiscordProvider({
      clientId: process.env.DISCORD_CLIENT_ID!,
      clientSecret: process.env.DISCORD_CLIENT_SECRET!,
      // Discord OAuth callbacks include the RFC 9207 `iss` parameter.
      // NextAuth v4/openid-client requires the expected issuer to validate it.
      issuer: 'https://discord.com',
      authorization: {
        params: {
          scope: 'identify guilds guilds.members.read',
        },
      },
      profile(profile) {
        return {
          id: profile.id,
          name: profile.username,
          email: profile.email,
          image: profile.avatar ? `https://cdn.discordapp.com/avatars/${profile.id}/${profile.avatar}.webp` : null,
        };
      },
    }),
  ],
  debug: process.env.NODE_ENV === 'development',
  callbacks: {
    async signIn({ user, account }: { user: ExtendedUser; account: DiscordAccount | null }) {
      if (account?.provider !== 'discord') return false; // Discord가 아닌 경우 로그인 거부
      try {
        const guildId = process.env.DISCORD_GUILD_ID;
        if (!guildId || (!account.access_token && !process.env.DISCORD_BOT_TOKEN)) {
          console.error('Discord login configuration is incomplete');
          return false;
        }

        let member: DiscordGuildMember | null = null;

        // 우선 OAuth에서 동의받은 guilds.members.read 권한으로 본인의 멤버 정보를 조회합니다.
        if (account.access_token) {
          const oauthResponse = await fetch(`https://discord.com/api/v10/users/@me/guilds/${guildId}/member`, {
            headers: { Authorization: `Bearer ${account.access_token}` },
            cache: 'no-store',
          });
          if (oauthResponse.ok) member = (await oauthResponse.json()) as DiscordGuildMember;
          else console.error('Discord OAuth member lookup failed:', oauthResponse.status);
        }

        // OAuth 조회가 실패하면 서버에 초대된 봇으로 한 번 더 확인합니다.
        if (!member) {
          const botResult = await fetchMemberWithBot(user.id);
          if (botResult && botResult !== 'gone') member = botResult;
        }

        if (!member) return false; // 디스코드 서버 멤버가 아니거나 확인 실패 → 로그인 거부
        applyAccess(user, accessFromMember(member));
        return true; // 역할이 없어도 로그인은 되고, 각 페이지에서 권한 안내
      } catch (error) {
        console.error('Discord sign-in callback failed:', error);
        return false;
      }
    },
    async jwt({ token, user }: { token: any; user: any }) {
      if (user) {
        token.id = user.id;
        token.displayName = user.displayName;
        token.isAdmin = user.isAdmin === true;
        token.guilds = user.guilds ?? [];
        token.rolesCheckedAt = Date.now();
      } else if (token.id && (!Array.isArray(token.guilds) || Date.now() - (token.rolesCheckedAt ?? 0) > ROLE_REFRESH_MS)) {
        // 예전 방식 세션이거나 확인한 지 오래됐으면 디스코드 역할을 다시 확인
        const result = await lookupMemberCached(token.id);
        if (result === 'gone') {
          applyAccess(token, { displayName: token.displayName ?? '', isAdmin: false, guilds: [] });
          token.rolesCheckedAt = Date.now();
        } else if (result) {
          applyAccess(token, accessFromMember(result));
          token.rolesCheckedAt = Date.now();
        } else if (!Array.isArray(token.guilds)) {
          token.guilds = []; // 확인 실패 + 예전 세션: 길드 권한 없이 (다음 확인 때 다시 시도)
        }
      }
      token.canUseAuction = token.isAdmin === true || (Array.isArray(token.guilds) && token.guilds.length > 0);
      // 예전 방식의 값 정리
      delete token.guild1Member;
      delete token.guild2Member;
      delete token.isGuild1Member;
      delete token.isGuild2Member;
      delete token.isAdminGuild1;
      delete token.isAdminGuild2;
      return token;
    },
    async session({ session, token }: { session: any; token: any }) {
      if (token) {
        const u = session.user as ExtendedUser;
        u.id = token.id as string;
        u.displayName = token.displayName as string;
        u.isAdmin = token.isAdmin === true;
        u.guilds = Array.isArray(token.guilds) ? token.guilds : [];
        u.canUseAuction = token.canUseAuction === true;
        // 매 요청마다 계산 → 환경변수만 바꾸면 다시 로그인하지 않아도 반영
        u.canApproveCorrections = isCorrectionApprover(token.id, token.isAdmin);
      }
      return session;
    },
  },
  pages: {
    signIn: '/auth/signin',
    error: '/auth/error',
  },
};
