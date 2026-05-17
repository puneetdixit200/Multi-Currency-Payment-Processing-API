import { describe, expect, it } from "vitest";

import * as admin from "@/lib/supabase/admin";
import * as browser from "@/lib/supabase/browser";
import * as server from "@/lib/supabase/server";

describe("Supabase helper exports", () => {
  it("exposes the Task 4 client factory names", () => {
    expect(typeof browser.createSupabaseBrowserClient).toBe("function");
    expect(typeof server.createSupabaseServerClient).toBe("function");
    expect(typeof admin.getSupabaseAdminClient).toBe("function");
  });
});
