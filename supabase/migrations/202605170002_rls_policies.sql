create schema if not exists app_private;

revoke all on schema app_private from public, anon, authenticated;

alter table public.profiles enable row level security;
alter table public.merchants enable row level security;
alter table public.merchant_balances enable row level security;
alter table public.fee_rules enable row level security;
alter table public.exchange_rates enable row level security;
alter table public.transfers enable row level security;
alter table public.transfer_events enable row level security;
alter table public.payment_intents enable row level security;
alter table public.provider_events enable row level security;
alter table public.settlement_batches enable row level security;
alter table public.settlement_items enable row level security;
alter table public.audit_logs enable row level security;
alter table public.alerts enable row level security;
alter table public.idempotency_keys enable row level security;
alter table public.rate_limit_events enable row level security;

create or replace function app_private.current_app_role()
returns public.app_role
language sql
stable
security definer
set search_path = public
as $$
  select p.role
  from public.profiles p
  where p.id = (select auth.uid())
    and p.status = 'active'
$$;

create or replace function app_private.current_merchant_id()
returns uuid
language sql
stable
security definer
set search_path = public
as $$
  select p.merchant_id
  from public.profiles p
  where p.id = (select auth.uid())
    and p.status = 'active'
$$;

create or replace function app_private.is_admin_or_manager()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(app_private.current_app_role() in ('admin', 'manager'), false)
$$;

create or replace function app_private.profile_self_update_is_safe(
  p_id uuid,
  p_email text,
  p_role public.app_role,
  p_status public.account_status,
  p_merchant_id uuid,
  p_created_at timestamptz
) returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.profiles p
    where p.id = (select auth.uid())
      and p.id = p_id
      and p.email = p_email
      and p.role = p_role
      and p.status = p_status
      and p.merchant_id is not distinct from p_merchant_id
      and p.created_at = p_created_at
  )
$$;

revoke all on function app_private.current_app_role() from public, anon, authenticated;
revoke all on function app_private.current_merchant_id() from public, anon, authenticated;
revoke all on function app_private.is_admin_or_manager() from public, anon, authenticated;
revoke all on function app_private.profile_self_update_is_safe(uuid, text, public.app_role, public.account_status, uuid, timestamptz) from public, anon, authenticated;
grant usage on schema app_private to authenticated;
grant execute on function app_private.current_app_role() to authenticated;
grant execute on function app_private.current_merchant_id() to authenticated;
grant execute on function app_private.is_admin_or_manager() to authenticated;
grant execute on function app_private.profile_self_update_is_safe(uuid, text, public.app_role, public.account_status, uuid, timestamptz) to authenticated;

drop policy if exists "profiles_select_self_or_ops" on public.profiles;
create policy "profiles_select_self_or_ops"
on public.profiles for select
to authenticated
using (id = (select auth.uid()) or app_private.is_admin_or_manager());

drop policy if exists "profiles_update_self_names" on public.profiles;
create policy "profiles_update_self_names"
on public.profiles for update
to authenticated
using (id = (select auth.uid()))
with check (
  id = (select auth.uid())
  and app_private.profile_self_update_is_safe(id, email, role, status, merchant_id, created_at)
);

drop policy if exists "profiles_insert_self_merchant" on public.profiles;
create policy "profiles_insert_self_merchant"
on public.profiles for insert
to authenticated
with check (
  id = (select auth.uid())
  and email = (select auth.jwt() ->> 'email')
  and role = 'merchant'
  and status = 'active'
  and merchant_id is null
);

drop policy if exists "merchants_select_own_or_ops" on public.merchants;
create policy "merchants_select_own_or_ops"
on public.merchants for select
to authenticated
using (id = app_private.current_merchant_id() or app_private.is_admin_or_manager());

drop policy if exists "merchant_balances_select_own_or_ops" on public.merchant_balances;
create policy "merchant_balances_select_own_or_ops"
on public.merchant_balances for select
to authenticated
using (merchant_id = app_private.current_merchant_id() or app_private.is_admin_or_manager());

drop policy if exists "fee_rules_select_ops_or_own" on public.fee_rules;
create policy "fee_rules_select_ops_or_own"
on public.fee_rules for select
to authenticated
using (merchant_id is null or merchant_id = app_private.current_merchant_id() or app_private.is_admin_or_manager());

drop policy if exists "exchange_rates_select_all" on public.exchange_rates;
create policy "exchange_rates_select_all"
on public.exchange_rates for select
to anon, authenticated
using (true);

drop policy if exists "transfers_select_related_or_ops" on public.transfers;
create policy "transfers_select_related_or_ops"
on public.transfers for select
to authenticated
using (
  app_private.is_admin_or_manager()
  or from_merchant_id = app_private.current_merchant_id()
  or to_merchant_id = app_private.current_merchant_id()
);

drop policy if exists "transfer_events_select_related_or_ops" on public.transfer_events;
create policy "transfer_events_select_related_or_ops"
on public.transfer_events for select
to authenticated
using (
  app_private.is_admin_or_manager()
  or exists (
    select 1 from public.transfers t
    where t.id = transfer_events.transfer_id
      and (t.from_merchant_id = app_private.current_merchant_id() or t.to_merchant_id = app_private.current_merchant_id())
  )
);

drop policy if exists "settlement_batches_select_own_or_ops" on public.settlement_batches;
create policy "settlement_batches_select_own_or_ops"
on public.settlement_batches for select
to authenticated
using (merchant_id = app_private.current_merchant_id() or app_private.is_admin_or_manager());

drop policy if exists "settlement_items_select_own_or_ops" on public.settlement_items;
create policy "settlement_items_select_own_or_ops"
on public.settlement_items for select
to authenticated
using (
  app_private.is_admin_or_manager()
  or exists (
    select 1 from public.settlement_batches b
    where b.id = settlement_items.settlement_id
      and b.merchant_id = app_private.current_merchant_id()
  )
);

drop policy if exists "audit_logs_select_scoped" on public.audit_logs;
create policy "audit_logs_select_scoped"
on public.audit_logs for select
to authenticated
using (
  app_private.is_admin_or_manager()
  or actor_id = (select auth.uid())
);

drop policy if exists "alerts_select_ops_or_related" on public.alerts;
create policy "alerts_select_ops_or_related"
on public.alerts for select
to authenticated
using (
  app_private.is_admin_or_manager()
  or exists (
    select 1 from public.transfers t
    where t.id = alerts.transfer_id
      and (t.from_merchant_id = app_private.current_merchant_id() or t.to_merchant_id = app_private.current_merchant_id())
  )
);

drop policy if exists "idempotency_insert_self" on public.idempotency_keys;
create policy "idempotency_insert_self"
on public.idempotency_keys for insert
to authenticated
with check (actor_id = (select auth.uid()));

drop policy if exists "rate_limit_insert_own" on public.rate_limit_events;
create policy "rate_limit_insert_own"
on public.rate_limit_events for insert
to authenticated
with check (merchant_id = app_private.current_merchant_id() or app_private.is_admin_or_manager());
