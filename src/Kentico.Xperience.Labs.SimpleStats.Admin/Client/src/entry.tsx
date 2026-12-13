// Exposes components from the module. All added components need to be exported.
import { ActivityCountsTemplate as ActivityCounts } from "./activity-counts/ActivityCountsTemplate";
import { AwaitingApprovalTemplate as AwaitingApproval } from "./awaiting-approval/AwaitingApprovalTemplate";
import { CampaignSourcesTemplate as CampaignSources } from "./campaign-sources/CampaignSourcesTemplate";
import { ConsentsTemplate as Consents } from "./consents/ConsentsTemplate";
import { ContactStatsTemplate as ContactStats } from "./contact-stats/ContactStatsTemplate";
import { ContentInventoryTemplate as ContentInventory } from "./content-inventory/ContentInventoryTemplate";
import { ContentLocksTemplate as ContentLocks } from "./content-locks/ContentLocksTemplate";
import { CustomersTemplate as Customers } from "./customers/CustomersTemplate";
import { EditorContributionsTemplate as EditorContributions } from "./editor-contributions/EditorContributionsTemplate";
import { EmailSummaryTemplate as EmailSummary } from "./email-summary/EmailSummaryTemplate";
import { EventLogTemplate as EventLog } from "./event-log/EventLogTemplate";
import { FormSubmissionsTemplate as FormSubmissions } from "./form-submissions/FormSubmissionsTemplate";
import { MembersTemplate as Members } from "./members/MembersTemplate";
import { NewContactsTemplate as NewContacts } from "./new-contacts/NewContactsTemplate";
import { OrdersRevenueTemplate as OrdersRevenue } from "./orders-revenue/OrdersRevenueTemplate";
import { OverviewTemplate as Overview } from "./overview/OverviewTemplate";
import { PageFreshnessTemplate as PageFreshness } from "./page-freshness/PageFreshnessTemplate";
import { PublishingActivityTemplate as PublishingActivity } from "./publishing-activity/PublishingActivityTemplate";
import { PublishingCalendarTemplate as PublishingCalendar } from "./publishing-calendar/PublishingCalendarTemplate";
import { RecipientListsTemplate as RecipientLists } from "./recipient-lists/RecipientListsTemplate";
import { ReusableUsageTemplate as ReusableUsage } from "./reusable-usage/ReusableUsageTemplate";
import { withExportPermission } from "./shared/exportPermission";
import { TagUsageTemplate as TagUsage } from "./tag-usage/TagUsageTemplate";
import { TopPagesTemplate as TopPages } from "./top-pages/TopPagesTemplate";
import { TranslationStatusTemplate as TranslationStatus } from "./translation-status/TranslationStatusTemplate";
import { WebPageStatsTemplate as WebPageStats } from "./web-page-stats/WebPageStatsTemplate";

// Report templates get the Export permission (`canExport`) for their "Export CSV" buttons.
export const OverviewTemplate = withExportPermission(Overview);
export const ActivityCountsTemplate = withExportPermission(ActivityCounts);
export const TopPagesTemplate = withExportPermission(TopPages);
export const CampaignSourcesTemplate = withExportPermission(CampaignSources);
export const NewContactsTemplate = withExportPermission(NewContacts);
export const FormSubmissionsTemplate = withExportPermission(FormSubmissions);
export const ContentInventoryTemplate = withExportPermission(ContentInventory);
export const PublishingCalendarTemplate =
  withExportPermission(PublishingCalendar);
export const AwaitingApprovalTemplate = withExportPermission(AwaitingApproval);
export const ContentLocksTemplate = withExportPermission(ContentLocks);
export const PageFreshnessTemplate = withExportPermission(PageFreshness);
export const ReusableUsageTemplate = withExportPermission(ReusableUsage);
export const PublishingActivityTemplate =
  withExportPermission(PublishingActivity);
export const TranslationStatusTemplate =
  withExportPermission(TranslationStatus);
export const EditorContributionsTemplate =
  withExportPermission(EditorContributions);
export const TagUsageTemplate = withExportPermission(TagUsage);
export const EventLogTemplate = withExportPermission(EventLog);
export const OrdersRevenueTemplate = withExportPermission(OrdersRevenue);
export const CustomersTemplate = withExportPermission(Customers);
export const MembersTemplate = withExportPermission(Members);
export const ConsentsTemplate = withExportPermission(Consents);
export const EmailSummaryTemplate = withExportPermission(EmailSummary);
export const RecipientListsTemplate = withExportPermission(RecipientLists);
export const WebPageStatsTemplate = withExportPermission(WebPageStats);
export const ContactStatsTemplate = withExportPermission(ContactStats);

export { NoReportsTemplate } from "./no-reports/NoReportsTemplate";
