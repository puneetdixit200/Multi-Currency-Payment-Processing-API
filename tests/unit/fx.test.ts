import { describe, expect, it } from "vitest";

import { convertMinorWithRate } from "@/features/fx/service";

describe("fx conversion", () => {
  it("converts and rounds minor units", () => {
    expect(convertMinorWithRate({ amountMinor: 10000, rate: "0.5" })).toBe(5000);
    expect(convertMinorWithRate({ amountMinor: 999, rate: "1.3333" })).toBe(1332);
  });
});
