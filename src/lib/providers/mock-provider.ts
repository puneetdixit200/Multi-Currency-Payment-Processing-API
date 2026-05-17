import type {
  CreateIntentInput,
  NormalizedProviderEvent,
  PaymentProvider,
  ProviderIntent,
  RefundInput,
} from "./types";

export class MockPaymentProvider implements PaymentProvider {
  async createIntent(input: CreateIntentInput): Promise<ProviderIntent> {
    return {
      provider: "mock",
      providerIntentId: `mock_${input.transferId}_${input.idempotencyKey}`,
      status: "authorized",
      payload: { ...input },
    };
  }

  async capture(providerIntentId: string): Promise<ProviderIntent> {
    return {
      provider: "mock",
      providerIntentId,
      status: "captured",
      payload: { capturedAt: new Date(0).toISOString() },
    };
  }

  async refund(input: RefundInput): Promise<ProviderIntent> {
    return {
      provider: "mock",
      providerIntentId: `mock_refund_${input.transferId}`,
      status: "refunded",
      payload: { ...input },
    };
  }

  async normalizeWebhook(
    payload: unknown,
    headers: Headers,
  ): Promise<NormalizedProviderEvent> {
    return {
      provider: "mock",
      eventId: headers.get("x-mock-event-id") ?? "mock-event",
      eventType: "mock.event",
      payload:
        typeof payload === "object" && payload !== null
          ? (payload as Record<string, unknown>)
          : { payload },
    };
  }
}
