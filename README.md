# Multi-Currency Payment Processing

This repository is being migrated to a single root Next.js application backed by Supabase and intended for Vercel deployment.

The previous multi-app structure has been removed from the active app shape. Current development should happen from the repository root.

## Runtime

- Node.js `>=20.19.0`
- npm

The Node requirement matches the Next.js 16 baseline used by this project.

## Stack

- Next.js App Router
- React
- TypeScript
- Tailwind CSS
- Supabase client packages
- Vitest for unit tests
- Playwright for e2e smoke tests

## Getting Started

Install dependencies:

```bash
npm install
```

Start the development server:

```bash
npm run dev
```

Open http://localhost:3000.

## Scripts

```bash
npm run dev        # Start Next.js locally
npm run build      # Build the app
npm run start      # Start a production build
npm run lint       # Run ESLint
npm run typecheck  # Run TypeScript checks
npm run test       # Run Vitest unit tests
npm run test:e2e   # Run Playwright e2e tests
npm run verify     # Typecheck, lint, unit test, and build
```

## Project Shape

- `src/app/` contains the root Next.js App Router entry points.
- `src/test/setup.ts` configures unit test setup.
- `tests/unit/` contains Vitest tests.
- `tests/e2e/` contains Playwright tests.

Supabase schema, authentication, and payment workflows will be added in later migration tasks.
