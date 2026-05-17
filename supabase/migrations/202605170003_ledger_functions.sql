create or replace function public.next_transfer_number()
returns text
language sql
set search_path = public
as $$
  select 'TRF-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 10))
$$;

revoke all on function public.next_transfer_number() from public, anon, authenticated;
grant execute on function public.next_transfer_number() to service_role;

create or replace function public.write_audit_log(
  p_action text,
  p_category text,
  p_actor_id uuid,
  p_resource_type text,
  p_resource_id uuid,
  p_severity public.audit_severity,
  p_before jsonb,
  p_after jsonb,
  p_metadata jsonb,
  p_correlation_id text
) returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_id uuid;
  v_actor public.profiles%rowtype;
begin
  select * into v_actor from public.profiles where id = p_actor_id;

  insert into public.audit_logs (
    action, category, actor_id, actor_email, actor_role,
    resource_type, resource_id, severity, before_data, after_data,
    metadata, correlation_id
  )
  values (
    p_action, p_category, p_actor_id, v_actor.email, v_actor.role,
    p_resource_type, p_resource_id, p_severity, p_before, p_after,
    coalesce(p_metadata, '{}'::jsonb), p_correlation_id
  )
  returning id into v_id;

  return v_id;
end;
$$;

revoke all on function public.write_audit_log(text, text, uuid, text, uuid, public.audit_severity, jsonb, jsonb, jsonb, text) from public, anon, authenticated;
grant execute on function public.write_audit_log(text, text, uuid, text, uuid, public.audit_severity, jsonb, jsonb, jsonb, text) to service_role;

create or replace function public.apply_completed_transfer(p_transfer_id uuid, p_actor_id uuid, p_correlation_id text)
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
  v_transfer public.transfers%rowtype;
begin
  select * into v_transfer
  from public.transfers
  where id = p_transfer_id
  for update;

  if not found then
    raise exception 'TRANSFER_NOT_FOUND';
  end if;

  if v_transfer.status = 'completed' then
    return;
  end if;

  if v_transfer.status not in ('pending_admin', 'pending_merchant', 'requested') then
    raise exception 'INVALID_TRANSFER_STATUS';
  end if;

  if v_transfer.fee_minor < 0
    or v_transfer.fee_bps < 0
    or v_transfer.net_amount_minor < 0
    or v_transfer.fee_minor > v_transfer.amount_minor
    or v_transfer.net_amount_minor <> v_transfer.amount_minor - v_transfer.fee_minor then
    raise exception 'INVALID_TRANSFER_AMOUNTS';
  end if;

  update public.merchant_balances
  set available_minor = available_minor - v_transfer.amount_minor,
      updated_at = now()
  where merchant_id = v_transfer.from_merchant_id
    and currency = v_transfer.currency
    and available_minor >= v_transfer.amount_minor;

  if not found then
    raise exception 'INSUFFICIENT_BALANCE';
  end if;

  insert into public.merchant_balances (merchant_id, currency, available_minor)
  values (v_transfer.to_merchant_id, v_transfer.currency, v_transfer.net_amount_minor)
  on conflict (merchant_id, currency)
  do update set
    available_minor = public.merchant_balances.available_minor + excluded.available_minor,
    updated_at = now();

  update public.transfers
  set status = 'completed',
      completed_at = now(),
      updated_at = now()
  where id = p_transfer_id;

  insert into public.transfer_events (transfer_id, event_type, actor_id, payload)
  values (p_transfer_id, 'completed', p_actor_id, jsonb_build_object('correlationId', p_correlation_id));

  perform public.write_audit_log(
    'transfer_completed',
    'payment',
    p_actor_id,
    'transfer',
    p_transfer_id,
    'info',
    to_jsonb(v_transfer),
    (select to_jsonb(t) from public.transfers t where t.id = p_transfer_id),
    jsonb_build_object('correlationId', p_correlation_id),
    p_correlation_id
  );
end;
$$;

revoke all on function public.apply_completed_transfer(uuid, uuid, text) from public, anon, authenticated;
grant execute on function public.apply_completed_transfer(uuid, uuid, text) to service_role;
