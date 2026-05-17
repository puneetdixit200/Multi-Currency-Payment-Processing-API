import { readFileSync } from "node:fs";
import { join } from "node:path";
import { describe, expect, it } from "vitest";

const root = process.cwd();

function parseEnvExample(contents: string) {
  return new Map(
    contents
      .split(/\r?\n/)
      .map((line) => line.trim())
      .filter((line) => line.length > 0 && !line.startsWith("#"))
      .map((line) => {
        const separator = line.indexOf("=");
        return [line.slice(0, separator), line.slice(separator + 1)] as const;
      }),
  );
}

describe("deployment environment contract", () => {
  it("documents required environment variables", () => {
    const env = parseEnvExample(readFileSync(join(root, ".env.example"), "utf8"));

    expect(Object.fromEntries(env)).toEqual({
      NEXT_PUBLIC_SUPABASE_URL: "http://127.0.0.1:54321",
      NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY: "replace-with-publishable-key",
      SUPABASE_SECRET_KEY: "replace-with-secret-key",
      SUPABASE_JWT_SECRET: "replace-with-jwt-secret-if-used",
      CRON_SECRET: "replace-with-random-32-byte-secret",
      APP_URL: "http://localhost:3000",
      FX_API_BASE_URL: "https://cdn.jsdelivr.net/npm/@fawazahmed0/currency-api",
      MOCK_PROVIDER_MODE: "true",
    });
  });

  it("configures the Vercel cron routes", () => {
    const vercelConfig = JSON.parse(readFileSync(join(root, "vercel.json"), "utf8"));

    expect(vercelConfig.crons).toEqual([
      {
        path: "/api/cron/fx-refresh",
        schedule: "0 * * * *",
      },
      {
        path: "/api/cron/settlements",
        schedule: "0 2 * * *",
      },
    ]);
  });
});
