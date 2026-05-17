create extension if not exists pgcrypto;

create type public.app_role as enum ('admin', 'manager', 'merchant');
create type public.account_status as enum ('active', 'inactive', 'suspended');
create type public.merchant_status as enum ('pending', 'active', 'suspended', 'terminated');
create type public.transfer_kind as enum ('send', 'request');
create type public.transfer_status as enum ('draft', 'requested', 'pending_merchant', 'pending_admin', 'completed', 'rejected', 'failed', 'refunded', 'settled');
create type public.audit_severity as enum ('info', 'warning', 'error', 'critical');

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text not null unique,
  first_name text not null,
  last_name text not null,
  role public.app_role not null default 'merchant',
  status public.account_status not null default 'active',
  merchant_id uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.merchants (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  business_name text not null,
  business_type text not null default 'corporation',
  contact_email text not null,
  contact_phone text not null default '',
  default_currency char(3) not null default 'INR',
  supported_currencies char(3)[] not null default array['INR','USD','EUR','GBP','JPY','CAD','AUD','CHF','SGD']::char(3)[],
  status public.merchant_status not null default 'pending',
  onboarding_status text not null default 'documents_pending',
  auto_approval_enabled boolean not null default false,
  risk_score integer not null default 0 check (risk_score between 0 and 100),
  initial_balance_minor bigint not null default 100000000,
  high_value_threshold_minor bigint not null default 80000000,
  metadata jsonb not null default '{}'::jsonb,
  approved_by uuid references public.profiles(id),
  approved_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.profiles
  add constraint profiles_merchant_id_fkey foreign key (merchant_id) references public.merchants(id);

create table public.merchant_balances (
  merchant_id uuid not null references public.merchants(id) on delete cascade,
  currency char(3) not null,
  available_minor bigint not null default 0,
  pending_minor bigint not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (merchant_id, currency)
);

create table public.fee_rules (
  id uuid primary key default gen_random_uuid(),
  merchant_id uuid references public.merchants(id) on delete cascade,
  currency char(3) not null,
  percentage_bps integer not null default 100,
  flat_minor bigint not null default 0,
  active boolean not null default true,
  created_at timestamptz not null default now()
);

create table public.exchange_rates (
  id uuid primary key default gen_random_uuid(),
  base_currency char(3) not null,
  target_currency char(3) not null,
  rate numeric(20, 10) not null,
  inverse_rate numeric(20, 10) not null,
  source text not null default 'seed',
  status text not null default 'active',
  fetched_at timestamptz not null default now(),
  valid_until timestamptz,
  created_at timestamptz not null default now()
);

create table public.transfers (
  id uuid primary key default gen_random_uuid(),
  transfer_number text not null unique,
  kind public.transfer_kind not null,
  from_merchant_id uuid not null references public.merchants(id),
  to_merchant_id uuid not null references public.merchants(id),
  amount_minor bigint not null check (amount_minor > 0),
  currency char(3) not null,
  fee_minor bigint not null default 0,
  fee_bps integer not null default 0,
  net_amount_minor bigint not null default 0,
  status public.transfer_status not null default 'pending_admin',
  idempotency_key text,
  note text,
  provider_reference text,
  is_high_value boolean not null default false,
  created_by uuid references public.profiles(id),
  approved_by uuid references public.profiles(id),
  approved_at timestamptz,
  rejected_by uuid references public.profiles(id),
  rejected_at timestamptz,
  rejection_reason text,
  completed_at timestamptz,
  settled_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint transfers_amount_fee_net_check check (
    fee_minor >= 0
    and fee_bps >= 0
    and net_amount_minor >= 0
    and fee_minor <= amount_minor
    and net_amount_minor = amount_minor - fee_minor
  )
);

create unique index transfers_idempotency_key_unique
  on public.transfers(idempotency_key)
  where idempotency_key is not null;

create table public.transfer_events (
  id uuid primary key default gen_random_uuid(),
  transfer_id uuid not null references public.transfers(id) on delete cascade,
  event_type text not null,
  actor_id uuid references public.profiles(id),
  payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create table public.payment_intents (
  id uuid primary key default gen_random_uuid(),
  transfer_id uuid not null references public.transfers(id) on delete cascade,
  provider text not null default 'mock',
  provider_intent_id text not null,
  status text not null,
  payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.provider_events (
  id uuid primary key default gen_random_uuid(),
  provider text not null,
  event_id text not null,
  event_type text not null,
  payload jsonb not null,
  received_at timestamptz not null default now(),
  unique (provider, event_id)
);

create table public.settlement_batches (
  id uuid primary key default gen_random_uuid(),
  settlement_number text not null unique,
  merchant_id uuid not null references public.merchants(id),
  currency char(3) not null,
  gross_minor bigint not null,
  fee_minor bigint not null,
  net_minor bigint not null,
  transfer_count integer not null,
  status text not null default 'pending',
  period_start timestamptz not null,
  period_end timestamptz not null,
  reconciled_at timestamptz,
  created_at timestamptz not null default now()
);

create table public.settlement_items (
  settlement_id uuid not null references public.settlement_batches(id) on delete cascade,
  transfer_id uuid not null references public.transfers(id),
  primary key (settlement_id, transfer_id)
);

create table public.audit_logs (
  id uuid primary key default gen_random_uuid(),
  action text not null,
  category text not null,
  actor_id uuid references public.profiles(id),
  actor_email text,
  actor_role public.app_role,
  resource_type text,
  resource_id uuid,
  severity public.audit_severity not null default 'info',
  before_data jsonb,
  after_data jsonb,
  metadata jsonb not null default '{}'::jsonb,
  correlation_id text,
  created_at timestamptz not null default now()
);

create table public.alerts (
  id uuid primary key default gen_random_uuid(),
  type text not null,
  transfer_id uuid references public.transfers(id) on delete cascade,
  message text not null,
  severity public.audit_severity not null default 'warning',
  read_at timestamptz,
  created_at timestamptz not null default now()
);

create table public.idempotency_keys (
  key text primary key,
  actor_id uuid references public.profiles(id),
  request_hash text not null,
  response jsonb,
  expires_at timestamptz not null,
  created_at timestamptz not null default now()
);

create table public.rate_limit_events (
  id uuid primary key default gen_random_uuid(),
  merchant_id uuid not null references public.merchants(id) on delete cascade,
  action text not null,
  created_at timestamptz not null default now()
);

create index profiles_role_idx on public.profiles(role);
create index profiles_status_idx on public.profiles(status);
create index profiles_merchant_id_idx on public.profiles(merchant_id);
create index merchants_status_idx on public.merchants(status);
create index merchants_approved_by_idx on public.merchants(approved_by);
create index balances_merchant_idx on public.merchant_balances(merchant_id);
create index fee_rules_merchant_currency_active_idx on public.fee_rules(merchant_id, currency, active);
create index exchange_rates_pair_idx on public.exchange_rates(base_currency, target_currency, status, fetched_at desc);
create index transfers_from_idx on public.transfers(from_merchant_id, created_at desc);
create index transfers_to_idx on public.transfers(to_merchant_id, created_at desc);
create index transfers_status_idx on public.transfers(status, created_at desc);
create index transfers_created_by_idx on public.transfers(created_by);
create index transfers_approved_by_idx on public.transfers(approved_by);
create index transfers_rejected_by_idx on public.transfers(rejected_by);
create index transfer_events_transfer_actor_idx on public.transfer_events(transfer_id, actor_id, created_at desc);
create index payment_intents_transfer_idx on public.payment_intents(transfer_id);
create index provider_events_type_idx on public.provider_events(provider, event_type, received_at desc);
create index settlement_batches_merchant_idx on public.settlement_batches(merchant_id, created_at desc);
create index settlement_items_transfer_idx on public.settlement_items(transfer_id);
create index audit_logs_actor_idx on public.audit_logs(actor_id, created_at desc);
create index audit_logs_resource_idx on public.audit_logs(resource_type, resource_id);
create index audit_logs_created_idx on public.audit_logs(created_at desc, category);
create index alerts_transfer_idx on public.alerts(transfer_id);
create index alerts_unread_idx on public.alerts(created_at desc) where read_at is null;
create index idempotency_keys_actor_idx on public.idempotency_keys(actor_id);
create index idempotency_keys_expires_idx on public.idempotency_keys(expires_at);
create index rate_limit_events_merchant_action_idx on public.rate_limit_events(merchant_id, action, created_at desc);

revoke all on all tables in schema public from anon, authenticated;
revoke all on all routines in schema public from anon, authenticated;

grant usage on schema public to anon, authenticated, service_role;
grant select on public.exchange_rates to anon, authenticated;
grant select, insert, update on public.profiles to authenticated;
grant select on public.merchants, public.merchant_balances, public.fee_rules, public.transfers, public.transfer_events, public.settlement_batches, public.settlement_items, public.audit_logs, public.alerts to authenticated;
grant insert on public.idempotency_keys, public.rate_limit_events to authenticated;
grant select, insert, update, delete on all tables in schema public to service_role;
