-- 현재 총 입찰 금액을 Supabase 대시보드에서 볼 수 있는 뷰
-- (테이블이 아니라 뷰라서 열어볼 때마다 bid_history에서 바로 계산 → 항상 최신)
--
-- 계산 방식은 사이트의 /api/auction/summary 와 동일:
--   아이템별로 입찰을 [금액 높은 순 → 같은 금액이면 먼저 입찰한 순]으로 정렬하고
--   아이템 수량만큼만 (입찰 금액 × 입찰 수량)을 합산합니다.
--
-- 블라인드 경매이므로 사이트 사용자(anon / authenticated)는 조회할 수 없고
-- Supabase 대시보드(SQL Editor, Table Editor)와 서버(service_role)에서만 볼 수 있습니다.

-- 1) 아이템별
create or replace view public.auction_bid_totals_by_item
with (security_invoker = true)
as
with items_all as (
  select 'guild1'::text as guild, '세계수'::text as guild_name, i.id, i.name,
         coalesce(nullif(i.quantity, 0), 1) as quantity, i.price, i.end_time
  from public.items i
  union all
  select 'guild2', '크랙', i.id, i.name,
         coalesce(nullif(i.quantity, 0), 1), i.price, i.end_time
  from public.items_guild2 i
),
bids_all as (
  select 'guild1'::text as guild, b.id, b.item_id, b.bid_amount::bigint as amount,
         greatest(1, coalesce(b.bid_quantity, 1))::bigint as qty, b.created_at
  from public.bid_history b
  union all
  select 'guild2', b.id, b.item_id, b.bid_amount::bigint,
         greatest(1, coalesce(b.bid_quantity, 1))::bigint, b.created_at
  from public.bid_history_guild2 b
),
ranked as (
  select b.*,
         coalesce(sum(b.qty) over (
           partition by b.guild, b.item_id
           order by b.amount desc, b.created_at asc, b.id asc
           rows between unbounded preceding and 1 preceding
         ), 0) as qty_before
  from bids_all b
),
per_item as (
  select r.guild, r.item_id,
         count(*) as bid_count,
         max(r.amount) as top_bid,
         sum(r.amount * greatest(0, least(r.qty, i.quantity - r.qty_before))) as winning_total
  from ranked r
  join items_all i on i.guild = r.guild and i.id = r.item_id
  group by r.guild, r.item_id
)
select
  i.guild,
  i.guild_name                                   as "길드",
  i.id                                           as item_id,
  i.name                                         as "아이템",
  i.quantity                                     as "수량",
  i.price                                        as "시작가",
  i.end_time                                     as "종료시간",
  case when i.end_time is not null and i.end_time <= now() then '종료' else '진행중' end as "상태",
  coalesce(p.bid_count, 0)                       as "입찰건수",
  p.top_bid                                      as "최고입찰가",
  coalesce(p.winning_total, 0)                   as "낙찰예정합계"
from items_all i
left join per_item p on p.guild = i.guild and p.item_id = i.id;

-- 2) 길드별 합계
create or replace view public.auction_bid_totals
with (security_invoker = true)
as
select
  guild,
  "길드",
  count(*)                                                        as "아이템수",
  count(*) filter (where "상태" = '종료')                          as "종료아이템수",
  sum("입찰건수")                                                  as "입찰건수",
  sum("낙찰예정합계")                                              as "총입찰금액",
  coalesce(sum("낙찰예정합계") filter (where "상태" = '종료'), 0)   as "종료아이템합계",
  coalesce(sum("낙찰예정합계") filter (where "상태" = '진행중'), 0) as "진행중아이템합계"
from public.auction_bid_totals_by_item
group by guild, "길드";

-- 사이트 사용자는 조회 불가 (블라인드 경매 보호)
revoke all on public.auction_bid_totals_by_item from public, anon, authenticated;
revoke all on public.auction_bid_totals          from public, anon, authenticated;
grant select on public.auction_bid_totals_by_item to service_role;
grant select on public.auction_bid_totals          to service_role;
