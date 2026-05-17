export type AppRole = "admin" | "merchant" | "support";

export type SessionProfile = {
  id: string;
  role: AppRole;
  merchant_id: string | null;
};

export function canAccessAdmin(profile: SessionProfile | null | undefined) {
  return profile?.role === "admin";
}

export function canAccessMerchant(
  profile: SessionProfile | null | undefined,
  merchantId: string,
) {
  if (!profile) {
    return false;
  }

  if (profile.role === "admin") {
    return true;
  }

  return profile.role === "merchant" && profile.merchant_id === merchantId;
}
