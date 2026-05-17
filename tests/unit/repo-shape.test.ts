import { existsSync } from "node:fs";
import { join } from "node:path";
import { describe, expect, it } from "vitest";

const root = process.cwd();

describe("repository shape", () => {
  it("uses a single root Next.js app", () => {
    const requiredFiles = [
      "package.json",
      "package-lock.json",
      "next.config.ts",
      "tsconfig.json",
      "eslint.config.mjs",
      "postcss.config.mjs",
      "vitest.config.ts",
      "next-env.d.ts",
      ".gitignore",
      join("src", "app", "layout.tsx"),
      join("src", "app", "page.tsx"),
      join("src", "app", "globals.css"),
      join("src", "test", "setup.ts"),
      join("tests", "unit", "repo-shape.test.ts"),
    ];

    const legacyPaths = [
      "backend",
      "frontend",
      "screenshots",
      "docker-compose.yml",
    ];

    for (const file of requiredFiles) {
      expect(existsSync(join(root, file)), `${file} should exist`).toBe(true);
    }

    for (const legacyPath of legacyPaths) {
      expect(existsSync(join(root, legacyPath)), `${legacyPath} should be gone`).toBe(false);
    }
  });
});
