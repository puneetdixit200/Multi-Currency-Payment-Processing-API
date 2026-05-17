const zeroDecimalCurrencies = new Set(["JPY", "KRW"]);

export function currencyScale(currency: string) {
  return zeroDecimalCurrencies.has(currency.toUpperCase()) ? 1 : 100;
}

export function parseMoneyToMinor(value: string, currency: string) {
  const scale = currencyScale(currency);
  const parsed = Number(value);

  if (!Number.isFinite(parsed) || parsed < 0) {
    throw new Error("INVALID_AMOUNT");
  }

  return Math.round(parsed * scale);
}

export function calculateFeeMinor(input: {
  amountMinor: number;
  percentageBps: number;
  flatMinor: number;
}) {
  return Math.round((input.amountMinor * input.percentageBps) / 10_000) + input.flatMinor;
}

export function formatMoney(amountMinor: number, currency: string) {
  const scale = currencyScale(currency);
  const value = new Intl.NumberFormat("en-IN", {
    maximumFractionDigits: scale === 1 ? 0 : 2,
    minimumFractionDigits: scale === 1 ? 0 : 2,
  }).format(amountMinor / scale);

  return `${currency.toUpperCase()} ${value}`;
}
