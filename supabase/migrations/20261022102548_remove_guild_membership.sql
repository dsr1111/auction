-- Apply after the membership approval and immediate-enforcement migrations.
-- Adds a capability only. Applying this file does not delete any member.
begin;

-- Keep versions increasing after delete/re-register (prevents stale admin actions).
create function public.auction_membership_restore_version()
returns trigger language plpgsql security invoker set search_path = public, pg_temp as $$
declare v_previous integer;
begin
  perform public.auction_membership_lock(new.user_id);
  if not exists(select 1 from public.auction_memberships where user_id = new.user_id) then
    select max(greatest((before_state->>'version')::integer, (after_state->>'version')::integer))
      into v_previous from public.guild_membership_events
      where user_id = new.user_id and action in ('assign','approve','suspend','resume','remove');
    new.version := greatest(new.version, coalesce(v_previous,0) + 1);
  end if;
  return new;
end;
$$;
create trigger membership_restore_version before insert on public.auction_memberships
for each row execute function public.auction_membership_restore_version();

create function public.auction_membership_remove(p_actor text, p_user_id text, p_version integer, p_reason text)
returns jsonb language plpgsql security invoker set search_path = public, pg_temp as $$
declare
  v_member public.auction_memberships%rowtype;
  v_request public.guild_membership_requests%rowtype;
  v_reason text := btrim(coalesce(p_reason,''));
  v_cancelled jsonb;
begin
  if p_actor is null or p_actor !~ '^[0-9]{17,20}$' or p_user_id is null or p_user_id !~ '^[0-9]{17,20}$' then
    raise exception 'Discord 계정을 확인해주세요.' using errcode = 'P0001';
  end if;
  if length(v_reason) not between 1 and 1000 then
    raise exception '소속 삭제 사유를 1~1,000자로 입력해주세요.' using errcode = 'P0001';
  end if;
  perform public.auction_membership_lock(p_user_id);
  select * into v_member from public.auction_memberships where user_id = p_user_id for update;
  if not found then raise exception '이미 소속이 삭제되었거나 등록되지 않은 회원입니다.' using errcode = 'P0001'; end if;
  if p_version is null or p_version <> v_member.version then
    raise exception '소속 정보가 변경되었습니다. 다시 조회한 후 삭제해주세요.' using errcode = 'P0001';
  end if;

  -- Pending transfers must not resurrect the removed affiliation.
  for v_request in select * from public.guild_membership_requests where user_id = p_user_id and status = 'pending' for update loop
    update public.guild_membership_requests set status = 'cancelled', reviewed_by = p_actor,
      reviewed_at = now(), review_reason = '소속 삭제로 신청 취소: ' || v_reason
      where id = v_request.id returning to_jsonb(guild_membership_requests.*) into v_cancelled;
    insert into public.guild_membership_events(user_id,actor_id,action,reason,before_state,after_state)
      values(p_user_id,p_actor,'cancel','소속 삭제로 대기 신청 취소',to_jsonb(v_request),v_cancelled);
  end loop;
  delete from public.auction_memberships where user_id = p_user_id;
  insert into public.guild_membership_events(user_id,actor_id,action,reason,before_state,after_state)
    values(p_user_id,p_actor,'remove',v_reason,to_jsonb(v_member),null);
  -- No bid/item/account rows are changed. Audit failure rolls back the whole call.
  return jsonb_build_object('removed',true,'userId',p_user_id);
end;
$$;
grant delete on public.auction_memberships to service_role;
revoke all on function public.auction_membership_restore_version(), public.auction_membership_remove(text,text,integer,text) from public, anon, authenticated;
grant execute on function public.auction_membership_restore_version(), public.auction_membership_remove(text,text,integer,text) to service_role;
commit;
