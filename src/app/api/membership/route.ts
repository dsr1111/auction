import { getServerSession } from 'next-auth/next';
import { authOptions } from '@/lib/auth';
import { hasAuctionAccess } from '@/lib/membership';
import { readAuctionSettings, privateJson, membershipError } from '@/lib/membership-server';

export const dynamic = 'force-dynamic';

/** 입찰 일시정지 여부 (길드 소속은 디스코드 역할로 세션에 들어 있음) */
export async function GET() {
  try {
    const session = await getServerSession(authOptions);
    if (!session?.user?.id) return privateJson({ error: '로그인이 필요합니다.' }, 401);
    if (!hasAuctionAccess(session.user)) return privateJson({ error: '세계수 또는 크랙 디스코드 역할이 필요합니다.' }, 403);
    return privateJson({ settings: await readAuctionSettings() });
  } catch (error) {
    return membershipError(error);
  }
}
