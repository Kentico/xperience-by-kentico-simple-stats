import { expect, test } from "@playwright/test";
import { SimpleStatsPage } from "./simpleStatsPage";

// Covers the Simple Stats admin application end to end: UIApplication in the shell,
// React templates, and page commands loading report data from the database.
test.describe("Simple Stats application", () => {
  test("opens the Overview from the shell navigation and loads every tile", async ({
    page,
  }) => {
    const stats = new SimpleStatsPage(page);

    await stats.gotoViaNavigation();

    // Overview is the first page (order 50) the administrator may open
    await expect(page).toHaveURL(/\/admin\/simple-stats\/overview$/i);
    await expect(
      page.getByText("Needs attention", { exact: true }),
    ).toBeVisible({ timeout: 30_000 });
    await stats.expectLoadedWithoutErrors();
  });

  test("opens a report from an Overview link", async ({ page }) => {
    const stats = new SimpleStatsPage(page);

    await stats.goto("overview");
    await page
      .getByRole("link", { name: "Open Publishing calendar" })
      .first()
      .click();

    await expect(page).toHaveURL(
      /\/admin\/simple-stats\/content\/publishing-calendar(\?|$)/i,
    );
    await stats.expectLoadedWithoutErrors();
  });

  // One report per section; each loads its data with a page command
  for (const path of [
    "content/content-inventory",
    "contacts/new-contacts",
    "emails/email-summary",
    "commerce/orders-revenue",
    "system/event-log",
  ]) {
    test(`loads the ${path} report`, async ({ page }) => {
      const stats = new SimpleStatsPage(page);

      await stats.goto(path);
      await expect(page).toHaveURL(
        new RegExp(`/admin/simple-stats/${path}$`, "i"),
      );
      await stats.expectLoadedWithoutErrors();
    });
  }

  // Forms URLs include the form's workspace since Xperience 31.11
  test("links a form to its submissions in the Forms application", async ({
    page,
  }) => {
    const stats = new SimpleStatsPage(page);

    await stats.goto("contacts/form-submissions");
    await stats.expectLoadedWithoutErrors();
    // "Forms by submissions" is the last card with a chart/table toggle; form names link in the table
    await page
      .getByRole("button", { name: "toggle-button-table" })
      .last()
      .click();

    const submissionsLink = /\/admin\/forms\/\d+\/list\/\d+\/submissions$/i;
    const formLink = page
      .locator('a[href*="/forms/"][href$="/submissions"]')
      .first();
    await expect(formLink).toHaveAttribute("href", submissionsLink);

    await formLink.click();
    await expect(page).toHaveURL(submissionsLink);
    await expect(page.getByText(/not found|access denied/i)).toHaveCount(0);
  });
});
