import 'next-auth';
import 'next-auth/jwt';

type GuildType = 'guild1' | 'guild2';

declare module "next-auth" {
  interface User {
    canUseAuction?: boolean
    displayName?: string
    isAdmin?: boolean
    guilds?: GuildType[]
  }

  interface Session {
    user: {
      /** 관리자이거나 세계수/크랙 역할 중 하나라도 있으면 true */
      canUseAuction?: boolean
      id: string
      name?: string | null
      email?: string | null
      image?: string | null
      /** 디스코드 서버 닉네임 (입찰·거래 닉네임으로 사용) */
      displayName?: string
      isAdmin?: boolean
      /** 디스코드 역할로 정해지는 소속 길드 (guild1 = 세계수, guild2 = 크랙) */
      guilds?: GuildType[]
      /** 정정 신청 목록 보기·처리 권한 (CORRECTION_APPROVER_IDS) */
      canApproveCorrections?: boolean
    }
  }
}

declare module "next-auth/jwt" {
  interface JWT {
    canUseAuction?: boolean
    displayName?: string
    isAdmin?: boolean
    guilds?: GuildType[]
    rolesCheckedAt?: number
  }
}
