export type AppRole = "admin" | "manager" | "merchant";

export type SessionProfile = {
  id: string;
  role: AppRole;
  merchant_id: string | null;
};

export function canAccessAdmin(profile: SessionProfile | null | undefined) {
  return profile?.role === "admin" || profile?.role === "manager";
}

export function canAccessMerchant(
  profile: SessionProfile | null | undefined,
  merchantId: string,
) {
  if (!profile) {
    return false;
  }

  if (profile.role === "admin" || profile.role === "manager") {
    return true;
  }

  return profile.role === "merchant" && profile.merchant_id === merchantId;
}
