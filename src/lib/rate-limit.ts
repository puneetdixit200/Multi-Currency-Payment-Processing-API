export interface RateLimitState {
  currentCount: number;
  maxAllowed: number;
  remaining: number;
  resetInSeconds: number;
}

export function summarizeRateLimit(
  timestamps: number[],
  now: number,
  windowMs = 60_000,
  maxAllowed = 10,
): RateLimitState {
  const active = timestamps
    .filter((timestamp) => now - timestamp < windowMs)
    .sort((a, b) => a - b);

  return {
    currentCount: active.length,
    maxAllowed,
    remaining: Math.max(0, maxAllowed - active.length),
    resetInSeconds:
      active.length === 0
        ? 0
        : Math.max(0, Math.ceil((active[0] + windowMs - now) / 1000)),
  };
}
