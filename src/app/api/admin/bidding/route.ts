import { getServerSession } from 'next-auth/next';
import { authOptions } from '@/lib/auth';
import { createAdminClient } from '@/lib/supabase/admin';
import { membershipError, privateJson, readAuctionSettings, validMembershipWrite } from '@/lib/membership-server';

export const dynamic = 'force-dynamic';

/** 관리자: 신규 입찰 일시 중지 / 재개 (세계수·크랙 공통) */
export async function GET() {
  try {
    const session = await getServerSession(authOptions);
    if (!session?.user?.id || !session.user.isAdmin) return privateJson({ error: '관리자만 이용할 수 있습니다.' }, 403);
    return privateJson({ settings: await readAuctionSettings() });
  } catch (error) {
    return membershipError(error);
  }
}

export async function POST(request: Request) {
  try {
    if (!validMembershipWrite(request)) return privateJson({ error: '허용되지 않은 요청입니다.' }, 403);
    const session = await getServerSession(authOptions);
    if (!session?.user?.id || !session.user.isAdmin) return privateJson({ error: '관리자만 이용할 수 있습니다.' }, 403);
    const body = await request.json();
    if (typeof body?.paused !== 'boolean') return privateJson({ error: '요청 형식을 확인해주세요.' }, 400);
    const reason = typeof body.reason === 'string' ? body.reason.trim() : '';
    if (!reason || reason.length > 1000) return privateJson({ error: '사유를 1,000자 이내로 입력해주세요.' }, 400);
    // 변경 기록은 DB 함수가 guild_membership_events 에 남깁니다.
    const { error } = await createAdminClient().rpc('auction_membership_command', {
      p_actor: session.user.id,
      p_action: body.paused ? 'pause' : 'resume_bidding',
      p_data: { reason },
    });
    if (error) throw error;
    return privateJson({ settings: await readAuctionSettings() });
  } catch (error) {
    return membershipError(error);
  }
}
