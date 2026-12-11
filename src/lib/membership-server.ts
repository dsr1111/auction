import 'server-only';
import { NextResponse } from 'next/server';
import { createAdminClient } from '@/lib/supabase/admin';
import { MembershipSettings } from '@/lib/membership';

/** 입찰 일시정지 등 경매 설정 (auction_membership_settings 1행) */
export async function readAuctionSettings(db = createAdminClient()): Promise<MembershipSettings> {
  const { data, error } = await db.from('auction_membership_settings').select('bidding_paused').eq('id', true).single();
  if (error) throw error;
  if (!data) throw new Error('Missing auction settings');
  return { bidding_paused: data.bidding_paused === true };
}

export function privateJson(body: unknown, status = 200) {
  return NextResponse.json(body, { status, headers: { 'Cache-Control': 'private, no-store' } });
}

/** Same-origin JSON writes; session identity/admin privileges are never read from the body. */
export function validMembershipWrite(request: Request) {
  const origin = request.headers.get('origin');
  return request.headers.get('content-type')?.split(';')[0].trim() === 'application/json'
    && request.headers.get('sec-fetch-site') !== 'cross-site'
    && (!origin || origin === new URL(request.url).origin);
}

export function membershipError(error: unknown) {
  const dbError = error as { code?: string; message?: string };
  if (dbError.code === 'P0001') return privateJson({ error: dbError.message }, 409);
  if (error instanceof SyntaxError) return privateJson({ error: '요청 형식을 확인해주세요.' }, 400);
  console.error('Auction settings operation failed:', error);
  return privateJson({ error: '설정을 확인하지 못했습니다. 잠시 후 다시 시도해주세요.' }, 503);
}
