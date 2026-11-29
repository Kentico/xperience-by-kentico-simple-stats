import { expect, type Locator, type Page } from "@playwright/test";
import { adminBaseUrl } from "../shared/config";
import { AdminShellPage } from "./adminShellPage";

// The "Simple Stats (Labs)" application registered by src/Kentico.Xperience.Labs.SimpleStats.Admin:
// UIPages/StatsApplicationPage.cs ([UIApplication] slug, name, category), UIPages/OverviewPage.cs and
// the report pages under UIPages/*Section.cs. React templates live in Client/src.
const applicationSlug = "simple-stats";
const applicationName = "Simple Stats (Labs)";
const categoryName = "Digital marketing";

// Tab name of the contact and web page "Stats (Labs)" pages (UIPages/ContactStatsPage.cs, WebPageStatsPage.cs)
const statsTabName = "Stats (Labs)";

// Error texts of StatsTile, OverviewCard ("could not be loaded") and Overview KPI cards ("Could not load")
const loadErrorText = /could not (be )?load/i;

// A table cell holding a whole number of at least 1 ("1", "417", "2,585"). Period and label cells
// ("Nov 28", "Home") never match, so a match means the table has data, not just zero rows.
const positiveCountCell = /^\s*[1-9][\d,]*\s*$/;

export class SimpleStatsPage {
  constructor(private readonly page: Page) {}

  // Path below the application, e.g. "overview" or "content/content-inventory"
  async goto(path: string): Promise<void> {
    await this.page.goto(`${adminBaseUrl}/${applicationSlug}/${path}`);
  }

  // Opens the application from the shell navigation, as a user would
  async gotoViaNavigation(): Promise<void> {
    const shell = new AdminShellPage(this.page);
    await shell.goto();
    await shell.expectSignedIn();
    await shell.openCategory(categoryName);
    await this.page
      .getByRole("link", { name: applicationName })
      .first()
      .click();
  }

  // Contact management: finds the contact by email in the contacts listing (search runs on Enter)
  // and opens its "Stats (Labs)" tab. Contact IDs differ between databases, so no URL is built.
  async gotoContactStats(email: string): Promise<void> {
    await this.page.goto(`${adminBaseUrl}/contact-management/contacts`);
    const search = this.page.getByTestId("search-input");
    await search.fill(email);
    await search.press("Enter");
    await this.page.getByTestId("table-row").filter({ hasText: email }).click();
    await this.page.getByRole("link", { name: statsTabName }).click();
  }

  // Website channel: opens the channel from the shell's Channels category, selects the page
  // in the content tree and opens its "Stats (Labs)" tab. Channel and page IDs differ between databases.
  async gotoWebPageStats(channel: string, pageName: string): Promise<void> {
    const shell = new AdminShellPage(this.page);
    await shell.goto();
    await shell.expectSignedIn();
    await shell.openCategory("Channels");
    await this.page.getByRole("link", { name: channel }).first().click();
    await this.page
      .getByRole("treeitem")
      .filter({ hasText: new RegExp(`^${pageName}$`) })
      .first()
      .click();
    await this.page.getByRole("link", { name: statsTabName }).click();
  }

  // Every template shows "Updated <time>" in its filter bar once a page command returned data
  // (not on error). Then waits for the remaining parts and checks none of them failed.
  async expectLoadedWithoutErrors(): Promise<void> {
    await expect(this.page.getByText(/^Updated /).first()).toBeVisible({
      timeout: 30_000,
    });
    await expect(this.page.locator('[aria-busy="true"]')).toHaveCount(0, {
      timeout: 30_000,
    });
    await expect(this.page.getByText("Loading…")).toHaveCount(0, {
      timeout: 30_000,
    });
    await expect(this.page.getByText(loadErrorText)).toHaveCount(0);
  }

  // Report tile (Client/src/shared/StatsTile.tsx): the card around the header with this headline.
  tile(headline: string): Locator {
    return this.page
      .locator(".SimpleStats-tileHeader")
      .filter({ has: this.page.getByText(headline, { exact: true }) })
      .locator(
        "xpath=ancestor::div[.//div[contains(concat(' ', @class, ' '), ' SimpleStats-tileBody ')]][1]",
      );
  }

  // KPI card (admin InfoCard) in a ".SimpleStats-kpis" row: caption, value, details, one per line.
  kpi(caption: string): Locator {
    return this.page
      .locator(".SimpleStats-kpis > *")
      .filter({ has: this.page.getByText(caption, { exact: true }) })
      .first();
  }

  // The KPI value is a number or amount other than zero ("2,585", "$1,234.00", "4.8%"), not "0" or "–"
  async expectKpiNonZero(caption: string): Promise<void> {
    const card = this.kpi(caption);
    await expect(card).toBeVisible();
    await expect
      .poll(async () => (await card.innerText()).split("\n")[1]?.trim(), {
        message: `KPI "${caption}" value`,
      })
      .toMatch(/[1-9]/);
  }

  // Switches a tile to its table view (tiles without a chart show the table already).
  // The admin IconToggleButtons do not pass the item's aria-label, so the button is named by its test ID.
  async showTable(headline: string): Promise<Locator> {
    const tile = this.tile(headline);
    await expect(tile).toBeVisible();
    await expect(tile.locator(".SimpleStats-empty")).toHaveCount(0);
    const toggle = tile.getByRole("button", { name: "toggle-button-table" });
    if ((await toggle.count()) > 0) {
      await toggle.click();
    }
    return tile;
  }

  // The tile is not empty and its table has rows with at least one count above zero:
  // the chart view draws the same data, on a canvas the test cannot read.
  async expectTileHasData(headline: string): Promise<void> {
    const tile = await this.showTable(headline);
    await expect(tile.getByTestId("table-row").first()).toBeVisible();
    await expect(
      tile.getByRole("cell").filter({ hasText: positiveCountCell }).first(),
    ).toBeVisible();
  }

  // The tile's table lists every one of these labels (exact cell or link text)
  async expectTileRowsInclude(
    headline: string,
    labels: readonly string[],
  ): Promise<void> {
    const tile = await this.showTable(headline);
    for (const label of labels) {
      await expect(
        tile.getByTestId("table-row").getByText(label, { exact: true }).first(),
      ).toBeVisible();
    }
  }
}
