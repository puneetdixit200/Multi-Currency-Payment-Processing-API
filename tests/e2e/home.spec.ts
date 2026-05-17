import { expect, test } from "@playwright/test";

test("renders the homepage", async ({ page }) => {
  await page.goto("/");

  await expect(
    page.getByRole("heading", { name: "Multi-Currency Payment Processing" }),
  ).toBeVisible();
});
