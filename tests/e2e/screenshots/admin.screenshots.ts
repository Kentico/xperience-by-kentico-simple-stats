import { test } from "@playwright/test";
import { SimpleStatsPage } from "../admin/simpleStatsPage";
import { capture } from "../shared/screenshot";

// README screenshots of the Simple Stats reports, starting signed in. Data comes from the DancingGoat
// database (contacts, activities, orders, event log), so the images vary between databases.
const reports = [
  { path: "contacts/activity-counts", name: "activity-counts" },
  { path: "contacts/new-contacts", name: "new-contacts" },
  { path: "contacts/members", name: "member-growth" },
  { path: "content/content-inventory", name: "content-inventory" },
  { path: "commerce/orders-revenue", name: "orders-and-revenue" },
  { path: "system/event-log", name: "event-log" },
];

for (const report of reports) {
  test(`${report.name} report`, async ({ page }) => {
    const stats = new SimpleStatsPage(page);

    await stats.goto(report.path);
    await stats.expectLoadedWithoutErrors();

    await capture(page, report.name, { fullHeight: 3000 });
  });
}
