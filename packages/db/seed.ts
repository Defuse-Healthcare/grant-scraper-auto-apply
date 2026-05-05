/**
 * seed.ts
 * Inserts one fake grant (Velocity Grants) so the dashboard has real data to
 * render against before the scraper is wired up.
 *
 * Usage:
 *   npx tsx packages/db/seed.ts
 *
 * Requires SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY in your environment
 * (or a .env file if you add dotenv — see comment below).
 */

import { createClient } from "@supabase/supabase-js";

// Uncomment if you add dotenv:
// import "dotenv/config";

const supabaseUrl = process.env.SUPABASE_URL;
const supabaseKey = process.env.SUPABASE_SERVICE_ROLE_KEY;

if (!supabaseUrl || !supabaseKey) {
  console.error(
    "Missing SUPABASE_URL or SUPABASE_SERVICE_ROLE_KEY environment variables."
  );
  process.exit(1);
}

const supabase = createClient(supabaseUrl, supabaseKey);

async function seed() {
  console.log("Seeding database...");

  // ------------------------------------------------------------------
  // 1. Source — Velocity Grants (Waterloo region accelerator)
  // ------------------------------------------------------------------
  const { data: source, error: sourceError } = await supabase
    .from("sources")
    .insert({
      name: "Velocity Grants",
      url: "https://velocity.uwaterloo.ca/funding",
      category: "accelerator",
      country: "CA",
      scrape_mode: "playwright",
      enabled: true,
    })
    .select()
    .single();

  if (sourceError) {
    console.error("Failed to insert source:", sourceError.message);
    process.exit(1);
  }
  console.log(`  ✓ source inserted: ${source.id}`);

  // ------------------------------------------------------------------
  // 2. Grant — Velocity Fund (fake; deadline 30 days out)
  // ------------------------------------------------------------------
  const deadline = new Date();
  deadline.setDate(deadline.getDate() + 30);

  const { data: grant, error: grantError } = await supabase
    .from("grants")
    .insert({
      source_id: source.id,
      external_id: "velocity-fund-seed-001",
      name: "Velocity Fund — Digital Health Stream",
      url: "https://velocity.uwaterloo.ca/funding/velocity-fund",
      category: "digital_health",
      country: "CA",
      deadline: deadline.toISOString(),
      amount_min: 5000,
      amount_max: 25000,
      eligibility_raw:
        "Open to University of Waterloo and affiliated startup founders " +
        "working in digital health, medtech, or health AI. Applicants must " +
        "be actively building a product with at least one discovery cohort " +
        "completed. Academic partnerships are encouraged.",
      fit_score: null,       // scorer runs in Step 5; null is correct here
      fit_rationale: null,
      status: "new",
      raw_html_path: null,
    })
    .select()
    .single();

  if (grantError) {
    console.error("Failed to insert grant:", grantError.message);
    process.exit(1);
  }
  console.log(`  ✓ grant inserted: ${grant.id}`);
  console.log(`    name     : ${grant.name}`);
  console.log(`    deadline : ${grant.deadline}`);
  console.log(`    status   : ${grant.status}`);
  console.log(`    fit_score: ${grant.fit_score ?? "(unscored — run Step 5)"}`);

  // ------------------------------------------------------------------
  // 3. Audit log entry
  // ------------------------------------------------------------------
  const { error: auditError } = await supabase.from("audit_log").insert({
    actor: "system",
    action: "grant.seeded",
    target: `grants/${grant.id}`,
    metadata: {
      note: "Inserted by seed.ts for dashboard testing (Step 1).",
      grant_name: grant.name,
    },
  });

  if (auditError) {
    console.error("Failed to insert audit log entry:", auditError.message);
    process.exit(1);
  }
  console.log("  ✓ audit_log entry written");

  console.log("\nSeed complete. Open your Supabase dashboard to verify:");
  console.log("  Table explorer → grants → 1 row");
  console.log("  Table explorer → sources → 1 row");
  console.log("  Table explorer → audit_log → 1 row");
}

seed().catch((err) => {
  console.error("Unexpected error:", err);
  process.exit(1);
});
