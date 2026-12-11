-- 블라인드 경매 보안: 경매 아이템 테이블을 브라우저(공개 키: anon / authenticated)에서
-- 직접 읽거나 쓸 수 없도록 막습니다. 모든 읽기/쓰기는 서버 API(service_role)를 거칩니다.
--
-- ⚠ 이 SQL은 새 코드를 배포한 "직후"에 실행하세요.
--    (예전 코드는 브라우저에서 직접 아이템을 추가/수정/삭제하므로, 먼저 실행하면 그 기능이 실패합니다.)
begin;

-- 1) 기존의 "모든 사용자 허용" 정책을 모두 제거
do $$
declare p record;
begin
  for p in
    select schemaname, tablename, policyname from pg_policies
    where schemaname = 'public' and tablename in ('items', 'items_guild2')
  loop
    execute format('drop policy if exists %I on %I.%I', p.policyname, p.schemaname, p.tablename);
  end loop;
end $$;

-- 2) RLS를 켜고 공개 키 권한 회수 (정책이 없으므로 service_role 외에는 접근 불가)
alter table public.items enable row level security;
alter table public.items_guild2 enable row level security;

revoke all on table public.items from anon, authenticated;
revoke all on table public.items_guild2 from anon, authenticated;
grant select, insert, update, delete on table public.items to service_role;
grant select, insert, update, delete on table public.items_guild2 to service_role;

do $$
declare s text;
begin
  for s in
    select pg_get_serial_sequence(t, 'id') from unnest(array['public.items', 'public.items_guild2']) as t
  loop
    if s is not null then
      execute format('revoke all on sequence %s from anon, authenticated', s);
      execute format('grant usage, select on sequence %s to service_role', s);
    end if;
  end loop;
end $$;

-- 3) 진행 중인 경매에 이미 기록돼 있던 실제 최고가/입찰자 값을 시작가로 되돌림
--    (예전 정정 승인 처리에서 마감 전에도 기록되던 값. 마감 후 결과는 입찰 기록에서 계산되므로 영향 없음)
update public.items
  set current_bid = price, last_bidder_nickname = null
  where (end_time is null or end_time > now())
    and (current_bid is distinct from price or last_bidder_nickname is not null);

update public.items_guild2
  set current_bid = price, last_bidder_nickname = null
  where (end_time is null or end_time > now())
    and (current_bid is distinct from price or last_bidder_nickname is not null);

commit;
