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
