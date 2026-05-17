import { describe, expect, it } from "vitest";

import {
  canAccessAdmin,
  canAccessMerchant,
  type SessionProfile,
} from "@/lib/auth/authorization";

describe("authorization helpers", () => {
  const adminProfile = {
    id: "user-admin",
    role: "admin",
    merchant_id: null,
  } satisfies SessionProfile;

  const merchantProfile = {
    id: "user-merchant",
    role: "merchant",
    merchant_id: "merchant-1",
  } satisfies SessionProfile;

  const managerProfile = {
    id: "user-manager",
    role: "manager",
    merchant_id: null,
  } satisfies SessionProfile;

  it("allows admins and managers to access admin routes", () => {
    expect(canAccessAdmin(adminProfile)).toBe(true);
    expect(canAccessAdmin(managerProfile)).toBe(true);
    expect(canAccessAdmin(merchantProfile)).toBe(false);
    expect(canAccessAdmin(null)).toBe(false);
  });

  it("allows admins, managers, and matching merchants to access merchant resources", () => {
    expect(canAccessMerchant(adminProfile, "merchant-1")).toBe(true);
    expect(canAccessMerchant(managerProfile, "merchant-1")).toBe(true);
    expect(canAccessMerchant(merchantProfile, "merchant-1")).toBe(true);
    expect(canAccessMerchant(merchantProfile, "merchant-2")).toBe(false);
    expect(canAccessMerchant(null, "merchant-1")).toBe(false);
  });
});
