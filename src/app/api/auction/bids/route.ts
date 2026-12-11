import { NextRequest, NextResponse } from 'next/server';
import { getServerSession } from 'next-auth/next';
import { authOptions } from '@/lib/auth';
import { createAdminClient } from '@/lib/supabase/admin';
import { auctionNickname, bidBlockReason, hasAuctionAccess, type GuildType } from '@/lib/membership';
import { readAuctionSettings } from '@/lib/membership-server';

type SessionUser = {
  id?: string;
  name?: string | null;
  displayName?: string;
  isAdmin?: boolean;
  canUseAuction?: boolean;
  guilds?: GuildType[];
};

const MAX_BID_AMOUNT = 2_000_000_000;

function isGuildType(value: unknown): value is GuildType {
  return value === 'guild1' || value === 'guild2';
}

function getTables(guildType: GuildType) {
  return guildType === 'guild2'
    ? { itemsTable: 'items_guild2', historyTable: 'bid_history_guild2' }
    : { itemsTable: 'items', historyTable: 'bid_history' };
}

export async function GET(request: NextRequest) {
  try {
    const session = await getServerSession(authOptions);
    const user = session?.user as SessionUser | undefined;
    if (!user?.id) {
      return NextResponse.json({ error: '로그인이 필요합니다.' }, { status: 401 });
    }

    const guildTypeValue = request.nextUrl.searchParams.get('guildType');
    const itemId = Number(request.nextUrl.searchParams.get('itemId'));
    if (!isGuildType(guildTypeValue) || !Number.isInteger(itemId) || itemId <= 0) {
      return NextResponse.json({ error: '잘못된 요청입니다.' }, { status: 400 });
    }
    if (!hasAuctionAccess(user)) {
      return NextResponse.json({ error: '이 경매에 접근할 권한이 없습니다.' }, { status: 403 });
    }

    const { historyTable } = getTables(guildTypeValue);
    const supabase = createAdminClient();
    const { count, error } = await supabase
      .from(historyTable)
      .select('id', { count: 'exact', head: true })
      .eq('item_id', itemId)
      .eq('bidder_discord_id', user.id);

    if (error) throw error;
    return NextResponse.json({ count: count || 0 });
  } catch (error) {
    console.error('Bid count GET error:', error);
    return NextResponse.json({ error: '입찰 횟수를 확인하지 못했습니다.' }, { status: 500 });
  }
}

export async function POST(request: NextRequest) {
  try {
    const session = await getServerSession(authOptions);
    const user = session?.user as SessionUser | undefined;
    if (!user?.id) {
      return NextResponse.json({ error: '로그인이 필요합니다.' }, { status: 401 });
    }

    const body = await request.json();
    const guildType = body.guildType;
    const itemId = Number(body.itemId);
    const bidAmount = Number(body.bidAmount);
    const bidQuantity = Number(body.bidQuantity);

    if (!isGuildType(guildType)) {
      return NextResponse.json({ error: '경매 종류가 올바르지 않습니다.' }, { status: 400 });
    }
    if (!hasAuctionAccess(user)) {
      return NextResponse.json({ error: '이 경매에 접근할 권한이 없습니다.' }, { status: 403 });
    }
    if (!Number.isInteger(itemId) || itemId <= 0) {
      return NextResponse.json({ error: '경매 품목이 올바르지 않습니다.' }, { status: 400 });
    }
    if (!Number.isInteger(bidAmount) || bidAmount <= 0 || bidAmount > MAX_BID_AMOUNT || bidAmount % 10_000 !== 0) {
      return NextResponse.json({ error: '입찰 금액은 10,000bit 단위의 20억 이하 정수여야 합니다.' }, { status: 400 });
    }
    if (!Number.isInteger(bidQuantity) || bidQuantity <= 0) {
      return NextResponse.json({ error: '입찰 수량이 올바르지 않습니다.' }, { status: 400 });
    }

    const { itemsTable, historyTable } = getTables(guildType);
    const supabase = createAdminClient();
    // 입찰 가능 여부: 해당 길드 디스코드 역할(세션, 몇 분마다 디스코드에서 다시 확인) + 입찰 일시정지
    // 관리자도 해당 길드 역할이 있어야 입찰 가능. 일시정지는 DB 트리거에서도 한 번 더 확인합니다.
    const settings = await readAuctionSettings(supabase);
    const blocked = bidBlockReason(user, guildType, settings);
    if (blocked) return NextResponse.json({ error: blocked }, { status: 403 });
    // 입찰자 닉네임은 디스코드 서버 닉네임으로 고정 (클라이언트 입력 무시)
    const bidderName = auctionNickname(user);
    const { data: item, error: itemError } = await supabase
      .from(itemsTable)
      .select('id, price, quantity, end_time')
      .eq('id', itemId)
      .maybeSingle();

    if (itemError) throw itemError;
    if (!item) {
      return NextResponse.json({ error: '경매 품목을 찾을 수 없습니다.' }, { status: 404 });
    }
    if (item.end_time && new Date(item.end_time).getTime() <= Date.now()) {
      return NextResponse.json({ error: '경매가 이미 마감되었습니다.' }, { status: 409 });
    }
    if (bidAmount < item.price) {
      return NextResponse.json({ error: '입찰 금액은 시작가 이상이어야 합니다.' }, { status: 400 });
    }
    if (bidQuantity > (item.quantity || 1)) {
      return NextResponse.json({ error: `입찰 수량은 ${item.quantity || 1}개를 초과할 수 없습니다.` }, { status: 400 });
    }

    // 세계수·크랙 공통: 아이템당 1인 최대 3회 입찰
    const { count: myBidCount, error: countError } = await supabase
      .from(historyTable)
      .select('id', { count: 'exact', head: true })
      .eq('item_id', itemId)
      .eq('bidder_discord_id', user.id);

    if (countError) throw countError;
    if ((myBidCount || 0) >= 3) {
      return NextResponse.json({ error: '이 아이템에 대한 입찰 횟수 제한(3회)을 초과했습니다.' }, { status: 409 });
    }

    const { error: insertError } = await supabase.from(historyTable).insert({
      item_id: itemId,
      bid_amount: bidAmount,
      bid_quantity: bidQuantity,
      bidder_nickname: bidderName,
      bidder_discord_id: user.id,
      bidder_discord_name: user.name || null,
    });

    if (insertError?.code === 'P0001') return NextResponse.json({ error: insertError.message }, { status: 409 });
    if (insertError) throw insertError;
    return NextResponse.json({ success: true }, { status: 201 });
  } catch (error) {
    console.error('Bid POST error:', error);
    return NextResponse.json({ error: '입찰을 저장하지 못했습니다.' }, { status: 500 });
  }
}
