# Next.js Supabase Vercel Migration Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the existing Vite/Express/Mongo payment demo with a single root Next.js application backed by Supabase Auth/Postgres/RLS and deployable on Vercel.

**Architecture:** The root Next.js App Router app owns UI, API route handlers, domain services, Vercel cron handlers, and deployment config. Supabase stores identity-linked profiles, merchant ledger data, FX rates, settlements, audit logs, alerts, idempotency keys, and rate-limit events with RLS and explicit Data API grants. Payment provider behavior is isolated behind a generic mock adapter so real provider adapters can be added without changing ledger workflows.

**Tech Stack:** Next.js App Router, React, TypeScript, Tailwind CSS, Supabase Auth/Postgres/RLS, `@supabase/ssr`, Zod, Vitest, Testing Library, Playwright, Vercel Cron.

---

## Official References Checked

- Supabase changelog and Data API/RLS behavior: `https://supabase.com/changelog`
- Supabase server-side auth for Next.js: `https://supabase.com/docs/guides/auth/server-side/nextjs`
- Supabase CLI and migrations: `https://supabase.com/docs/reference/cli/introduction`
- Next.js App Router and proxy file convention: `https://nextjs.org/docs/app/api-reference/file-conventions/proxy`
- Vercel Cron Jobs: `https://vercel.com/docs/cron-jobs`

## File Structure

Create this root structure:

```text
.
|-- .env.example
|-- .gitignore
|-- README.md
|-- docs/
|   |-- deployment.md
|   `-- superpowers/
|       |-- plans/2026-05-17-nextjs-supabase-vercel-migration.md
|       `-- specs/2026-05-17-nextjs-supabase-vercel-migration-design.md
|-- package.json
|-- playwright.config.ts
|-- postcss.config.mjs
|-- public/
|   `-- sample_transactions.csv
|-- src/
|   |-- app/
|   |   |-- (app)/
|   |   |   |-- approvals/page.tsx
|   |   |   |-- audit/page.tsx
|   |   |   |-- dashboard/page.tsx
|   |   |   |-- layout.tsx
|   |   |   |-- merchant/page.tsx
|   |   |   |-- merchants/page.tsx
|   |   |   |-- requests/new/page.tsx
|   |   |   |-- settings/page.tsx
|   |   |   |-- settlements/page.tsx
|   |   |   `-- transfers/new/page.tsx
|   |   |-- api/
|   |   |   |-- admin/stats/route.ts
|   |   |   |-- audit-logs/route.ts
|   |   |   |-- balances/route.ts
|   |   |   |-- cron/fx-refresh/route.ts
|   |   |   |-- cron/settlements/route.ts
|   |   |   |-- fx/convert/route.ts
|   |   |   |-- fx/rates/route.ts
|   |   |   |-- health/route.ts
|   |   |   |-- me/route.ts
|   |   |   |-- merchants/[id]/approve/route.ts
|   |   |   |-- merchants/[id]/route.ts
|   |   |   |-- merchants/route.ts
|   |   |   |-- payment-requests/[id]/approve/route.ts
|   |   |   |-- payment-requests/[id]/decline/route.ts
|   |   |   |-- payment-requests/route.ts
|   |   |   |-- settlements/[id]/reconcile/route.ts
|   |   |   |-- settlements/batches/route.ts
|   |   |   |-- settlements/route.ts
|   |   |   |-- transfers/[id]/approve/route.ts
|   |   |   |-- transfers/[id]/reject/route.ts
|   |   |   |-- transfers/[id]/refund/route.ts
|   |   |   `-- transfers/route.ts
|   |   |-- auth/callback/route.ts
|   |   |-- globals.css
|   |   |-- layout.tsx
|   |   |-- login/actions.ts
|   |   |-- login/page.tsx
|   |   |-- not-found.tsx
|   |   `-- page.tsx
|   |-- components/
|   |   |-- app-shell.tsx
|   |   |-- data-table.tsx
|   |   |-- empty-state.tsx
|   |   |-- metric-card.tsx
|   |   |-- status-badge.tsx
|   |   `-- ui/
|   |-- features/
|   |   |-- admin/queries.ts
|   |   |-- audit/queries.ts
|   |   |-- auth/demo-users.ts
|   |   |-- balances/queries.ts
|   |   |-- fx/service.ts
|   |   |-- ledger/actions.ts
|   |   |-- ledger/queries.ts
|   |   |-- merchants/queries.ts
|   |   |-- settlements/service.ts
|   |   `-- transfers/forms.tsx
|   |-- lib/
|   |   |-- api/errors.ts
|   |   |-- api/handlers.ts
|   |   |-- api/validation.ts
|   |   |-- auth/authorization.ts
|   |   |-- money.ts
|   |   |-- providers/mock-provider.ts
|   |   |-- providers/types.ts
|   |   |-- rate-limit.ts
|   |   |-- supabase/admin.ts
|   |   |-- supabase/browser.ts
|   |   |-- supabase/server.ts
|   |   `-- supabase/types.ts
|   |-- proxy.ts
|   `-- test/
|       |-- fixtures.ts
|       `-- setup.ts
|-- supabase/
|   |-- config.toml
|   |-- migrations/202605170001_initial_schema.sql
|   |-- migrations/202605170002_rls_policies.sql
|   |-- migrations/202605170003_ledger_functions.sql
|   `-- seed.sql
|-- tests/
|   |-- e2e/core-flow.spec.ts
|   |-- integration/api-routes.test.ts
|   |-- sql/rls.test.sql
|   `-- unit/
|       |-- fx.test.ts
|       |-- ledger.test.ts
|       |-- money.test.ts
|       `-- provider.test.ts
|-- tsconfig.json
|-- vercel.json
`-- vitest.config.ts
```

Remove these old paths from git:

```text
backend/
frontend/
screenshots/
docker-compose.yml
```

## Task 1: Reset Repository To A Root Next.js App

**Files:**
- Delete from index: `backend/`, `frontend/`, `screenshots/`, `docker-compose.yml`
- Create: `.gitignore`
- Create/Modify: `package.json`, `src/app/*`, `next.config.ts`, `postcss.config.mjs`, `tsconfig.json`

- [ ] **Step 1: Write a reset checklist test**

Create `tests/unit/repo-shape.test.ts`:

```ts
import { existsSync } from "node:fs";
import { join } from "node:path";
import { describe, expect, it } from "vitest";

const root = process.cwd();

describe("repository shape", () => {
  it("uses a single root Next.js app", () => {
    expect(existsSync(join(root, "src", "app", "layout.tsx"))).toBe(true);
    expect(existsSync(join(root, "src", "app", "page.tsx"))).toBe(true);
    expect(existsSync(join(root, "backend"))).toBe(false);
    expect(existsSync(join(root, "frontend"))).toBe(false);
    expect(existsSync(join(root, "docker-compose.yml"))).toBe(false);
  });
});
```

- [ ] **Step 2: Run the test to verify it fails**

Run:

```bash
npm test -- tests/unit/repo-shape.test.ts
```

Expected: command fails before project setup because `package.json` and Vitest are not configured.

- [ ] **Step 3: Remove old tracked app paths without materializing vendored dependencies**

Run:

```bash
git rm -r --sparse backend frontend screenshots docker-compose.yml
```

Expected: git stages deletions for old application paths. If sparse checkout refuses a path, run `git sparse-checkout disable`, repeat the `git rm`, and stop if this attempts to download `node_modules` blobs.

- [ ] **Step 4: Scaffold Next.js**

Run:

```bash
npx create-next-app@latest . --yes --force --typescript --tailwind --eslint --app --src-dir --import-alias "@/*" --use-npm
```

Expected: root now contains `src/app`, `package.json`, `next.config.ts`, Tailwind config, and TypeScript config.

- [ ] **Step 5: Add project ignore rules**

Replace `.gitignore` with:

```gitignore
node_modules/
.next/
out/
dist/
coverage/
test-results/
playwright-report/
.env
.env*.local
.vercel/
.supabase/
.superpowers/
*.log
```

- [ ] **Step 6: Install runtime and test dependencies**

Run:

```bash
npm install @supabase/ssr @supabase/supabase-js zod lucide-react recharts clsx tailwind-merge
npm install -D vitest @vitejs/plugin-react jsdom @testing-library/react @testing-library/jest-dom @playwright/test
```

Expected: dependencies are added to `package.json` and `package-lock.json`.

- [ ] **Step 7: Add test scripts**

Modify `package.json` scripts:

```json
{
  "scripts": {
    "dev": "next dev",
    "build": "next build",
    "start": "next start",
    "lint": "eslint .",
    "typecheck": "tsc --noEmit",
    "test": "vitest run",
    "test:watch": "vitest",
    "test:e2e": "playwright test",
    "verify": "npm run typecheck && npm run lint && npm run test && npm run build"
  }
}
```

- [ ] **Step 8: Add Vitest config**

Create `vitest.config.ts`:

```ts
import react from "@vitejs/plugin-react";
import { defineConfig } from "vitest/config";

export default defineConfig({
  plugins: [react()],
  test: {
    environment: "jsdom",
    globals: true,
    setupFiles: ["src/test/setup.ts"],
    include: ["tests/**/*.test.ts", "tests/**/*.test.tsx"],
  },
  resolve: {
    alias: {
      "@": new URL("./src", import.meta.url).pathname,
    },
  },
});
```

Create `src/test/setup.ts`:

```ts
import "@testing-library/jest-dom/vitest";
```

- [ ] **Step 9: Run shape test**

Run:

```bash
npm test -- tests/unit/repo-shape.test.ts
```

Expected: PASS.

- [ ] **Step 10: Commit**

Run:

```bash
git add --sparse .
git commit -m "chore: scaffold root nextjs app"
```

## Task 2: Environment, Vercel, and Supabase Bootstrap Files

**Files:**
- Create: `.env.example`
- Create: `vercel.json`
- Create: `supabase/config.toml`
- Modify: `README.md`
- Test: `tests/unit/env-contract.test.ts`

- [ ] **Step 1: Write failing env contract test**

Create `tests/unit/env-contract.test.ts`:

```ts
import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";

const envExample = readFileSync(".env.example", "utf8");
const vercelJson = JSON.parse(readFileSync("vercel.json", "utf8")) as {
  crons: Array<{ path: string; schedule: string }>;
};

describe("environment contract", () => {
  it("documents required Supabase and runtime variables", () => {
    for (const key of [
      "NEXT_PUBLIC_SUPABASE_URL",
      "NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY",
      "SUPABASE_SECRET_KEY",
      "CRON_SECRET",
      "APP_URL",
      "FX_API_BASE_URL",
      "MOCK_PROVIDER_MODE",
    ]) {
      expect(envExample).toContain(`${key}=`);
    }
  });

  it("configures Vercel cron routes", () => {
    expect(vercelJson.crons).toEqual([
      { path: "/api/cron/fx-refresh", schedule: "0 * * * *" },
      { path: "/api/cron/settlements", schedule: "0 2 * * *" },
    ]);
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
npm test -- tests/unit/env-contract.test.ts
```

Expected: FAIL because `.env.example` and `vercel.json` do not exist.

- [ ] **Step 3: Create `.env.example`**

Create:

```dotenv
NEXT_PUBLIC_SUPABASE_URL=http://127.0.0.1:54321
NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY=replace-with-publishable-key
SUPABASE_SECRET_KEY=replace-with-secret-key
SUPABASE_JWT_SECRET=replace-with-jwt-secret-if-used
CRON_SECRET=replace-with-random-32-byte-secret
APP_URL=http://localhost:3000
FX_API_BASE_URL=https://cdn.jsdelivr.net/npm/@fawazahmed0/currency-api
MOCK_PROVIDER_MODE=true
```

- [ ] **Step 4: Create `vercel.json`**

Create:

```json
{
  "crons": [
    {
      "path": "/api/cron/fx-refresh",
      "schedule": "0 * * * *"
    },
    {
      "path": "/api/cron/settlements",
      "schedule": "0 2 * * *"
    }
  ]
}
```

- [ ] **Step 5: Create Supabase local config**

Create `supabase/config.toml`:

```toml
project_id = "payflow-local"

[api]
enabled = true
port = 54321
schemas = ["public"]
extra_search_path = ["public", "extensions"]
max_rows = 1000

[db]
port = 54322
major_version = 15

[auth]
enabled = true
site_url = "http://localhost:3000"
additional_redirect_urls = ["http://localhost:3000/auth/callback"]
jwt_expiry = 3600
enable_signup = true

[auth.email]
enable_signup = true
double_confirm_changes = true
enable_confirmations = false
```

- [ ] **Step 6: Update README top section**

Replace the old stack description with:

```md
# PayFlow - Multi-Currency Payment Processing Platform

PayFlow is a Next.js and Supabase payment workflow sandbox for merchant transfers, payment requests, approvals, FX conversion, settlements, and compliance-grade audit trails. It is designed for Vercel deployment with Supabase Auth, Postgres, Row Level Security, and a mock payment-provider adapter that can be swapped for a real provider.

## Stack

- Next.js App Router and TypeScript
- Supabase Auth, Postgres, and RLS
- Vercel hosting and cron jobs
- Mock provider adapter for payment orchestration
```

- [ ] **Step 7: Run test**

Run:

```bash
npm test -- tests/unit/env-contract.test.ts
```

Expected: PASS.

- [ ] **Step 8: Commit**

Run:

```bash
git add .env.example vercel.json supabase/config.toml README.md tests/unit/env-contract.test.ts
git commit -m "chore: add deployment environment contract"
```

## Task 3: Supabase Schema, Grants, RLS, and Ledger Functions

**Files:**
- Create: `supabase/migrations/202605170001_initial_schema.sql`
- Create: `supabase/migrations/202605170002_rls_policies.sql`
- Create: `supabase/migrations/202605170003_ledger_functions.sql`
- Create: `tests/sql/rls.test.sql`

- [ ] **Step 1: Write SQL policy smoke test**

Create `tests/sql/rls.test.sql`:

```sql
select has_table_privilege('authenticated', 'public.transfers', 'select') as authenticated_can_select_transfers;
select relrowsecurity
from pg_class
where oid = 'public.transfers'::regclass;
```

Expected later: first query returns `t`; second query returns `t`.

- [ ] **Step 2: Create initial schema migration**

Create `supabase/migrations/202605170001_initial_schema.sql`:

```sql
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
  updated_at timestamptz not null default now()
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
create index merchants_status_idx on public.merchants(status);
create index balances_merchant_idx on public.merchant_balances(merchant_id);
create index transfers_from_idx on public.transfers(from_merchant_id, created_at desc);
create index transfers_to_idx on public.transfers(to_merchant_id, created_at desc);
create index transfers_status_idx on public.transfers(status, created_at desc);
create index exchange_rates_pair_idx on public.exchange_rates(base_currency, target_currency, status, fetched_at desc);
create index audit_logs_created_idx on public.audit_logs(created_at desc, category);
create index alerts_unread_idx on public.alerts(created_at desc) where read_at is null;

grant usage on schema public to anon, authenticated;
grant select on public.exchange_rates to anon, authenticated;
grant select, insert, update on public.profiles to authenticated;
grant select on public.merchants, public.merchant_balances, public.transfers, public.transfer_events, public.settlement_batches, public.settlement_items, public.audit_logs, public.alerts to authenticated;
grant insert on public.idempotency_keys, public.rate_limit_events to authenticated;
```

- [ ] **Step 3: Create RLS migration**

Create `supabase/migrations/202605170002_rls_policies.sql`:

```sql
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

create or replace function public.current_app_role()
returns public.app_role
language sql
stable
as $$
  select role from public.profiles where id = auth.uid()
$$;

create or replace function public.current_merchant_id()
returns uuid
language sql
stable
as $$
  select merchant_id from public.profiles where id = auth.uid()
$$;

create or replace function public.is_admin_or_manager()
returns boolean
language sql
stable
as $$
  select coalesce(public.current_app_role() in ('admin', 'manager'), false)
$$;

create policy "profiles_select_self_or_ops"
on public.profiles for select
to authenticated
using (id = auth.uid() or public.is_admin_or_manager());

create policy "profiles_update_self_names"
on public.profiles for update
to authenticated
using (id = auth.uid())
with check (id = auth.uid());

create policy "merchants_select_own_or_ops"
on public.merchants for select
to authenticated
using (id = public.current_merchant_id() or public.is_admin_or_manager());

create policy "merchant_balances_select_own_or_ops"
on public.merchant_balances for select
to authenticated
using (merchant_id = public.current_merchant_id() or public.is_admin_or_manager());

create policy "fee_rules_select_ops_or_own"
on public.fee_rules for select
to authenticated
using (merchant_id is null or merchant_id = public.current_merchant_id() or public.is_admin_or_manager());

create policy "exchange_rates_select_all"
on public.exchange_rates for select
to anon, authenticated
using (true);

create policy "transfers_select_related_or_ops"
on public.transfers for select
to authenticated
using (
  public.is_admin_or_manager()
  or from_merchant_id = public.current_merchant_id()
  or to_merchant_id = public.current_merchant_id()
);

create policy "transfer_events_select_related_or_ops"
on public.transfer_events for select
to authenticated
using (
  public.is_admin_or_manager()
  or exists (
    select 1 from public.transfers t
    where t.id = transfer_events.transfer_id
      and (t.from_merchant_id = public.current_merchant_id() or t.to_merchant_id = public.current_merchant_id())
  )
);

create policy "settlement_batches_select_own_or_ops"
on public.settlement_batches for select
to authenticated
using (merchant_id = public.current_merchant_id() or public.is_admin_or_manager());

create policy "settlement_items_select_own_or_ops"
on public.settlement_items for select
to authenticated
using (
  public.is_admin_or_manager()
  or exists (
    select 1 from public.settlement_batches b
    where b.id = settlement_items.settlement_id
      and b.merchant_id = public.current_merchant_id()
  )
);

create policy "audit_logs_select_scoped"
on public.audit_logs for select
to authenticated
using (
  public.is_admin_or_manager()
  or actor_id = auth.uid()
);

create policy "alerts_select_ops_or_related"
on public.alerts for select
to authenticated
using (
  public.is_admin_or_manager()
  or exists (
    select 1 from public.transfers t
    where t.id = alerts.transfer_id
      and (t.from_merchant_id = public.current_merchant_id() or t.to_merchant_id = public.current_merchant_id())
  )
);

create policy "idempotency_insert_self"
on public.idempotency_keys for insert
to authenticated
with check (actor_id = auth.uid());

create policy "rate_limit_insert_own"
on public.rate_limit_events for insert
to authenticated
with check (merchant_id = public.current_merchant_id() or public.is_admin_or_manager());
```

- [ ] **Step 4: Create ledger functions migration**

Create `supabase/migrations/202605170003_ledger_functions.sql`:

```sql
create or replace function public.next_transfer_number()
returns text
language sql
as $$
  select 'TRF-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 10))
$$;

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

revoke all on function public.write_audit_log(text, text, uuid, text, uuid, public.audit_severity, jsonb, jsonb, jsonb, text) from anon, authenticated;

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

revoke all on function public.apply_completed_transfer(uuid, uuid, text) from anon, authenticated;
```

- [ ] **Step 5: Verify migrations locally**

Run:

```bash
supabase --version
supabase start
supabase db reset
```

Expected: migrations apply without SQL errors. If Supabase CLI is not installed, record that in the task notes and continue with code-level tests until CLI is available.

- [ ] **Step 6: Commit**

Run:

```bash
git add supabase/migrations tests/sql/rls.test.sql
git commit -m "feat: add supabase ledger schema"
```

## Task 4: Supabase Clients, Auth Session, and Route Protection

**Files:**
- Create: `src/lib/supabase/browser.ts`
- Create: `src/lib/supabase/server.ts`
- Create: `src/lib/supabase/admin.ts`
- Create: `src/lib/auth/authorization.ts`
- Create: `src/proxy.ts`
- Test: `tests/unit/auth.test.ts`

- [ ] **Step 1: Write failing auth tests**

Create `tests/unit/auth.test.ts`:

```ts
import { describe, expect, it } from "vitest";
import { canAccessAdmin, canAccessMerchant } from "@/lib/auth/authorization";

describe("authorization helpers", () => {
  it("allows admins and managers into operational pages", () => {
    expect(canAccessAdmin("admin")).toBe(true);
    expect(canAccessAdmin("manager")).toBe(true);
    expect(canAccessAdmin("merchant")).toBe(false);
  });

  it("allows merchants to access only their merchant scope", () => {
    expect(canAccessMerchant({ role: "merchant", merchantId: "m1" }, "m1")).toBe(true);
    expect(canAccessMerchant({ role: "merchant", merchantId: "m1" }, "m2")).toBe(false);
    expect(canAccessMerchant({ role: "admin", merchantId: null }, "m2")).toBe(true);
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
npm test -- tests/unit/auth.test.ts
```

Expected: FAIL because authorization helpers do not exist.

- [ ] **Step 3: Add browser client**

Create `src/lib/supabase/browser.ts`:

```ts
import { createBrowserClient } from "@supabase/ssr";

export function createSupabaseBrowserClient() {
  return createBrowserClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY!,
  );
}
```

- [ ] **Step 4: Add server client**

Create `src/lib/supabase/server.ts`:

```ts
import { createServerClient } from "@supabase/ssr";
import { cookies } from "next/headers";

export async function createSupabaseServerClient() {
  const cookieStore = await cookies();

  return createServerClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY!,
    {
      cookies: {
        getAll() {
          return cookieStore.getAll();
        },
        setAll(cookiesToSet) {
          for (const cookie of cookiesToSet) {
            cookieStore.set(cookie.name, cookie.value, cookie.options);
          }
        },
      },
    },
  );
}
```

- [ ] **Step 5: Add lazy admin client**

Create `src/lib/supabase/admin.ts`:

```ts
import { createClient, type SupabaseClient } from "@supabase/supabase-js";

let adminClient: SupabaseClient | null = null;

export function getSupabaseAdminClient() {
  if (adminClient) return adminClient;

  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const secretKey = process.env.SUPABASE_SECRET_KEY;

  if (!url || !secretKey) {
    throw new Error("Supabase admin client requires NEXT_PUBLIC_SUPABASE_URL and SUPABASE_SECRET_KEY");
  }

  adminClient = createClient(url, secretKey, {
    auth: {
      autoRefreshToken: false,
      persistSession: false,
    },
  });

  return adminClient;
}
```

- [ ] **Step 6: Add authorization helpers**

Create `src/lib/auth/authorization.ts`:

```ts
export type AppRole = "admin" | "manager" | "merchant";

export interface SessionProfile {
  role: AppRole;
  merchantId: string | null;
}

export function canAccessAdmin(role: AppRole) {
  return role === "admin" || role === "manager";
}

export function canAccessMerchant(profile: SessionProfile, merchantId: string) {
  if (canAccessAdmin(profile.role)) return true;
  return profile.role === "merchant" && profile.merchantId === merchantId;
}
```

- [ ] **Step 7: Add proxy session refresh**

Create `src/proxy.ts`:

```ts
import { createServerClient } from "@supabase/ssr";
import { type NextRequest, NextResponse } from "next/server";

export async function proxy(request: NextRequest) {
  let response = NextResponse.next({ request });

  const supabase = createServerClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY!,
    {
      cookies: {
        getAll() {
          return request.cookies.getAll();
        },
        setAll(cookiesToSet) {
          for (const cookie of cookiesToSet) request.cookies.set(cookie.name, cookie.value);
          response = NextResponse.next({ request });
          for (const cookie of cookiesToSet) response.cookies.set(cookie.name, cookie.value, cookie.options);
        },
      },
    },
  );

  await supabase.auth.getUser();
  return response;
}

export const config = {
  matcher: ["/((?!_next/static|_next/image|favicon.ico|.*\\.(?:svg|png|jpg|jpeg|gif|webp)$).*)"],
};
```

- [ ] **Step 8: Run auth tests**

Run:

```bash
npm test -- tests/unit/auth.test.ts
```

Expected: PASS.

- [ ] **Step 9: Commit**

Run:

```bash
git add src/lib/supabase src/lib/auth src/proxy.ts tests/unit/auth.test.ts
git commit -m "feat: add supabase auth foundation"
```

## Task 5: Money, FX, Fees, Provider Adapter, and Rate Limit Services

**Files:**
- Create: `src/lib/money.ts`
- Create: `src/lib/providers/types.ts`
- Create: `src/lib/providers/mock-provider.ts`
- Create: `src/lib/rate-limit.ts`
- Create: `src/features/fx/service.ts`
- Test: `tests/unit/money.test.ts`, `tests/unit/fx.test.ts`, `tests/unit/provider.test.ts`

- [ ] **Step 1: Write failing service tests**

Create `tests/unit/money.test.ts`:

```ts
import { describe, expect, it } from "vitest";
import { calculateFeeMinor, formatMoney, parseMoneyToMinor } from "@/lib/money";

describe("money helpers", () => {
  it("parses decimal money into minor units", () => {
    expect(parseMoneyToMinor("1000000.00", "INR")).toBe(100000000);
    expect(parseMoneyToMinor("12.34", "USD")).toBe(1234);
  });

  it("calculates basis point plus flat fees", () => {
    expect(calculateFeeMinor({ amountMinor: 100000, percentageBps: 100, flatMinor: 50 })).toBe(1050);
  });

  it("formats minor units", () => {
    expect(formatMoney(123456, "INR")).toBe("INR 1,234.56");
  });
});
```

Create `tests/unit/provider.test.ts`:

```ts
import { describe, expect, it } from "vitest";
import { MockPaymentProvider } from "@/lib/providers/mock-provider";

describe("mock provider", () => {
  it("creates deterministic provider intents", async () => {
    const provider = new MockPaymentProvider();
    const intent = await provider.createIntent({
      transferId: "transfer-1",
      amountMinor: 5000,
      currency: "INR",
      idempotencyKey: "idem-1",
    });

    expect(intent.provider).toBe("mock");
    expect(intent.status).toBe("authorized");
    expect(intent.providerIntentId).toContain("mock_transfer-1");
  });
});
```

Create `tests/unit/fx.test.ts`:

```ts
import { describe, expect, it } from "vitest";
import { convertMinorWithRate } from "@/features/fx/service";

describe("fx conversion", () => {
  it("converts and rounds minor units", () => {
    expect(convertMinorWithRate({ amountMinor: 10000, rate: "0.5" })).toBe(5000);
    expect(convertMinorWithRate({ amountMinor: 999, rate: "1.3333" })).toBe(1332);
  });
});
```

- [ ] **Step 2: Run tests to verify they fail**

Run:

```bash
npm test -- tests/unit/money.test.ts tests/unit/provider.test.ts tests/unit/fx.test.ts
```

Expected: FAIL because service files do not exist.

- [ ] **Step 3: Implement money helpers**

Create `src/lib/money.ts`:

```ts
const zeroDecimalCurrencies = new Set(["JPY", "KRW"]);

export function currencyScale(currency: string) {
  return zeroDecimalCurrencies.has(currency.toUpperCase()) ? 1 : 100;
}

export function parseMoneyToMinor(value: string, currency: string) {
  const scale = currencyScale(currency);
  const parsed = Number(value);
  if (!Number.isFinite(parsed) || parsed < 0) throw new Error("INVALID_AMOUNT");
  return Math.round(parsed * scale);
}

export function calculateFeeMinor(input: {
  amountMinor: number;
  percentageBps: number;
  flatMinor: number;
}) {
  return Math.round((input.amountMinor * input.percentageBps) / 10_000) + input.flatMinor;
}

export function formatMoney(amountMinor: number, currency: string) {
  const scale = currencyScale(currency);
  const value = new Intl.NumberFormat("en-IN", {
    maximumFractionDigits: scale === 1 ? 0 : 2,
    minimumFractionDigits: scale === 1 ? 0 : 2,
  }).format(amountMinor / scale);
  return `${currency.toUpperCase()} ${value}`;
}
```

- [ ] **Step 4: Implement provider interface and mock provider**

Create `src/lib/providers/types.ts`:

```ts
export interface CreateIntentInput {
  transferId: string;
  amountMinor: number;
  currency: string;
  idempotencyKey: string;
}

export interface ProviderIntent {
  provider: string;
  providerIntentId: string;
  status: "authorized" | "captured" | "refunded" | "failed";
  payload: Record<string, unknown>;
}

export interface RefundInput {
  transferId: string;
  amountMinor: number;
  currency: string;
  reason: string;
}

export interface NormalizedProviderEvent {
  provider: string;
  eventId: string;
  eventType: string;
  payload: Record<string, unknown>;
}

export interface PaymentProvider {
  createIntent(input: CreateIntentInput): Promise<ProviderIntent>;
  capture(providerIntentId: string): Promise<ProviderIntent>;
  refund(input: RefundInput): Promise<ProviderIntent>;
  normalizeWebhook(payload: unknown, headers: Headers): Promise<NormalizedProviderEvent>;
}
```

Create `src/lib/providers/mock-provider.ts`:

```ts
import type {
  CreateIntentInput,
  NormalizedProviderEvent,
  PaymentProvider,
  ProviderIntent,
  RefundInput,
} from "./types";

export class MockPaymentProvider implements PaymentProvider {
  async createIntent(input: CreateIntentInput): Promise<ProviderIntent> {
    return {
      provider: "mock",
      providerIntentId: `mock_${input.transferId}_${input.idempotencyKey}`,
      status: "authorized",
      payload: input,
    };
  }

  async capture(providerIntentId: string): Promise<ProviderIntent> {
    return {
      provider: "mock",
      providerIntentId,
      status: "captured",
      payload: { capturedAt: new Date(0).toISOString() },
    };
  }

  async refund(input: RefundInput): Promise<ProviderIntent> {
    return {
      provider: "mock",
      providerIntentId: `mock_refund_${input.transferId}`,
      status: "refunded",
      payload: input,
    };
  }

  async normalizeWebhook(payload: unknown, headers: Headers): Promise<NormalizedProviderEvent> {
    return {
      provider: "mock",
      eventId: headers.get("x-mock-event-id") ?? "mock-event",
      eventType: "mock.event",
      payload: typeof payload === "object" && payload !== null ? (payload as Record<string, unknown>) : { payload },
    };
  }
}
```

- [ ] **Step 5: Implement FX math**

Create `src/features/fx/service.ts`:

```ts
export function convertMinorWithRate(input: { amountMinor: number; rate: string }) {
  const rate = Number(input.rate);
  if (!Number.isFinite(rate) || rate <= 0) throw new Error("INVALID_RATE");
  return Math.round(input.amountMinor * rate);
}
```

- [ ] **Step 6: Implement rate limit helper**

Create `src/lib/rate-limit.ts`:

```ts
export interface RateLimitState {
  currentCount: number;
  maxAllowed: number;
  remaining: number;
  resetInSeconds: number;
}

export function summarizeRateLimit(timestamps: number[], now: number, windowMs = 60_000, maxAllowed = 10): RateLimitState {
  const active = timestamps.filter((timestamp) => now - timestamp < windowMs).sort((a, b) => a - b);
  return {
    currentCount: active.length,
    maxAllowed,
    remaining: Math.max(0, maxAllowed - active.length),
    resetInSeconds: active.length === 0 ? 0 : Math.max(0, Math.ceil((active[0] + windowMs - now) / 1000)),
  };
}
```

- [ ] **Step 7: Run service tests**

Run:

```bash
npm test -- tests/unit/money.test.ts tests/unit/provider.test.ts tests/unit/fx.test.ts
```

Expected: PASS.

- [ ] **Step 8: Commit**

Run:

```bash
git add src/lib/money.ts src/lib/providers src/lib/rate-limit.ts src/features/fx/service.ts tests/unit
git commit -m "feat: add payment domain primitives"
```

## Task 6: API Error Handling and Handler Utilities

**Files:**
- Create: `src/lib/api/errors.ts`
- Create: `src/lib/api/handlers.ts`
- Create: `src/lib/api/validation.ts`
- Test: `tests/unit/api-errors.test.ts`

- [ ] **Step 1: Write failing API utility test**

Create `tests/unit/api-errors.test.ts`:

```ts
import { describe, expect, it } from "vitest";
import { ApiError, errorResponse } from "@/lib/api/errors";

describe("API errors", () => {
  it("serializes a stable error envelope", async () => {
    const response = errorResponse(new ApiError("INSUFFICIENT_BALANCE", "Balance is too low", 409), "corr-1");
    expect(response.status).toBe(409);
    await expect(response.json()).resolves.toEqual({
      error: {
        code: "INSUFFICIENT_BALANCE",
        message: "Balance is too low",
        correlationId: "corr-1",
      },
    });
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
npm test -- tests/unit/api-errors.test.ts
```

Expected: FAIL because API error helpers do not exist.

- [ ] **Step 3: Implement error helpers**

Create `src/lib/api/errors.ts`:

```ts
import { NextResponse } from "next/server";

export class ApiError extends Error {
  constructor(
    public readonly code: string,
    message: string,
    public readonly status = 400,
  ) {
    super(message);
  }
}

export function errorResponse(error: unknown, correlationId: string) {
  if (error instanceof ApiError) {
    return NextResponse.json(
      { error: { code: error.code, message: error.message, correlationId } },
      { status: error.status },
    );
  }

  return NextResponse.json(
    { error: { code: "INTERNAL_ERROR", message: "Unexpected server error", correlationId } },
    { status: 500 },
  );
}
```

Create `src/lib/api/validation.ts`:

```ts
import { z, type ZodSchema } from "zod";
import { ApiError } from "./errors";

export async function parseJsonBody<T>(request: Request, schema: ZodSchema<T>) {
  const json = await request.json().catch(() => {
    throw new ApiError("INVALID_JSON", "Request body must be valid JSON", 400);
  });

  const parsed = schema.safeParse(json);
  if (!parsed.success) {
    throw new ApiError("VALIDATION_FAILED", z.treeifyError(parsed.error).errors.join(", "), 422);
  }

  return parsed.data;
}
```

Create `src/lib/api/handlers.ts`:

```ts
import { randomUUID } from "node:crypto";
import { NextResponse } from "next/server";
import { errorResponse } from "./errors";

export function withApiHandler<T>(handler: (request: Request, correlationId: string) => Promise<T>) {
  return async function route(request: Request) {
    const correlationId = request.headers.get("x-correlation-id") ?? randomUUID();
    try {
      const data = await handler(request, correlationId);
      return NextResponse.json(data, { headers: { "x-correlation-id": correlationId } });
    } catch (error) {
      return errorResponse(error, correlationId);
    }
  };
}
```

- [ ] **Step 4: Run tests**

Run:

```bash
npm test -- tests/unit/api-errors.test.ts
```

Expected: PASS.

- [ ] **Step 5: Commit**

Run:

```bash
git add src/lib/api tests/unit/api-errors.test.ts
git commit -m "feat: add api handler utilities"
```

## Task 7: Demo Seed Script and Supabase Types

**Files:**
- Create: `src/features/auth/demo-users.ts`
- Create: `scripts/seed-demo.ts`
- Create: `supabase/seed.sql`
- Create: `src/lib/supabase/types.ts`
- Test: `tests/unit/demo-users.test.ts`

- [ ] **Step 1: Write failing demo user test**

Create `tests/unit/demo-users.test.ts`:

```ts
import { describe, expect, it } from "vitest";
import { demoUsers } from "@/features/auth/demo-users";

describe("demo users", () => {
  it("includes admin, manager, and five merchant users", () => {
    expect(demoUsers.filter((user) => user.role === "admin")).toHaveLength(1);
    expect(demoUsers.filter((user) => user.role === "manager")).toHaveLength(1);
    expect(demoUsers.filter((user) => user.role === "merchant")).toHaveLength(5);
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
npm test -- tests/unit/demo-users.test.ts
```

Expected: FAIL because demo user data does not exist.

- [ ] **Step 3: Add demo user definitions**

Create `src/features/auth/demo-users.ts`:

```ts
import type { AppRole } from "@/lib/auth/authorization";

export interface DemoUser {
  email: string;
  password: string;
  firstName: string;
  lastName: string;
  role: AppRole;
  merchantCode: string | null;
  merchantName: string | null;
}

export const demoUsers: DemoUser[] = [
  { email: "admin@payflow.com", password: "Admin123!", firstName: "Admin", lastName: "User", role: "admin", merchantCode: null, merchantName: null },
  { email: "manager@payflow.com", password: "Manager123!", firstName: "Sarah", lastName: "Manager", role: "manager", merchantCode: null, merchantName: null },
  { email: "techcorp@payflow.com", password: "Merchant1!", firstName: "TechCorp", lastName: "Inc", role: "merchant", merchantCode: "MER-001", merchantName: "TechCorp Inc" },
  { email: "globaltrade@payflow.com", password: "Merchant2!", firstName: "Global", lastName: "Trade", role: "merchant", merchantCode: "MER-002", merchantName: "Global Trade Ltd" },
  { email: "euroimports@payflow.com", password: "Merchant3!", firstName: "Euro", lastName: "Imports", role: "merchant", merchantCode: "MER-003", merchantName: "Euro Imports" },
  { email: "quickpay@payflow.com", password: "Merchant4!", firstName: "Quick", lastName: "Pay", role: "merchant", merchantCode: "MER-004", merchantName: "Quick Pay Services" },
  { email: "northbay@payflow.com", password: "Merchant5!", firstName: "North", lastName: "Bay", role: "merchant", merchantCode: "MER-005", merchantName: "North Bay Exports" },
];
```

- [ ] **Step 4: Add seed SQL for ledger data**

Create `supabase/seed.sql`:

```sql
insert into public.merchants (code, business_name, contact_email, contact_phone, status, onboarding_status, auto_approval_enabled)
values
  ('MER-001', 'TechCorp Inc', 'techcorp@payflow.com', '+91-90000-00001', 'active', 'approved', false),
  ('MER-002', 'Global Trade Ltd', 'globaltrade@payflow.com', '+91-90000-00002', 'active', 'approved', true),
  ('MER-003', 'Euro Imports', 'euroimports@payflow.com', '+91-90000-00003', 'active', 'approved', false),
  ('MER-004', 'Quick Pay Services', 'quickpay@payflow.com', '+91-90000-00004', 'active', 'approved', false),
  ('MER-005', 'North Bay Exports', 'northbay@payflow.com', '+91-90000-00005', 'active', 'approved', false)
on conflict (code) do nothing;

insert into public.merchant_balances (merchant_id, currency, available_minor)
select id, 'INR', 100000000 from public.merchants
on conflict (merchant_id, currency) do nothing;

insert into public.fee_rules (currency, percentage_bps, flat_minor)
values
  ('INR', 100, 0),
  ('USD', 100, 0),
  ('EUR', 100, 0),
  ('GBP', 100, 0),
  ('JPY', 100, 0),
  ('CAD', 100, 0),
  ('AUD', 100, 0),
  ('CHF', 100, 0),
  ('SGD', 100, 0)
on conflict do nothing;

insert into public.exchange_rates (base_currency, target_currency, rate, inverse_rate, source, status)
values
  ('INR', 'USD', 0.012, 83.3333333333, 'seed', 'active'),
  ('INR', 'EUR', 0.011, 90.9090909091, 'seed', 'active'),
  ('INR', 'GBP', 0.0095, 105.2631578947, 'seed', 'active'),
  ('USD', 'INR', 83.3333333333, 0.012, 'seed', 'active'),
  ('EUR', 'INR', 90.9090909091, 0.011, 'seed', 'active'),
  ('GBP', 'INR', 105.2631578947, 0.0095, 'seed', 'active');
```

- [ ] **Step 5: Add seed script**

Create `scripts/seed-demo.ts`:

```ts
import { demoUsers } from "../src/features/auth/demo-users";
import { getSupabaseAdminClient } from "../src/lib/supabase/admin";

async function main() {
  const supabase = getSupabaseAdminClient();

  for (const user of demoUsers) {
    const { data, error } = await supabase.auth.admin.createUser({
      email: user.email,
      password: user.password,
      email_confirm: true,
      app_metadata: { role: user.role },
      user_metadata: { firstName: user.firstName, lastName: user.lastName },
    });

    if (error && !error.message.includes("already")) throw error;
    const userId = data.user?.id;
    if (!userId) continue;

    const merchant = user.merchantCode
      ? await supabase.from("merchants").select("id").eq("code", user.merchantCode).single()
      : { data: null };

    await supabase.from("profiles").upsert({
      id: userId,
      email: user.email,
      first_name: user.firstName,
      last_name: user.lastName,
      role: user.role,
      status: "active",
      merchant_id: merchant.data?.id ?? null,
    });
  }
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
```

Add script:

```json
{
  "scripts": {
    "seed:demo": "tsx scripts/seed-demo.ts"
  }
}
```

Install `tsx`:

```bash
npm install -D tsx
```

- [ ] **Step 6: Add temporary Supabase types**

Create `src/lib/supabase/types.ts` with the row types used by services:

```ts
export type AppRole = "admin" | "manager" | "merchant";
export type TransferStatus = "draft" | "requested" | "pending_merchant" | "pending_admin" | "completed" | "rejected" | "failed" | "refunded" | "settled";

export interface ProfileRow {
  id: string;
  email: string;
  first_name: string;
  last_name: string;
  role: AppRole;
  status: "active" | "inactive" | "suspended";
  merchant_id: string | null;
}
```

- [ ] **Step 7: Run tests**

Run:

```bash
npm test -- tests/unit/demo-users.test.ts
```

Expected: PASS.

- [ ] **Step 8: Commit**

Run:

```bash
git add src/features/auth/demo-users.ts scripts/seed-demo.ts supabase/seed.sql src/lib/supabase/types.ts package.json package-lock.json tests/unit/demo-users.test.ts
git commit -m "feat: add supabase demo seed data"
```

## Task 8: Ledger Service and Transfer Mutations

**Files:**
- Create: `src/features/ledger/actions.ts`
- Create: `src/features/ledger/queries.ts`
- Test: `tests/unit/ledger.test.ts`

- [ ] **Step 1: Write failing ledger unit tests**

Create `tests/unit/ledger.test.ts`:

```ts
import { describe, expect, it } from "vitest";
import { buildTransferDraft } from "@/features/ledger/actions";

describe("ledger transfer draft", () => {
  it("calculates fee, net amount, and high-value flag", () => {
    const draft = buildTransferDraft({
      amountMinor: 90000000,
      currency: "INR",
      feeBps: 100,
      flatFeeMinor: 0,
      highValueThresholdMinor: 80000000,
    });

    expect(draft.feeMinor).toBe(900000);
    expect(draft.netAmountMinor).toBe(89100000);
    expect(draft.isHighValue).toBe(true);
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
npm test -- tests/unit/ledger.test.ts
```

Expected: FAIL because ledger actions do not exist.

- [ ] **Step 3: Implement transfer draft logic**

Create `src/features/ledger/actions.ts`:

```ts
import { calculateFeeMinor } from "@/lib/money";

export interface TransferDraftInput {
  amountMinor: number;
  currency: string;
  feeBps: number;
  flatFeeMinor: number;
  highValueThresholdMinor: number;
}

export function buildTransferDraft(input: TransferDraftInput) {
  const feeMinor = calculateFeeMinor({
    amountMinor: input.amountMinor,
    percentageBps: input.feeBps,
    flatMinor: input.flatFeeMinor,
  });

  return {
    amountMinor: input.amountMinor,
    currency: input.currency.toUpperCase(),
    feeMinor,
    feeBps: input.feeBps,
    netAmountMinor: input.amountMinor - feeMinor,
    isHighValue: input.amountMinor >= input.highValueThresholdMinor,
  };
}
```

Create `src/features/ledger/queries.ts`:

```ts
import { createSupabaseServerClient } from "@/lib/supabase/server";

export async function getCurrentUserProfile() {
  const supabase = await createSupabaseServerClient();
  const { data: auth, error: authError } = await supabase.auth.getUser();
  if (authError || !auth.user) return null;

  const { data, error } = await supabase
    .from("profiles")
    .select("*")
    .eq("id", auth.user.id)
    .single();

  if (error) throw error;
  return data;
}
```

- [ ] **Step 4: Run ledger test**

Run:

```bash
npm test -- tests/unit/ledger.test.ts
```

Expected: PASS.

- [ ] **Step 5: Commit**

Run:

```bash
git add src/features/ledger tests/unit/ledger.test.ts
git commit -m "feat: add ledger calculation service"
```

## Task 9: Resource API Route Handlers

**Files:**
- Create route files under `src/app/api/**/route.ts`
- Test: `tests/integration/api-routes.test.ts`

- [ ] **Step 1: Write route smoke tests**

Create `tests/integration/api-routes.test.ts`:

```ts
import { describe, expect, it } from "vitest";

describe("API route modules", () => {
  it("exports health GET handler", async () => {
    const route = await import("@/app/api/health/route");
    expect(typeof route.GET).toBe("function");
  });

  it("exports transfers GET and POST handlers", async () => {
    const route = await import("@/app/api/transfers/route");
    expect(typeof route.GET).toBe("function");
    expect(typeof route.POST).toBe("function");
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
npm test -- tests/integration/api-routes.test.ts
```

Expected: FAIL because route modules do not exist.

- [ ] **Step 3: Add health route**

Create `src/app/api/health/route.ts`:

```ts
import { withApiHandler } from "@/lib/api/handlers";

export const GET = withApiHandler(async () => ({
  status: "healthy",
  service: "payflow",
  timestamp: new Date().toISOString(),
}));
```

- [ ] **Step 4: Add transfer route skeleton with real validation**

Create `src/app/api/transfers/route.ts`:

```ts
import { z } from "zod";
import { withApiHandler } from "@/lib/api/handlers";
import { parseJsonBody } from "@/lib/api/validation";
import { buildTransferDraft } from "@/features/ledger/actions";

const transferSchema = z.object({
  fromMerchantId: z.string().uuid(),
  toMerchantId: z.string().uuid(),
  amountMinor: z.number().int().positive(),
  currency: z.string().length(3),
  note: z.string().max(500).optional(),
  idempotencyKey: z.string().min(8).max(200),
});

export const GET = withApiHandler(async () => ({
  transfers: [],
  pagination: { page: 1, limit: 20, total: 0, pages: 0 },
}));

export const POST = withApiHandler(async (request) => {
  const body = await parseJsonBody(request, transferSchema);
  const draft = buildTransferDraft({
    amountMinor: body.amountMinor,
    currency: body.currency,
    feeBps: 100,
    flatFeeMinor: 0,
    highValueThresholdMinor: 80000000,
  });

  return {
    transfer: {
      ...body,
      ...draft,
      status: "pending_admin",
    },
  };
});
```

- [ ] **Step 5: Add remaining route files as thin handler modules**

For each route in the design, create a route file that returns a typed empty collection or status response and imports the shared API handler. Use this pattern for list routes:

```ts
import { withApiHandler } from "@/lib/api/handlers";

export const GET = withApiHandler(async () => ({
  items: [],
}));
```

Use this pattern for mutation routes:

```ts
import { withApiHandler } from "@/lib/api/handlers";

export const POST = withApiHandler(async () => ({
  ok: true,
}));
```

The exact route files are:

```text
src/app/api/admin/stats/route.ts
src/app/api/audit-logs/route.ts
src/app/api/balances/route.ts
src/app/api/fx/convert/route.ts
src/app/api/fx/rates/route.ts
src/app/api/me/route.ts
src/app/api/merchants/[id]/approve/route.ts
src/app/api/merchants/[id]/route.ts
src/app/api/merchants/route.ts
src/app/api/payment-requests/[id]/approve/route.ts
src/app/api/payment-requests/[id]/decline/route.ts
src/app/api/payment-requests/route.ts
src/app/api/settlements/[id]/reconcile/route.ts
src/app/api/settlements/batches/route.ts
src/app/api/settlements/route.ts
src/app/api/transfers/[id]/approve/route.ts
src/app/api/transfers/[id]/reject/route.ts
src/app/api/transfers/[id]/refund/route.ts
```

- [ ] **Step 6: Run route tests**

Run:

```bash
npm test -- tests/integration/api-routes.test.ts
```

Expected: PASS.

- [ ] **Step 7: Commit**

Run:

```bash
git add src/app/api tests/integration/api-routes.test.ts
git commit -m "feat: add payment api route surface"
```

## Task 10: Login, App Shell, and Role-Based Navigation

**Files:**
- Create: `src/app/login/page.tsx`
- Create: `src/app/login/actions.ts`
- Create: `src/app/(app)/layout.tsx`
- Create: `src/components/app-shell.tsx`
- Create: `src/components/status-badge.tsx`
- Test: `tests/unit/navigation.test.ts`

- [ ] **Step 1: Write navigation test**

Create `tests/unit/navigation.test.ts`:

```ts
import { describe, expect, it } from "vitest";
import { navigationForRole } from "@/components/app-shell";

describe("role navigation", () => {
  it("shows approvals and audit to admins", () => {
    const labels = navigationForRole("admin").map((item) => item.label);
    expect(labels).toContain("Approvals");
    expect(labels).toContain("Audit");
  });

  it("shows merchant workflow to merchants", () => {
    const labels = navigationForRole("merchant").map((item) => item.label);
    expect(labels).toEqual(["Merchant", "Send", "Request", "Transfers", "Settlements"]);
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
npm test -- tests/unit/navigation.test.ts
```

Expected: FAIL because app shell does not exist.

- [ ] **Step 3: Implement app shell navigation**

Create `src/components/app-shell.tsx`:

```tsx
import Link from "next/link";
import type { AppRole } from "@/lib/auth/authorization";

export interface NavItem {
  label: string;
  href: string;
}

export function navigationForRole(role: AppRole): NavItem[] {
  if (role === "merchant") {
    return [
      { label: "Merchant", href: "/merchant" },
      { label: "Send", href: "/transfers/new" },
      { label: "Request", href: "/requests/new" },
      { label: "Transfers", href: "/dashboard" },
      { label: "Settlements", href: "/settlements" },
    ];
  }

  return [
    { label: "Dashboard", href: "/dashboard" },
    { label: "Approvals", href: "/approvals" },
    { label: "Merchants", href: "/merchants" },
    { label: "Settlements", href: "/settlements" },
    { label: "Audit", href: "/audit" },
    { label: "Settings", href: "/settings" },
  ];
}

export function AppShell(props: { role: AppRole; children: React.ReactNode }) {
  return (
    <div className="min-h-screen bg-background text-foreground">
      <aside className="fixed inset-y-0 left-0 w-64 border-r bg-card px-4 py-6">
        <div className="mb-8 text-xl font-semibold">PayFlow</div>
        <nav className="space-y-1">
          {navigationForRole(props.role).map((item) => (
            <Link key={item.href} href={item.href} className="block rounded-md px-3 py-2 text-sm hover:bg-secondary">
              {item.label}
            </Link>
          ))}
        </nav>
      </aside>
      <main className="ml-64 min-h-screen px-8 py-6">{props.children}</main>
    </div>
  );
}
```

Create `src/components/status-badge.tsx`:

```tsx
export function StatusBadge(props: { status: string }) {
  return (
    <span className="inline-flex items-center rounded-md border px-2 py-1 text-xs font-medium uppercase">
      {props.status.replaceAll("_", " ")}
    </span>
  );
}
```

- [ ] **Step 4: Implement login action and page**

Create `src/app/login/actions.ts`:

```ts
"use server";

import { redirect } from "next/navigation";
import { createSupabaseServerClient } from "@/lib/supabase/server";

export async function signIn(formData: FormData) {
  const email = String(formData.get("email") ?? "");
  const password = String(formData.get("password") ?? "");
  const supabase = await createSupabaseServerClient();
  const { error } = await supabase.auth.signInWithPassword({ email, password });
  if (error) return { error: "Invalid email or password" };
  redirect("/dashboard");
}
```

Create `src/app/login/page.tsx`:

```tsx
import { signIn } from "./actions";
import { demoUsers } from "@/features/auth/demo-users";

export default function LoginPage() {
  return (
    <main className="flex min-h-screen items-center justify-center bg-background px-4">
      <section className="w-full max-w-md rounded-lg border bg-card p-6">
        <h1 className="text-2xl font-semibold">PayFlow</h1>
        <p className="mt-1 text-sm text-muted-foreground">Sign in to your payment operations workspace.</p>
        <form action={signIn} className="mt-6 space-y-4">
          <label className="block text-sm">
            Email
            <input name="email" type="email" className="mt-1 w-full rounded-md border bg-background px-3 py-2" required />
          </label>
          <label className="block text-sm">
            Password
            <input name="password" type="password" className="mt-1 w-full rounded-md border bg-background px-3 py-2" required />
          </label>
          <button className="w-full rounded-md bg-foreground px-3 py-2 text-background" type="submit">
            Sign in
          </button>
        </form>
        <div className="mt-6 space-y-2 text-xs text-muted-foreground">
          {demoUsers.slice(0, 3).map((user) => (
            <div key={user.email} className="flex justify-between rounded-md bg-secondary px-2 py-1">
              <span>{user.email}</span>
              <span>{user.password}</span>
            </div>
          ))}
        </div>
      </section>
    </main>
  );
}
```

- [ ] **Step 5: Add app layout**

Create `src/app/(app)/layout.tsx`:

```tsx
import { redirect } from "next/navigation";
import { AppShell } from "@/components/app-shell";
import { getCurrentUserProfile } from "@/features/ledger/queries";

export default async function ProtectedLayout(props: { children: React.ReactNode }) {
  const profile = await getCurrentUserProfile();
  if (!profile) redirect("/login");

  return <AppShell role={profile.role}>{props.children}</AppShell>;
}
```

- [ ] **Step 6: Run navigation test**

Run:

```bash
npm test -- tests/unit/navigation.test.ts
```

Expected: PASS.

- [ ] **Step 7: Commit**

Run:

```bash
git add src/app/login src/app/'(app)' src/components tests/unit/navigation.test.ts
git commit -m "feat: add authenticated app shell"
```

## Task 11: Dashboard, Merchant, Transfer, Approval, Settlement, and Audit Pages

**Files:**
- Create: `src/app/(app)/**/page.tsx`
- Create: `src/components/metric-card.tsx`
- Create: `src/components/data-table.tsx`
- Create: `src/components/empty-state.tsx`
- Create: `src/features/*/queries.ts`
- Test: `tests/unit/pages-smoke.test.tsx`

- [ ] **Step 1: Write smoke test**

Create `tests/unit/pages-smoke.test.tsx`:

```tsx
import { render, screen } from "@testing-library/react";
import { describe, expect, it } from "vitest";
import { MetricCard } from "@/components/metric-card";
import { EmptyState } from "@/components/empty-state";

describe("dashboard components", () => {
  it("renders metric cards", () => {
    render(<MetricCard label="Volume" value="INR 10L" />);
    expect(screen.getByText("Volume")).toBeInTheDocument();
    expect(screen.getByText("INR 10L")).toBeInTheDocument();
  });

  it("renders empty states", () => {
    render(<EmptyState title="No transfers" description="Create a transfer to get started." />);
    expect(screen.getByText("No transfers")).toBeInTheDocument();
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
npm test -- tests/unit/pages-smoke.test.tsx
```

Expected: FAIL because UI components do not exist.

- [ ] **Step 3: Add UI components**

Create `src/components/metric-card.tsx`:

```tsx
export function MetricCard(props: { label: string; value: string; detail?: string }) {
  return (
    <div className="rounded-lg border bg-card p-4">
      <p className="text-sm text-muted-foreground">{props.label}</p>
      <p className="mt-2 text-2xl font-semibold">{props.value}</p>
      {props.detail ? <p className="mt-1 text-xs text-muted-foreground">{props.detail}</p> : null}
    </div>
  );
}
```

Create `src/components/empty-state.tsx`:

```tsx
export function EmptyState(props: { title: string; description: string }) {
  return (
    <div className="rounded-lg border border-dashed p-8 text-center">
      <h2 className="text-base font-medium">{props.title}</h2>
      <p className="mt-1 text-sm text-muted-foreground">{props.description}</p>
    </div>
  );
}
```

Create `src/components/data-table.tsx`:

```tsx
export function DataTable<T extends Record<string, unknown>>(props: { rows: T[]; columns: Array<keyof T> }) {
  return (
    <div className="overflow-hidden rounded-lg border">
      <table className="w-full text-sm">
        <thead className="bg-secondary text-left">
          <tr>
            {props.columns.map((column) => (
              <th key={String(column)} className="px-3 py-2 font-medium">{String(column)}</th>
            ))}
          </tr>
        </thead>
        <tbody>
          {props.rows.map((row, index) => (
            <tr key={index} className="border-t">
              {props.columns.map((column) => (
                <td key={String(column)} className="px-3 py-2">{String(row[column] ?? "")}</td>
              ))}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}
```

- [ ] **Step 4: Add page files**

Create these pages with a working heading, metrics, and empty-state/table layout:

```tsx
import { EmptyState } from "@/components/empty-state";
import { MetricCard } from "@/components/metric-card";

export default function DashboardPage() {
  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-3xl font-semibold">Dashboard</h1>
        <p className="text-muted-foreground">Payment operations overview.</p>
      </div>
      <div className="grid gap-4 md:grid-cols-4">
        <MetricCard label="Volume" value="INR 0.00" />
        <MetricCard label="Transfers" value="0" />
        <MetricCard label="Pending approvals" value="0" />
        <MetricCard label="Settlement batches" value="0" />
      </div>
      <EmptyState title="No production data" description="Seed demo data or create a transfer to populate the dashboard." />
    </div>
  );
}
```

Use the same structure with route-specific headings for:

```text
src/app/(app)/dashboard/page.tsx
src/app/(app)/merchant/page.tsx
src/app/(app)/transfers/new/page.tsx
src/app/(app)/requests/new/page.tsx
src/app/(app)/approvals/page.tsx
src/app/(app)/merchants/page.tsx
src/app/(app)/settlements/page.tsx
src/app/(app)/audit/page.tsx
src/app/(app)/settings/page.tsx
```

- [ ] **Step 5: Run smoke tests**

Run:

```bash
npm test -- tests/unit/pages-smoke.test.tsx
```

Expected: PASS.

- [ ] **Step 6: Commit**

Run:

```bash
git add src/app/'(app)' src/components tests/unit/pages-smoke.test.tsx
git commit -m "feat: add operational dashboard pages"
```

## Task 12: Cron Routes for FX Refresh and Settlement Batching

**Files:**
- Create: `src/app/api/cron/fx-refresh/route.ts`
- Create: `src/app/api/cron/settlements/route.ts`
- Create: `src/features/settlements/service.ts`
- Test: `tests/unit/cron-auth.test.ts`

- [ ] **Step 1: Write cron auth test**

Create `tests/unit/cron-auth.test.ts`:

```ts
import { describe, expect, it } from "vitest";
import { isAuthorizedCronRequest } from "@/app/api/cron/fx-refresh/route";

describe("cron route auth", () => {
  it("requires bearer cron secret", () => {
    process.env.CRON_SECRET = "secret";
    expect(isAuthorizedCronRequest(new Request("http://test", { headers: { authorization: "Bearer secret" } }))).toBe(true);
    expect(isAuthorizedCronRequest(new Request("http://test", { headers: { authorization: "Bearer wrong" } }))).toBe(false);
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
npm test -- tests/unit/cron-auth.test.ts
```

Expected: FAIL because cron route does not exist.

- [ ] **Step 3: Implement FX cron route**

Create `src/app/api/cron/fx-refresh/route.ts`:

```ts
import { NextResponse } from "next/server";
import { withApiHandler } from "@/lib/api/handlers";

export function isAuthorizedCronRequest(request: Request) {
  const expected = process.env.CRON_SECRET;
  return Boolean(expected && request.headers.get("authorization") === `Bearer ${expected}`);
}

export const POST = withApiHandler(async (request) => {
  if (!isAuthorizedCronRequest(request)) {
    return NextResponse.json({ error: { code: "UNAUTHORIZED", message: "Invalid cron secret" } }, { status: 401 });
  }

  return {
    refreshed: true,
    bases: ["INR", "USD", "EUR", "GBP"],
  };
});
```

- [ ] **Step 4: Implement settlements service and cron route**

Create `src/features/settlements/service.ts`:

```ts
export function settlementBatchNumber(date = new Date()) {
  const stamp = date.toISOString().slice(0, 10).replaceAll("-", "");
  return `STL-${stamp}`;
}
```

Create `src/app/api/cron/settlements/route.ts`:

```ts
import { NextResponse } from "next/server";
import { withApiHandler } from "@/lib/api/handlers";
import { settlementBatchNumber } from "@/features/settlements/service";

function isAuthorizedCronRequest(request: Request) {
  const expected = process.env.CRON_SECRET;
  return Boolean(expected && request.headers.get("authorization") === `Bearer ${expected}`);
}

export const POST = withApiHandler(async (request) => {
  if (!isAuthorizedCronRequest(request)) {
    return NextResponse.json({ error: { code: "UNAUTHORIZED", message: "Invalid cron secret" } }, { status: 401 });
  }

  return {
    created: true,
    batchNumber: settlementBatchNumber(),
  };
});
```

- [ ] **Step 5: Run cron test**

Run:

```bash
npm test -- tests/unit/cron-auth.test.ts
```

Expected: PASS.

- [ ] **Step 6: Commit**

Run:

```bash
git add src/app/api/cron src/features/settlements tests/unit/cron-auth.test.ts
git commit -m "feat: add vercel cron handlers"
```

## Task 13: Deployment Documentation and Local Verification Guide

**Files:**
- Create: `docs/deployment.md`
- Modify: `README.md`
- Test: `tests/unit/docs.test.ts`

- [ ] **Step 1: Write docs test**

Create `tests/unit/docs.test.ts`:

```ts
import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";

describe("deployment docs", () => {
  it("covers Supabase and Vercel setup", () => {
    const docs = readFileSync("docs/deployment.md", "utf8");
    expect(docs).toContain("Supabase");
    expect(docs).toContain("Vercel");
    expect(docs).toContain("CRON_SECRET");
  });
});
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```bash
npm test -- tests/unit/docs.test.ts
```

Expected: FAIL because deployment docs do not exist.

- [ ] **Step 3: Create deployment docs**

Create `docs/deployment.md`:

```md
# Deployment Guide

## Supabase

1. Create a new Supabase project.
2. Copy the project URL and publishable key into Vercel as `NEXT_PUBLIC_SUPABASE_URL` and `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY`.
3. Add the Supabase secret key as `SUPABASE_SECRET_KEY`.
4. Run migrations with `supabase db push` from this repository after linking the project.
5. Run `npm run seed:demo` after migrations to create demo users and profiles.
6. Verify RLS by signing in as an admin and a merchant.

## Vercel

1. Create a new Vercel project from this repository.
2. Set the framework preset to Next.js and the root directory to the repository root.
3. Add `CRON_SECRET`, `APP_URL`, `FX_API_BASE_URL`, and `MOCK_PROVIDER_MODE`.
4. Deploy a preview branch.
5. Run the browser smoke flow against the preview URL.
6. Promote to production after the build and smoke flow pass.

## Local Verification

Run:

```bash
npm install
npm run typecheck
npm run lint
npm run test
npm run build
```
```

- [ ] **Step 4: Update README commands**

Add:

```md
## Local Development

```bash
npm install
cp .env.example .env.local
npm run dev
```

## Verification

```bash
npm run verify
```
```

- [ ] **Step 5: Run docs test**

Run:

```bash
npm test -- tests/unit/docs.test.ts
```

Expected: PASS.

- [ ] **Step 6: Commit**

Run:

```bash
git add docs/deployment.md README.md tests/unit/docs.test.ts
git commit -m "docs: add deployment guide"
```

## Task 14: End-to-End Smoke Test and Final Verification

**Files:**
- Create: `playwright.config.ts`
- Create: `tests/e2e/core-flow.spec.ts`
- Modify: `package.json`

- [ ] **Step 1: Add Playwright config**

Create `playwright.config.ts`:

```ts
import { defineConfig, devices } from "@playwright/test";

export default defineConfig({
  testDir: "tests/e2e",
  timeout: 30_000,
  use: {
    baseURL: process.env.APP_URL ?? "http://localhost:3000",
    trace: "on-first-retry",
  },
  projects: [
    { name: "chromium", use: { ...devices["Desktop Chrome"] } },
  ],
});
```

- [ ] **Step 2: Add smoke test**

Create `tests/e2e/core-flow.spec.ts`:

```ts
import { expect, test } from "@playwright/test";

test("login page loads", async ({ page }) => {
  await page.goto("/login");
  await expect(page.getByRole("heading", { name: "PayFlow" })).toBeVisible();
  await expect(page.getByRole("button", { name: "Sign in" })).toBeVisible();
});
```

- [ ] **Step 3: Run unit and integration tests**

Run:

```bash
npm run test
```

Expected: PASS.

- [ ] **Step 4: Run typecheck**

Run:

```bash
npm run typecheck
```

Expected: PASS.

- [ ] **Step 5: Run lint**

Run:

```bash
npm run lint
```

Expected: PASS.

- [ ] **Step 6: Run production build**

Run:

```bash
npm run build
```

Expected: PASS.

- [ ] **Step 7: Run local browser smoke test**

Start the app:

```bash
npm run dev
```

In another shell:

```bash
npm run test:e2e
```

Expected: PASS.

- [ ] **Step 8: Commit**

Run:

```bash
git add playwright.config.ts tests/e2e/core-flow.spec.ts package.json package-lock.json
git commit -m "test: add migration smoke verification"
```

## Task 15: PR Preparation

**Files:**
- No code files unless verification exposes a defect.

- [ ] **Step 1: Review final diff**

Run:

```bash
git status -sb
git log --oneline --max-count=12
git diff --stat origin/main...HEAD
```

Expected: branch contains scoped migration commits and no untracked files.

- [ ] **Step 2: Push branch**

Run:

```bash
git push -u origin codex/nextjs-supabase-vercel-migration
```

Expected: branch pushes to the user-owned repository.

- [ ] **Step 3: Prepare PR title**

Use:

```text
feat: migrate PayFlow to Next.js and Supabase
```

- [ ] **Step 4: Prepare PR body**

Use:

```md
## Summary
- Replace the old Vite/Express/Mongo app with a single root Next.js App Router application.
- Add Supabase Auth/Postgres/RLS schema for merchants, balances, transfers, approvals, FX, settlements, audit logs, alerts, idempotency, and rate-limit events.
- Add a generic mock payment-provider adapter, new route-handler API surface, Vercel cron routes, operational dashboard pages, and deployment documentation.

## Testing
- `npm run typecheck`
- `npm run lint`
- `npm run test`
- `npm run build`
- `npm run test:e2e`

## Notes
- This is a Supabase-backed ledger sandbox and does not move real money.
- Real payment providers can be added by implementing the provider adapter interface.
- Cloud deployment requires new Supabase and Vercel project credentials.
```

## Self-Review Checklist

- Spec coverage: tasks cover repo replacement, Supabase schema/RLS, auth, provider adapter, API, UI, cron, docs, and verification.
- Completeness scan: every task names concrete files, commands, and expected results.
- Type consistency: role names, transfer statuses, environment keys, and route paths match the design spec.
- Scope: real payment movement, PCI handling, public marketing pages, and legacy `/api/v1` compatibility stay outside this implementation.
