-- Run after 20261021151116_guild_membership_approval.sql.
-- Immediate enforcement; existing memberships, requests and bids are preserved.
begin;
set local lock_timeout = '10s';

alter table public.auction_membership_settings
  alter column enforcement_enabled set default true;

with changed as (
  update public.auction_membership_settings
  set enforcement_enabled = true, updated_at = now(), updated_by = 'migration:immediate_guild_membership'
  where id = true and not enforcement_enabled
  returning id
)
insert into public.guild_membership_events(actor_id, action, reason, before_state, after_state)
select 'migration:immediate_guild_membership', 'enforce',
  '준비 단계 없이 승인된 소속 길드에서만 입찰하도록 전환',
  '{"enforcement_enabled":false}'::jsonb, '{"enforcement_enabled":true}'::jsonb
from changed;

-- Existing bid triggers already check this row under a lock. Prevent reverting
-- to permissive mode through an old deployment or accidental direct writes.
alter table public.auction_membership_settings
  add constraint auction_membership_always_enforced check (enforcement_enabled);
commit;
