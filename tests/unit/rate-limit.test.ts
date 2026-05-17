import { describe, expect, it } from "vitest";

import { summarizeRateLimit } from "@/lib/rate-limit";

describe("rate limit helpers", () => {
  it("summarizes active events in the configured window", () => {
    expect(summarizeRateLimit([0, 40_000, 59_000], 60_000, 60_000, 2)).toEqual({
      currentCount: 2,
      maxAllowed: 2,
      remaining: 0,
      resetInSeconds: 40,
    });
  });
});
