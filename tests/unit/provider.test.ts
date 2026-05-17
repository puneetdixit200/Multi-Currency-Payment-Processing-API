import { describe, expect, it } from "vitest";

import { MockPaymentProvider } from "@/lib/providers/mock-provider";

describe("mock provider", () => {
  it("creates deterministic provider intents", async () => {
    const provider = new MockPaymentProvider();
    const intent = await provider.createIntent({
      transferId: "transfer-1",
      amountMinor: 5000,
      currency: "INR",
      idempotencyKey: "idem-1",
    });

    expect(intent.provider).toBe("mock");
    expect(intent.status).toBe("authorized");
    expect(intent.providerIntentId).toContain("mock_transfer-1");
  });
});
