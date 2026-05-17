import { describe, expect, it, vi } from "vitest";

vi.mock("server-only", () => ({}));

import * as browser from "@/lib/supabase/browser";
import * as server from "@/lib/supabase/server";

describe("Supabase helper exports", () => {
  it("exposes the Task 4 client factory names", async () => {
    const admin = await import("@/lib/supabase/admin");

    expect(typeof browser.createSupabaseBrowserClient).toBe("function");
    expect(typeof server.createSupabaseServerClient).toBe("function");
    expect(typeof admin.getSupabaseAdminClient).toBe("function");
  });
});
