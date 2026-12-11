-- 길드 소속을 사이트 가입 승인 → 디스코드 서버 역할로 전환
--
-- 사이트(서버 코드)가 디스코드 역할(세계수 / 크랙)로 입찰 가능 여부를 확인하므로,
-- DB 입찰 검사 트리거에서 "승인된 길드 회원(auction_memberships)만 입찰" 조건을 뺍니다.
-- 나머지 검사(입찰 일시정지, 마감, 금액 단위, 수량, 닉네임, 아이템당 1인 3회)는 그대로 유지하고
-- 3회 제한은 세계수·크랙 모두에 적용합니다.
--
-- 기존 회원·가입 신청 데이터(auction_memberships, guild_membership_requests 등)는 지우지 않고 보관합니다.
-- 여러 번 실행해도 안전합니다.

begin;

create or replace function public.auction_membership_guard_bid()
returns trigger language plpgsql security invoker set search_path = public, pg_temp as $$
declare
  v_guild text := case when tg_table_name = 'bid_history' then 'guild1' else 'guild2' end;
  v_settings public.auction_membership_settings%rowtype;
  v_price numeric; v_quantity integer; v_end timestamptz; v_count integer;
begin
  if tg_op = 'UPDATE' and (new.bidder_discord_id is distinct from old.bidder_discord_id or new.item_id <> old.item_id) then
    raise exception '입찰의 소유자나 경매 품목은 변경할 수 없습니다.' using errcode = 'P0001';
  end if;
  -- 같은 사람의 동시 입찰을 한 줄로 세워 3회 제한이 정확히 지켜지게 함
  perform public.auction_membership_lock(coalesce(new.bidder_discord_id, 'legacy'));
  select * into strict v_settings from public.auction_membership_settings where id = true;
  if tg_op = 'INSERT' and v_settings.bidding_paused then
    raise exception '신규 입찰이 일시 중지되었습니다.' using errcode = 'P0001';
  end if;

  if v_guild = 'guild1' then
    select price, coalesce(quantity, 1), end_time into v_price, v_quantity, v_end from public.items where id = new.item_id for share;
  else
    select price, coalesce(quantity, 1), end_time into v_price, v_quantity, v_end from public.items_guild2 where id = new.item_id for share;
  end if;
  if not found then raise exception '경매 품목을 찾을 수 없습니다.' using errcode = 'P0001'; end if;
  if tg_op = 'INSERT' and v_end <= clock_timestamp() then
    raise exception '경매가 이미 마감되었습니다.' using errcode = 'P0001';
  end if;
  if new.bid_amount < v_price or new.bid_amount <= 0 or new.bid_amount > 2000000000 or new.bid_amount % 10000 <> 0 then
    raise exception '입찰 금액은 시작가 이상의 10,000bit 단위여야 합니다.' using errcode = 'P0001';
  end if;
  if coalesce(new.bid_quantity, 1) < 1 or coalesce(new.bid_quantity, 1) > v_quantity or length(btrim(new.bidder_nickname)) not between 1 and 100 then
    raise exception '입찰 수량과 닉네임을 확인해주세요.' using errcode = 'P0001';
  end if;

  -- 아이템당 1인 최대 3회 (세계수·크랙 공통)
  if tg_op = 'INSERT' then
    if v_guild = 'guild1' then
      select count(*) into v_count from public.bid_history where item_id = new.item_id and bidder_discord_id = new.bidder_discord_id;
    else
      select count(*) into v_count from public.bid_history_guild2 where item_id = new.item_id and bidder_discord_id = new.bidder_discord_id;
    end if;
    if v_count >= 3 then
      raise exception '이 아이템에 대한 입찰 횟수 제한(3회)을 초과했습니다.' using errcode = 'P0001';
    end if;
  end if;
  return new;
end;
$$;

revoke all on function public.auction_membership_guard_bid() from public, anon, authenticated;
grant execute on function public.auction_membership_guard_bid() to service_role;

-- 설명 갱신 (한글 설명 SQL을 실행한 경우에 덮어씀)
comment on table public.auction_memberships is '[회원·보관용] 예전 사이트 가입 승인 회원 (지금은 디스코드 역할로 길드를 정해서 사용하지 않음)';
comment on table public.guild_membership_requests is '[회원·보관용] 예전 길드 가입 신청 (지금은 사용하지 않음)';
comment on table public.guild_membership_events is '[회원] 관리 기록 (입찰 일시정지·재개 기록 등)';
comment on table public.auction_membership_settings is '[경매 설정] 1행만 존재: bidding_paused = 신규 입찰 일시정지';

commit;
