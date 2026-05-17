# Next.js, Supabase, and Vercel Migration Design

## Summary

Migrate PayFlow from a split Vite React frontend plus Express/MongoDB backend into a single root Next.js application deployed on Vercel, with Supabase as the backend platform. The new app will be a full product surface: authenticated dashboard, merchants, transfers, approvals, FX rates, settlements, audit logs, and a new API design.

The first production target is a Supabase-backed internal ledger and payment workflow sandbox. It will not move real money in this phase. Payment provider integration will sit behind a generic adapter interface so Stripe, Razorpay, PayPal, or another provider can be added later without rewriting the ledger, approval, audit, or UI layers.

## Approved Decisions

- Build a hybrid payment platform: real ledger and workflow now, provider adapter later.
- Use Supabase Auth as the source of truth for user identity.
- Store roles and authorization state in database/profile records and Supabase app metadata, not user-editable metadata.
- Use a generic provider adapter interface, with a mock adapter as the first implementation.
- Replace the repo with a single root Next.js app rather than a monorepo or legacy folder.
- Create a new API design instead of preserving the old `/api/v1` Express contract.
- Deliver the full app first: dashboard, API, Supabase schema, auth, payments, approvals, settlements, FX, and audit logs.
- Treat Supabase and Vercel as greenfield projects. The repo will include env contracts, migrations, seed data, and deployment docs; actual cloud linking requires credentials/project creation later.

## Current Project Context

The existing project has:

- `frontend/`: Vite React app with React Router, Tailwind, Recharts, Three.js, and demo localStorage auth.
- `frontend/src/stores/transfersStore.js`: in-memory transfer ledger for balances, approvals, fee rules, rate limits, alerts, error logs, and settlement batches.
- `backend/`: Express API with Mongoose models for users, merchants, payments, exchange rates, settlements, audit logs, and sync logs.
- MongoDB persistence and Node cron workers for FX refresh and settlement batching.
- Docker Compose for MongoDB, Express, and Nginx/Vite deployment.
- Committed `node_modules`, which should be removed in the migration.

The migration should preserve the business capabilities, not the old implementation shape.

## Target Architecture

The repository root becomes the Next.js app:

- `src/app`: App Router pages and route handlers.
- `src/components`: shared UI components.
- `src/features`: domain features such as auth, merchants, payments, transfers, settlements, FX, audit, and admin.
- `src/lib/supabase`: Supabase browser/server/admin clients, created lazily.
- `src/lib/ledger`: server-side ledger operations.
- `src/lib/providers`: generic payment provider interface and mock provider.
- `src/lib/rate-limit`: request and payment velocity guards.
- `supabase/migrations`: SQL schema, RLS policies, functions, triggers, and seed helpers.
- `supabase/seed.sql`: local/demo seed data.
- `docs/deployment.md`: Supabase and Vercel setup instructions.

Vercel hosts the Next.js application. Supabase hosts Auth, Postgres, and Row Level Security. Scheduled work uses Vercel Cron route handlers or Supabase scheduled functions, with route-handler cron preferred for this phase because it keeps operational code in the app repository.

## Data Model

Use Postgres tables with UUID primary keys and explicit timestamps:

- `profiles`: one row per Supabase auth user; role, display name, status, merchant link.
- `merchants`: business profile, onboarding status, default currency, supported currencies, auto-approval flag, risk score, fee configuration.
- `merchant_balances`: per-merchant, per-currency ledger balances.
- `transfers`: merchant-to-merchant payment or request records.
- `transfer_events`: append-only lifecycle events for created, requested, merchant-approved, admin-approved, completed, rejected, failed, refunded, and settled.
- `payment_intents`: provider-facing state for future real payment orchestration.
- `provider_events`: raw normalized webhook/provider events for future integrations.
- `exchange_rates`: active and historical FX rates.
- `fee_rules`: platform and merchant-specific fee rules by currency.
- `settlement_batches`: settlement batch headers.
- `settlement_items`: transfer membership inside a settlement batch.
- `audit_logs`: append-only compliance and security logs.
- `alerts`: high-value transfer alerts and operational warnings.
- `idempotency_keys`: request keys and response fingerprints for duplicate prevention.
- `rate_limit_events`: payment velocity history used by guards.

Money amounts are stored in integer minor units with currency codes, not floats. FX rates are stored as numeric values with enough precision for conversion, and converted amounts are rounded explicitly in server-side code.

## Authorization and RLS

Supabase Auth handles sign-in, session cookies, and token refresh. The app uses `@supabase/ssr` for server/client session handling.

Roles:

- `admin`: full platform administration.
- `manager`: merchant review, payment review, refunds, settlements, and reporting.
- `merchant`: own merchant dashboard, own transfers, own payment requests, own settlements.

RLS policies enforce ownership and role access:

- Merchants can select their own merchant, balances, transfers, settlement items, and relevant audit entries.
- Admins and managers can view operational data needed for dashboards and approvals.
- Mutations that affect money movement use server-side route handlers or server actions with service-role access, not client direct writes.
- Client-side Supabase access remains read-limited and RLS-protected.

Security rules:

- Never expose the Supabase service role key to client code.
- Prefer Supabase publishable and secret keys for new projects; legacy anon/service-role keys may be documented only as compatibility notes.
- Migrations must explicitly grant only the intended Data API access alongside RLS policies, because new Supabase projects no longer guarantee automatic table exposure.
- Do not authorize from user-editable metadata.
- Keep privileged SQL functions outside exposed schemas where possible.
- Audit log records are append-only; no update/delete API is provided.

## Payment and Ledger Flow

The main payment flow:

1. Merchant creates a transfer or payment request.
2. Server validates auth, merchant status, supported currencies, balance, fee rule, amount limits, velocity limits, and idempotency key.
3. Server resolves FX if source and target currencies differ.
4. Server creates a transfer and ledger event in one database transaction.
5. If merchant auto-approval applies and risk checks pass, the transfer can move to completed; otherwise it waits for admin approval.
6. Admin or manager approves/rejects pending transfers.
7. Completion updates balances using database transaction logic and writes audit events.
8. High-value transfers create alerts.
9. Settlement batching groups completed unsettled transfers.

The mock provider adapter returns deterministic provider references and status transitions. Future real adapters implement the same interface:

- `createIntent(input)`
- `capture(intentId)`
- `refund(input)`
- `normalizeWebhook(payload, headers)`

The ledger remains the source of truth even after real providers are added.

## API Design

Create a new route-handler API under `/api` with resource-oriented endpoints:

- `POST /api/auth/logout`
- `GET /api/me`
- `GET /api/merchants`
- `GET /api/merchants/:id`
- `PATCH /api/merchants/:id`
- `POST /api/merchants/:id/approve`
- `GET /api/balances`
- `GET /api/transfers`
- `POST /api/transfers`
- `POST /api/transfers/:id/approve`
- `POST /api/transfers/:id/reject`
- `POST /api/transfers/:id/refund`
- `GET /api/payment-requests`
- `POST /api/payment-requests`
- `POST /api/payment-requests/:id/approve`
- `POST /api/payment-requests/:id/decline`
- `GET /api/fx/rates`
- `POST /api/fx/convert`
- `POST /api/admin/fx/refresh`
- `GET /api/settlements`
- `POST /api/settlements/batches`
- `POST /api/settlements/:id/reconcile`
- `GET /api/audit-logs`
- `GET /api/admin/stats`
- `GET /api/health`
- `POST /api/cron/fx-refresh`
- `POST /api/cron/settlements`

Route handlers validate input with Zod and return consistent error envelopes:

```json
{
  "error": {
    "code": "INSUFFICIENT_BALANCE",
    "message": "Merchant balance is too low for this transfer.",
    "correlationId": "..."
  }
}
```

## UI Design

The first screen after login is the working dashboard, not a marketing page.

Core routes:

- `/login`: Supabase Auth login with demo credential hints.
- `/dashboard`: admin/manager overview with volume, fees, pending approvals, alerts, and FX status.
- `/merchant`: merchant dashboard with balance, sent/received transfers, requests, and rate limit status.
- `/transfers/new`: send money workflow.
- `/requests/new`: request money workflow.
- `/approvals`: admin approval queue with high-value flags.
- `/merchants`: merchant directory and configuration.
- `/settlements`: settlement batches and reconciliation state.
- `/audit`: audit trail with filters.
- `/settings`: profile and admin configuration.

The UI should be operational and dense enough for repeated use: tables, filters, forms, status badges, clear empty states, loading states, and error states. The existing dark fintech look can inspire the theme, but the implementation should use Next.js, TypeScript, Tailwind, and reusable components instead of the current Vite files.

## Background Jobs

FX refresh:

- Vercel Cron calls `/api/cron/fx-refresh`.
- The handler fetches rates, stores active and historical rates, marks old rates expired, and writes audit logs.
- Manual admin refresh calls the same service.

Settlement batching:

- Vercel Cron calls `/api/cron/settlements`.
- The handler groups completed unsettled transfers by merchant/currency and creates settlement batches.
- Reconciliation remains an explicit admin action.

Both cron endpoints require a shared `CRON_SECRET` header or equivalent Vercel protection.

## Environment Contract

Required environment variables:

- `NEXT_PUBLIC_SUPABASE_URL`
- `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY`
- `SUPABASE_SECRET_KEY`
- `SUPABASE_JWT_SECRET` if needed by server verification utilities
- `CRON_SECRET`
- `APP_URL`
- `FX_API_BASE_URL`
- `MOCK_PROVIDER_MODE=true`

Local-only examples go in `.env.example`. Secrets are never committed.

## Deployment

Vercel:

- Framework: Next.js.
- Root directory: repository root.
- Build command: `npm run build`.
- Install command: `npm install`.
- Environment variables configured in Vercel dashboard or via CLI.
- Cron routes configured in `vercel.json`.

Supabase:

- Create a new Supabase project.
- Run migrations.
- Seed demo accounts and merchant data.
- Configure email/password auth for demo use.
- Verify RLS policies with admin, manager, and merchant sessions.

The repository should include setup docs but not attempt cloud provisioning without credentials.

## Testing and Quality Gates

Expected checks:

- TypeScript typecheck.
- ESLint.
- Next.js production build.
- Unit tests for ledger math, fee calculation, FX conversion, idempotency, and provider adapter behavior.
- Integration tests for route handlers with mocked Supabase or local Supabase.
- RLS policy tests or SQL assertions for merchant isolation.
- Basic browser verification for login, admin dashboard, merchant dashboard, transfer creation, approval, and settlement creation.

The implementation should avoid claiming production readiness until these checks pass locally.

## Migration Steps

1. Remove old Vite/Express/Mongo/Docker structure from the root app surface.
2. Scaffold a root Next.js TypeScript App Router project.
3. Add Supabase SSR clients and auth wiring.
4. Add Supabase migrations, RLS policies, and seed data.
5. Implement domain services for ledger, FX, fees, idempotency, approvals, settlements, audit, and alerts.
6. Implement the generic provider interface and mock provider.
7. Build route-handler APIs.
8. Build dashboard UI routes and reusable components.
9. Add tests and verification scripts.
10. Add Vercel and Supabase deployment documentation.
11. Run local verification and prepare the deployment handoff.

## Out of Scope for First Implementation

- Real card, bank, UPI, or wallet money movement.
- PCI card data handling.
- KYC document upload and review beyond reserved database fields.
- Multi-tenant organization billing.
- Public marketing site.
- Legacy `/api/v1` compatibility.
- Keeping the old Express backend or Vite frontend.

## Open Operational Inputs Needed Later

These are not blockers for implementation, but are needed before real production deployment:

- Supabase project URL and keys.
- Vercel account/project link.
- Production domain.
- Preferred real payment provider.
- Legal/compliance requirements for the target market.
- Email sender configuration if production auth emails are required.
