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

  // The sample data seeds add no email statistics to a new database, so this report only loads
  test("loads the emails/email-summary report", async ({ page }) => {
    const stats = new SimpleStatsPage(page);

    await stats.goto("emails/email-summary");
    await expect(page).toHaveURL(
      /\/admin\/simple-stats\/emails\/email-summary$/i,
    );
    await stats.expectLoadedWithoutErrors();
  });

  // Forms URLs include the form's workspace since Xperience 31.11
  test("links a form to its submissions in the Forms application", async ({
    page,
  }) => {
    const stats = new SimpleStatsPage(page);

    await stats.goto("contacts/form-submissions");
    await stats.expectLoadedWithoutErrors();
    await stats.showTable("Forms by submissions");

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

// Reports show the records of the sample data seeds (examples/DancingGoat/App_Data/CIRepository/@migrations,
// see its README for which seed fills which report). Every new database runs them, CI's included.
// Dates are relative to the day a seed ran, so the checks never assert counts or totals: only that
// KPIs are above zero, tables have rows with counts, and names that do not depend on the date appear.
test.describe("Simple Stats reports with sample data", () => {
  test.describe("Contacts", () => {
    test("activity counts", async ({ page }) => {
      const stats = new SimpleStatsPage(page);
      await stats.goto("contacts/activity-counts");
      await stats.expectLoadedWithoutErrors();

      await stats.expectKpiNonZero("Total activities");
      await stats.expectKpiNonZero("Activity types");
      await stats.expectTileHasData("Activity counts by type");
    });

    test("top pages", async ({ page }) => {
      const stats = new SimpleStatsPage(page);
      await stats.goto("contacts/top-pages");
      await stats.expectLoadedWithoutErrors();

      await stats.expectKpiNonZero("Page visits");
      await stats.expectKpiNonZero("Unique pages");
      await stats.expectTileHasData("Top pages by visits");
    });

    test("campaign sources", async ({ page }) => {
      const stats = new SimpleStatsPage(page);
      await stats.goto("contacts/campaign-sources");
      await stats.expectLoadedWithoutErrors();

      await stats.expectKpiNonZero("Campaign landings");
      await stats.expectTileHasData("Top landing pages");
      // Seed 14: UTM sources of the campaign landings
      await stats.expectTileRowsInclude("Top sources", [
        "newsletter",
        "google",
        "linkedin",
        "facebook",
        "partner-site",
        "instagram",
      ]);
    });

    test("new contacts", async ({ page }) => {
      const stats = new SimpleStatsPage(page);
      await stats.goto("contacts/new-contacts");
      await stats.expectLoadedWithoutErrors();

      await stats.expectKpiNonZero("New contacts");
      await stats.expectTileHasData("New contacts over time");
      await stats.expectTileHasData("Identified vs anonymous");
    });

    test("form submissions", async ({ page }) => {
      const stats = new SimpleStatsPage(page);
      await stats.goto("contacts/form-submissions");
      await stats.expectLoadedWithoutErrors();

      await stats.expectKpiNonZero("Submissions");
      await stats.expectTileHasData("Submissions over time");
      // Seed 02; the table lists every form, also Contact Us with no submissions in the last 30 days
      await stats.expectTileRowsInclude("Forms by submissions", [
        "Coffee sample list",
        "Dancing Goat subscription",
        "Contact Us",
      ]);
    });

    test("members", async ({ page }) => {
      const stats = new SimpleStatsPage(page);
      await stats.goto("contacts/members");
      await stats.expectLoadedWithoutErrors();

      await stats.expectKpiNonZero("Total members");
      await stats.expectTileHasData("Member growth");
      // Seed 07: the DancingGoat member roles
      await stats.expectTileRowsInclude("Members by role", [
        "Premium",
        "Partners",
        "Newsletter only",
        "Beta testers",
      ]);
    });

    test("consents", async ({ page }) => {
      const stats = new SimpleStatsPage(page);
      await stats.goto("contacts/consents");
      await stats.expectLoadedWithoutErrors();

      await stats.expectKpiNonZero("Agreements");
      await stats.expectKpiNonZero("Agreed contacts");
      await stats.expectTileHasData("Agreements and revocations");
      // Seed 08: the DancingGoat consents
      await stats.expectTileRowsInclude("Consents", [
        "Dancing Goat - Tracking",
        "Dancing Goat - Coffee sample list form",
      ]);
    });

    // Seed 16: seed contact 1 (GUID = MD5 of SEED-CONTACT|1) has a longer activity history
    test("contact Stats (Labs) tab", async ({ page }) => {
      const stats = new SimpleStatsPage(page);
      await stats.gotoContactStats("alexander.thompson1@example.com");
      await expect(page).toHaveURL(
        /\/admin\/contact-management\/contacts\/\d+\/simple-stats$/i,
      );
      await stats.expectLoadedWithoutErrors();

      await expect(
        page.getByRole("link", { name: "Alexander Thompson" }),
      ).toBeVisible();
      await stats.expectKpiNonZero("Activities");
      await stats.expectKpiNonZero("Sessions");
      await stats.expectTileHasData("Activity over time");
      await stats.expectTileHasData("Pages visited");
      await stats.expectTileHasData("Campaign sources");
    });
  });

  test.describe("Emails", () => {
    test("recipient lists", async ({ page }) => {
      const stats = new SimpleStatsPage(page);
      await stats.goto("emails/recipient-lists");
      await stats.expectLoadedWithoutErrors();

      await stats.expectKpiNonZero("Subscriptions");
      await stats.expectKpiNonZero("Subscribers");
      await stats.expectTileHasData("Subscriptions and unsubscriptions");
      // Seed 09: DancingGoat's recipient list and Product news
      await stats.expectTileRowsInclude("Recipient lists", [
        "Dancing goat recipient list",
        "Product news",
      ]);
    });
  });

  test.describe("Content", () => {
    test("content inventory", async ({ page }) => {
      const stats = new SimpleStatsPage(page);
      await stats.goto("content/content-inventory");
      await stats.expectLoadedWithoutErrors();

      await stats.expectKpiNonZero("Content items");
      await stats.expectKpiNonZero("Content types in use");
      await stats.expectTileHasData("Oldest content");
      await stats.expectTileHasData("Content age");
    });

    test("page freshness", async ({ page }) => {
      const stats = new SimpleStatsPage(page);
      await stats.goto("content/page-freshness");
      await stats.expectLoadedWithoutErrors();

      await stats.expectKpiNonZero("Published pages");
      await stats.expectKpiNonZero("Stale pages");
      await stats.expectTileHasData("Stale but popular");
      await stats.expectTileHasData("Visits by page age");
    });

    test("editor contributions", async ({ page }) => {
      const stats = new SimpleStatsPage(page);
      await stats.goto("content/editor-contributions");
      await stats.expectLoadedWithoutErrors();

      await stats.expectKpiNonZero("Active editors");
      await stats.expectKpiNonZero("Last modified");
      await stats.expectTileHasData("By editor");
    });

    test("translation status", async ({ page }) => {
      const stats = new SimpleStatsPage(page);
      await stats.goto("content/translation-status");
      await stats.expectLoadedWithoutErrors();

      // Seed 12 puts translations behind the English variant
      await stats.expectKpiNonZero("Outdated");
      await stats.expectTileHasData("By language");
      await expect(
        (await stats.showTable("Outdated translations"))
          .getByTestId("table-row")
          .first(),
      ).toBeVisible();
    });

    // Seeds 01, 14 and 15: visits and campaign landings of the home page
    test("web page Stats (Labs) tab", async ({ page }) => {
      const stats = new SimpleStatsPage(page);
      await stats.gotoWebPageStats("Dancing Goat Pages", "Home");
      await expect(page).toHaveURL(
        /\/admin\/webpages-\d+\/en_\d+\/simple-stats$/i,
      );
      await stats.expectLoadedWithoutErrors();

      await stats.expectKpiNonZero("Page visits");
      await stats.expectKpiNonZero("Campaign landings");
      await stats.expectTileHasData("Activities on this page");
      await stats.expectTileRowsInclude("Campaign sources", ["newsletter"]);
    });
  });

  test.describe("Commerce", () => {
    test("orders and revenue", async ({ page }) => {
      const stats = new SimpleStatsPage(page);
      await stats.goto("commerce/orders-revenue");
      await stats.expectLoadedWithoutErrors();

      await stats.expectKpiNonZero("Orders");
      await stats.expectKpiNonZero("Revenue");
      await stats.expectTileHasData("Orders and revenue over time");
      await stats.expectTileHasData("Orders by status");
      await stats.expectTileHasData("Top products");
    });

    test("customers", async ({ page }) => {
      const stats = new SimpleStatsPage(page);
      await stats.goto("commerce/customers");
      await stats.expectLoadedWithoutErrors();

      await stats.expectKpiNonZero("Ordering customers");
      await stats.expectKpiNonZero("Active customers");
      await stats.expectTileHasData("Customer growth");
      await stats.expectTileHasData("Customers by country");
    });
  });

  test.describe("System", () => {
    test("event log", async ({ page }) => {
      const stats = new SimpleStatsPage(page);
      await stats.goto("system/event-log");
      await stats.expectLoadedWithoutErrors();

      await stats.expectKpiNonZero("Events");
      // Seed 04 copies error events
      await stats.expectKpiNonZero("Errors");
      await stats.expectTileHasData("Events over time");
      await stats.expectTileHasData("Top event codes");
    });
  });
});
