-- 안내 문구에 글씨 색/크기/굵기 서식을 저장하면서 데이터가 길어지므로 길이 제한을 늘립니다.
begin;
alter table public.site_notices drop constraint if exists site_notices_content_check;
alter table public.site_notices add constraint site_notices_content_check check (char_length(content) <= 50000);
commit;
