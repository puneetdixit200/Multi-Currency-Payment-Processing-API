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
