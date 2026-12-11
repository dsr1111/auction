-- 부디코(부서진 디지코어) 거래 게시판: 판매/구매 글과 즐겨찾기.
-- 브라우저(공개 키)에서는 접근할 수 없고, 서버 API(service_role)만 읽고 씁니다.
begin;

create table if not exists public.trade_listings (
  id bigserial primary key,
  listing_type text not null check (listing_type in ('sell', 'buy')),
  digicore text not null check (char_length(digicore) between 1 and 100),
  price bigint not null check (price between 1 and 2000000000),
  quantity integer not null default 1 check (quantity between 1 and 999),
  memo text not null default '' check (char_length(memo) <= 200),
  status text not null default 'active' check (status in ('active', 'completed')),
  user_id text not null check (user_id ~ '^[0-9]{17,20}$'),
  user_nickname text not null check (char_length(user_nickname) between 1 and 100),
  user_discord_name text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  completed_at timestamptz
);

create index if not exists trade_listings_status_created_idx on public.trade_listings (status, created_at desc);
create index if not exists trade_listings_digicore_idx on public.trade_listings (digicore, status);
create index if not exists trade_listings_user_idx on public.trade_listings (user_id, status);

create table if not exists public.trade_favorites (
  user_id text not null check (user_id ~ '^[0-9]{17,20}$'),
  digicore text not null check (char_length(digicore) between 1 and 100),
  created_at timestamptz not null default now(),
  primary key (user_id, digicore)
);

alter table public.trade_listings enable row level security;
alter table public.trade_favorites enable row level security;

revoke all on table public.trade_listings from anon, authenticated;
revoke all on table public.trade_favorites from anon, authenticated;
revoke all on sequence public.trade_listings_id_seq from anon, authenticated;
grant select, insert, update, delete on table public.trade_listings to service_role;
grant select, insert, delete on table public.trade_favorites to service_role;
grant usage, select on sequence public.trade_listings_id_seq to service_role;

commit;
