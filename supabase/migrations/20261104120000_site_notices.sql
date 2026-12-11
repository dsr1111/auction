-- 경매 페이지 안내 문구를 관리자가 페이지에서 직접 수정할 수 있도록 저장하는 테이블.
-- 읽기/쓰기는 서버 API(service role)만 수행하므로 RLS를 켜고 정책은 두지 않습니다.
begin;

create table if not exists public.site_notices (
  key text primary key check (key ~ '^[a-z0-9_]{1,64}$'),
  content text not null check (char_length(content) <= 5000),
  version integer not null default 1 check (version >= 1),
  updated_at timestamptz not null default now(),
  updated_by text,
  updated_by_name text
);

alter table public.site_notices enable row level security;

insert into public.site_notices (key, content) values
  ('auction_guild1', E'**[필독]** 경매 마감 직후 정산 및 아이템 수령을 위해 30분 이내로 접속해 주세요. **미접속으로 인해 아이템 수령을 못할 시 본인 책임입니다.**\n\n**@ 반드시 인게임 닉네임으로 입찰해 주세요. 장난칠 시 입찰 삭제합니다.**\n\n**@ 잘못 입찰한 경우 상단 정정 신청 부탁드립니다.**\n\n**@ 가격이 블라인드된 경매입니다. 마감 직전에 입찰할 필요 없이 여유 있게 입찰해 주세요.**'),
  ('auction_guild2', E'**[필독]** 경매 마감 직후 정산 및 아이템 수령을 위해 30분 이내로 접속해 주세요. **미접속으로 인해 아이템 수령을 못할 시 본인 책임입니다.**\n\n**@ 반드시 인게임 닉네임으로 입찰해 주세요. 장난칠 시 입찰 삭제합니다.**\n\n**@ 잘못 입찰한 경우 상단 정정 신청 부탁드립니다.**\n\n**@ 가격이 블라인드된 경매입니다. 마감 직전에 입찰할 필요 없이 여유 있게 입찰해 주세요.**')
on conflict (key) do nothing;

commit;
