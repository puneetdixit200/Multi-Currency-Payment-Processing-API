export interface CreateIntentInput {
  transferId: string;
  amountMinor: number;
  currency: string;
  idempotencyKey: string;
}

export interface ProviderIntent {
  provider: string;
  providerIntentId: string;
  status: "authorized" | "captured" | "refunded" | "failed";
  payload: Record<string, unknown>;
}

export interface RefundInput {
  transferId: string;
  amountMinor: number;
  currency: string;
  reason: string;
}

export interface NormalizedProviderEvent {
  provider: string;
  eventId: string;
  eventType: string;
  payload: Record<string, unknown>;
}

export interface PaymentProvider {
  createIntent(input: CreateIntentInput): Promise<ProviderIntent>;
  capture(providerIntentId: string): Promise<ProviderIntent>;
  refund(input: RefundInput): Promise<ProviderIntent>;
  normalizeWebhook(
    payload: unknown,
    headers: Headers,
  ): Promise<NormalizedProviderEvent>;
}
