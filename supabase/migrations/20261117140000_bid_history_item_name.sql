-- 입찰 내역(bid_history / bid_history_guild2)에 아이템 이름 컬럼(item_name)을 추가합니다.
-- - 새 입찰이 들어오면 DB가 자동으로 아이템 이름을 채웁니다 (사이트 코드 변경 없음)
-- - 기존 입찰 내역도 한 번에 채웁니다
-- - 관리자가 아이템 이름을 고치면 입찰 내역의 이름도 같이 바뀝니다
-- 여러 번 실행해도 안전합니다.

begin;

alter table public.bid_history        add column if not exists item_name text;
alter table public.bid_history_guild2 add column if not exists item_name text;

-- 기존 입찰 검사 트리거(membership_guard_bid)는 모든 UPDATE에 동작해서,
-- 이름만 채우는 작업도 (정지 회원·예전 입찰 등) 막힐 수 있습니다.
-- 기존 컬럼이 바뀔 때만 동작하도록 범위를 지정합니다. (입찰·정정 처리 동작은 그대로)
drop trigger if exists membership_guard_bid on public.bid_history;
create trigger membership_guard_bid
  before insert or update of item_id, bid_amount, bid_quantity, bidder_nickname, bidder_discord_id, bidder_discord_name, created_at
  on public.bid_history
  for each row execute function public.auction_membership_guard_bid();

drop trigger if exists membership_guard_bid on public.bid_history_guild2;
create trigger membership_guard_bid
  before insert or update of item_id, bid_amount, bid_quantity, bidder_nickname, bidder_discord_id, bidder_discord_name, created_at
  on public.bid_history_guild2
  for each row execute function public.auction_membership_guard_bid();

-- 입찰 저장 시 아이템 이름 자동 입력
create or replace function public.bid_history_fill_item_name()
returns trigger
language plpgsql
security invoker
set search_path = public, pg_temp
as $$
begin
  if tg_table_name = 'bid_history_guild2' then
    select i.name into new.item_name from public.items_guild2 i where i.id = new.item_id;
  else
    select i.name into new.item_name from public.items i where i.id = new.item_id;
  end if;
  return new;
end;
$$;

drop trigger if exists bid_history_fill_item_name on public.bid_history;
create trigger bid_history_fill_item_name
  before insert or update of item_id on public.bid_history
  for each row execute function public.bid_history_fill_item_name();

drop trigger if exists bid_history_fill_item_name on public.bid_history_guild2;
create trigger bid_history_fill_item_name
  before insert or update of item_id on public.bid_history_guild2
  for each row execute function public.bid_history_fill_item_name();

-- 아이템 이름을 수정하면 입찰 내역 이름도 맞춤
create or replace function public.items_sync_bid_item_name()
returns trigger
language plpgsql
security invoker
set search_path = public, pg_temp
as $$
begin
  if new.name is distinct from old.name then
    if tg_table_name = 'items_guild2' then
      update public.bid_history_guild2 set item_name = new.name where item_id = new.id;
    else
      update public.bid_history set item_name = new.name where item_id = new.id;
    end if;
  end if;
  return null;
end;
$$;

drop trigger if exists items_sync_bid_item_name on public.items;
create trigger items_sync_bid_item_name
  after update of name on public.items
  for each row execute function public.items_sync_bid_item_name();

drop trigger if exists items_sync_bid_item_name on public.items_guild2;
create trigger items_sync_bid_item_name
  after update of name on public.items_guild2
  for each row execute function public.items_sync_bid_item_name();

-- 기존 입찰 내역 채우기
update public.bid_history b set item_name = i.name
  from public.items i where i.id = b.item_id and b.item_name is distinct from i.name;
update public.bid_history_guild2 b set item_name = i.name
  from public.items_guild2 i where i.id = b.item_id and b.item_name is distinct from i.name;

comment on column public.bid_history.item_name        is '아이템 이름 (입찰 시 items에서 자동 입력)';
comment on column public.bid_history_guild2.item_name is '아이템 이름 (입찰 시 items_guild2에서 자동 입력)';

-- 트리거 함수는 사이트 사용자가 직접 호출할 수 없게
revoke all on function public.bid_history_fill_item_name() from public, anon, authenticated;
revoke all on function public.items_sync_bid_item_name()   from public, anon, authenticated;

commit;
