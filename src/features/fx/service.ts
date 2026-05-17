export function convertMinorWithRate(input: { amountMinor: number; rate: string }) {
  const rate = Number(input.rate);

  if (!Number.isFinite(rate) || rate <= 0) {
    throw new Error("INVALID_RATE");
  }

  return Math.round(input.amountMinor * rate);
}
