-- Supabase 테이블/컬럼에 한글 설명(COMMENT)을 붙입니다.
-- 데이터·구조·코드는 바꾸지 않고 설명만 추가하므로 언제 실행해도 안전합니다. 여러 번 실행해도 됩니다.
-- 없는 테이블/컬럼은 자동으로 건너뜁니다.
--
-- 길드 구분: guild1 = 세계수, guild2 = 크랙
--   - 테이블 이름에 _guild2 가 붙으면 크랙, 안 붙으면 세계수
--   - guild_type 컬럼 값 'guild1' = 세계수, 'guild2' = 크랙

do $$
declare
  r record;
begin
  ------------------------------------------------------------------
  -- 1) 테이블 설명
  ------------------------------------------------------------------
  for r in
    select * from (values
      -- 경매
      ('items',                         '[세계수 경매] 경매 아이템 (지금 올라가 있는 아이템, 마감 포함)'),
      ('items_guild2',                  '[크랙 경매] 경매 아이템 (지금 올라가 있는 아이템, 마감 포함)'),
      ('bid_history',                   '[세계수 경매] 입찰 내역 (입찰 1건 = 1행)'),
      ('bid_history_guild2',            '[크랙 경매] 입찰 내역 (입찰 1건 = 1행)'),
      ('auction_default_items',         '[세계수 경매] 기본 아이템 목록 (새 경매를 열 때 한꺼번에 등록할 아이템)'),
      ('auction_default_items_guild2',  '[크랙 경매] 기본 아이템 목록 (새 경매를 열 때 한꺼번에 등록할 아이템)'),
      ('auction_results_archive',       '[세계수 경매] 지난 경매 낙찰 결과 보관 (마감 아이템 정리 시 옮겨짐)'),
      ('auction_results_archive_guild2','[크랙 경매] 지난 경매 낙찰 결과 보관 (마감 아이템 정리 시 옮겨짐)'),
      ('auction_templates',             '[경매 공통] 경매 아이템 템플릿 (관리자가 저장해 둔 아이템 묶음)'),
      ('correction_requests',           '[경매 공통] 정정 신청 (잘못 입찰·가격 오류 등 사용자 신고)'),
      ('site_notices',                  '[사이트] 공지 문구 (관리자가 페이지에서 직접 수정)'),
      -- 회원
      ('auction_memberships',           '[회원] 길드 가입이 승인된 회원 (디스코드 ID별 길드·게임 닉네임)'),
      ('guild_membership_requests',     '[회원] 길드 가입 신청 (대기/승인/거절/취소)'),
      ('guild_membership_events',       '[회원] 회원 변경 기록 (승인·정지·삭제 등 관리자 작업 로그)'),
      ('auction_membership_settings',   '[회원] 가입 제도 설정 (1행만 존재: 가입 필수 여부, 입찰 일시정지)'),
      ('user_contacts',                 '[사이트] 사용자 연락처 (카카오 오픈채팅 주소)'),
      -- 디지코어 거래
      ('trade_listings',                '[디지코어 거래] 거래글 (팝니다/삽니다)'),
      ('trade_favorites',               '[디지코어 거래] 즐겨찾기한 디지코어 (사용자별)'),
      -- 기타 거래 페이지
      ('timer_equipment_items',         '[장비 거래] 타이머 장비 판매글'),
      ('timer_equipment_options',       '[장비 거래] 타이머 장비 판매글의 옵션'),
      ('timer_equipment_buy_items',     '[장비 거래] 타이머 장비 구매글'),
      ('timer_equipment_buy_options',   '[장비 거래] 타이머 장비 구매글의 옵션'),
      ('ultimate_potential_items',      '[궁극 잠재 거래] 판매글'),
      ('ultimate_potential_buy_items',  '[궁극 잠재 거래] 구매글'),
      -- 집계 뷰
      ('auction_bid_totals',            '[경매 집계] 길드별 현재 총 입찰 금액 (자동 계산, 사이트 사용자는 조회 불가)'),
      ('auction_bid_totals_by_item',    '[경매 집계] 아이템별 현재 입찰 현황·낙찰 예정 금액 (자동 계산, 사이트 사용자는 조회 불가)')
    ) as t(tbl, txt)
  loop
    if exists (select 1 from pg_class c join pg_namespace n on n.oid = c.relnamespace
               where n.nspname = 'public' and c.relname = r.tbl and c.relkind in ('r', 'p')) then
      execute format('comment on table public.%I is %L', r.tbl, r.txt);
    elsif exists (select 1 from pg_class c join pg_namespace n on n.oid = c.relnamespace
                  where n.nspname = 'public' and c.relname = r.tbl and c.relkind in ('v', 'm')) then
      execute format('comment on view public.%I is %L', r.tbl, r.txt);
    end if;
  end loop;

  ------------------------------------------------------------------
  -- 2) 여러 테이블에 공통으로 있는 컬럼 (먼저 적용, 아래 개별 설명이 덮어씀)
  ------------------------------------------------------------------
  for r in
    select c.table_name as tbl, c.column_name as col, m.txt
    from information_schema.columns c
    join pg_class pc on pc.relname = c.table_name
    join pg_namespace pn on pn.oid = pc.relnamespace and pn.nspname = 'public'
    join (values
      ('id',            '고유 번호'),
      ('guild_type',    '길드 (guild1 = 세계수, guild2 = 크랙)'),
      ('user_id',       '디스코드 사용자 ID'),
      ('created_at',    '만든 시각'),
      ('updated_at',    '마지막 수정 시각'),
      ('updated_by',    '마지막으로 수정한 사람 (디스코드 ID)'),
      ('name',          '이름'),
      ('price',         '가격'),
      ('quantity',      '수량'),
      ('end_time',      '마감 시각'),
      ('is_active',     '사용 여부 (true = 사용)'),
      ('sort_order',    '표시 순서 (작을수록 위)'),
      ('item_id',       '아이템 번호'),
      ('item_name',     '아이템 이름'),
      ('bid_amount',    '입찰 금액 (개당)'),
      ('bid_quantity',  '입찰 수량'),
      ('bidder_nickname',     '입찰자 게임 닉네임'),
      ('bidder_discord_id',   '입찰자 디스코드 ID'),
      ('bidder_discord_name', '입찰자 디스코드 이름'),
      ('created_by',    '만든 사람 (디스코드 ID)'),
      ('status',        '상태'),
      ('game_nickname', '게임 닉네임'),
      ('requester_name','신청자 디스코드 이름')
    ) as m(col, txt) on m.col = c.column_name
    where c.table_schema = 'public' and pc.relkind in ('r', 'p')
  loop
    execute format('comment on column public.%I.%I is %L', r.tbl, r.col, r.txt);
  end loop;

  ------------------------------------------------------------------
  -- 3) 테이블별 개별 컬럼 설명
  ------------------------------------------------------------------
  for r in
    select * from (values
      -- 경매 아이템 (세계수 items / 크랙 items_guild2 동일 구조)
      ('items', 'name', '아이템 이름'),
      ('items', 'price', '시작가 (개당)'),
      ('items', 'current_bid', '(사용 안 함) 블라인드 경매라 시작가로 고정. 실제 입찰가는 bid_history 참고'),
      ('items', 'last_bidder_nickname', '(사용 안 함) 블라인드 경매라 비워둠. 실제 입찰자는 bid_history 참고'),
      ('items', 'quantity', '경매 수량 (상위 입찰자 순으로 이 개수만큼 낙찰)'),
      ('items', 'remaining_quantity', '남은 수량'),
      ('items', 'end_time', '경매 마감 시각'),
      ('items_guild2', 'name', '아이템 이름'),
      ('items_guild2', 'price', '시작가 (개당)'),
      ('items_guild2', 'current_bid', '(사용 안 함) 블라인드 경매라 시작가로 고정. 실제 입찰가는 bid_history_guild2 참고'),
      ('items_guild2', 'last_bidder_nickname', '(사용 안 함) 블라인드 경매라 비워둠. 실제 입찰자는 bid_history_guild2 참고'),
      ('items_guild2', 'quantity', '경매 수량 (상위 입찰자 순으로 이 개수만큼 낙찰)'),
      ('items_guild2', 'remaining_quantity', '남은 수량'),
      ('items_guild2', 'end_time', '경매 마감 시각'),
      -- 입찰 내역
      ('bid_history', 'item_id', '세계수 경매 아이템 번호 (items.id)'),
      ('bid_history_guild2', 'item_id', '크랙 경매 아이템 번호 (items_guild2.id)'),
      ('bid_history', 'created_at', '입찰 시각 (같은 금액이면 먼저 입찰한 사람이 우선)'),
      ('bid_history_guild2', 'created_at', '입찰 시각 (같은 금액이면 먼저 입찰한 사람이 우선)'),
      -- 기본 아이템 목록
      ('auction_default_items', 'price', '시작가 (개당)'),
      ('auction_default_items_guild2', 'price', '시작가 (개당)'),
      -- 정정 신청
      ('correction_requests', 'requester_name', '신청자 디스코드 이름'),
      ('correction_requests', 'category', '종류 (bid_error = 입찰 오류, item_price_error = 아이템 가격 오류, other = 기타)'),
      ('correction_requests', 'bid_id', '정정 대상 입찰 번호 (bid_history / bid_history_guild2 의 id)'),
      ('correction_requests', 'item_id', '정정 대상 아이템 번호'),
      ('correction_requests', 'bid_amount', '신청 당시 입찰 금액'),
      ('correction_requests', 'bid_quantity', '신청 당시 입찰 수량'),
      ('correction_requests', 'details', '신청 내용'),
      ('correction_requests', 'status', '상태 (open = 처리 대기, resolved = 처리 완료)'),
      ('correction_requests', 'resolution_action', '처리 방법 (update = 금액 수정, delete = 입찰 삭제)'),
      ('correction_requests', 'resolved_bid_amount', '수정된 입찰 금액'),
      ('correction_requests', 'resolved_by', '처리한 관리자 (디스코드 ID)'),
      ('correction_requests', 'resolved_at', '처리 시각'),
      -- 공지
      ('site_notices', 'key', '공지 구분 키 (어느 위치의 공지인지)'),
      ('site_notices', 'content', '공지 내용 (서식 포함 HTML)'),
      ('site_notices', 'version', '수정 횟수 (동시 수정 충돌 방지용)'),
      ('site_notices', 'updated_by', '마지막으로 수정한 관리자 (디스코드 ID)'),
      ('site_notices', 'updated_by_name', '마지막으로 수정한 관리자 (게임 닉네임)'),
      -- 회원
      ('auction_memberships', 'user_id', '디스코드 사용자 ID'),
      ('auction_memberships', 'guild_type', '소속 길드 (guild1 = 세계수, guild2 = 크랙)'),
      ('auction_memberships', 'game_nickname', '게임 닉네임 (입찰·거래 시 이 이름으로 표시)'),
      ('auction_memberships', 'status', '상태 (active = 정상, suspended = 정지)'),
      ('auction_memberships', 'version', '변경 횟수 (동시 수정 충돌 방지용)'),
      ('auction_memberships', 'updated_by', '마지막으로 변경한 관리자 (디스코드 ID)'),
      ('guild_membership_requests', 'guild_type', '신청한 길드 (guild1 = 세계수, guild2 = 크랙)'),
      ('guild_membership_requests', 'note', '신청 메모'),
      ('guild_membership_requests', 'membership_version', '신청 당시 회원 정보 버전 (내부용)'),
      ('guild_membership_requests', 'status', '상태 (pending = 대기, approved = 승인, rejected = 거절, cancelled = 취소)'),
      ('guild_membership_requests', 'review_reason', '거절/처리 사유'),
      ('guild_membership_requests', 'reviewed_by', '처리한 관리자 (디스코드 ID)'),
      ('guild_membership_requests', 'reviewed_at', '처리 시각'),
      ('guild_membership_events', 'user_id', '대상 회원 디스코드 ID'),
      ('guild_membership_events', 'actor_id', '작업한 사람 디스코드 ID'),
      ('guild_membership_events', 'action', '작업 종류 (assign, approve, suspend, resume, remove 등)'),
      ('guild_membership_events', 'reason', '사유'),
      ('guild_membership_events', 'before_state', '변경 전 회원 정보'),
      ('guild_membership_events', 'after_state', '변경 후 회원 정보'),
      ('auction_membership_settings', 'enforcement_enabled', '가입 승인된 회원만 입찰 가능 여부'),
      ('auction_membership_settings', 'bidding_paused', '입찰 일시정지 여부'),
      -- 연락처
      ('user_contacts', 'kakao_openchat_url', '카카오톡 오픈채팅 주소'),
      -- 디지코어 거래
      ('trade_listings', 'listing_type', '종류 (sell = 팝니다, buy = 삽니다)'),
      ('trade_listings', 'digicore', '디지코어 이름 (예: 부서진 듀크몬:크림슨모드 디지코어)'),
      ('trade_listings', 'price', '개당 가격 (bit)'),
      ('trade_listings', 'quantity', '수량 (거래중 글은 남은 수량)'),
      ('trade_listings', 'memo', '메모'),
      ('trade_listings', 'status', '상태 (active = 판매중/구매중, completed = 판매완료/구매완료)'),
      ('trade_listings', 'user_id', '글쓴이 디스코드 ID (DM 연결에 사용)'),
      ('trade_listings', 'user_nickname', '글쓴이 게임 닉네임'),
      ('trade_listings', 'user_discord_name', '글쓴이 디스코드 이름'),
      ('trade_listings', 'completed_at', '거래완료 처리 시각'),
      ('trade_favorites', 'digicore', '즐겨찾기한 디지코어 이름')
    ) as t(tbl, col, txt)
  loop
    if exists (select 1 from information_schema.columns
               where table_schema = 'public' and table_name = r.tbl and column_name = r.col) then
      execute format('comment on column public.%I.%I is %L', r.tbl, r.col, r.txt);
    end if;
  end loop;
end $$;
