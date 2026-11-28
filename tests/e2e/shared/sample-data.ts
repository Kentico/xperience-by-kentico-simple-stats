import { execFileSync } from "node:child_process";
import path from "node:path";

// Global setup of `npm run screenshots`: runs the Simple Stats sample data seeds again
// (scripts/Update-SampleData.ps1), so charts of recent days are full whatever the database's age.
// Uses DancingGoat's connection string (user secrets or appsettings.json), the database the site uses.
// E2E_SKIP_SAMPLE_DATA=1 skips it, for example against a site whose database this machine cannot reach.
export default function updateSampleData(): void {
  if (process.env.E2E_SKIP_SAMPLE_DATA === "1") {
    return;
  }

  const script = path.resolve(
    __dirname,
    "../../../scripts/Update-SampleData.ps1",
  );
  execFileSync("pwsh", ["-NoProfile", "-File", script], { stdio: "inherit" });
}
