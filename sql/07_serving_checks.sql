-- P3 Part 2: Quality and traceability
-- Independent Serving reconciliation checks

-- CHECK 1: October 2026 complaint volume

WITH
  expected AS (
    SELECT
      COUNT(*) AS expected_complaint_count
    FROM
      `seis-732-olivia.cfpb_curated.complaints_curated`
    WHERE
      date_received >= DATE '2026-10-01'
      AND date_received < DATE '2026-11-01'
  ),
  observed AS (
    SELECT
      SUM(complaint_count) AS observed_complaint_count
    FROM
      `seis-732-olivia.cfpb_serving.monthly_product_response`
    WHERE
      complaint_month = DATE '2026-10-01'
  )
SELECT
  expected_complaint_count,
  observed_complaint_count,
  observed_complaint_count
    - expected_complaint_count AS difference,
  expected_complaint_count
    = observed_complaint_count AS check_passed
FROM expected
CROSS JOIN observed;

-- Observed results:
-- Expected complaint count: 754226
-- Observed complaint count: 754226
-- Difference: 0
-- Check passed: TRUE

-- CHECK 2: Full reporting-period reconciliation
-- Verify intentional exclusion of incomplete November 2026.

WITH
  upstream AS (
    SELECT
      COUNT(*) AS total_curated,
      COUNTIF(
        date_received IS NULL) AS missing_received_dates,
      COUNTIF(
        date_received >= DATE '2026-11-01') AS excluded_incomplete_period,
      COUNTIF(
        date_received < DATE '2026-11-01') AS expected_served_complaints
    FROM
      `seis-732-olivia.cfpb_curated.complaints_curated`
  ),
  serving AS (
    SELECT
      SUM(complaint_count) AS observed_served_complaints
    FROM
      `seis-732-olivia.cfpb_serving.monthly_product_response`
  )
SELECT
  *,
  observed_served_complaints
    - expected_served_complaints AS difference,
  observed_served_complaints
    = expected_served_complaints AS check_passed
FROM upstream
CROSS JOIN serving;

-- Observed results:
-- Total Curated complaints: 19028339
-- Missing received dates: 0
-- Excluded incomplete period: 110576
-- Expected Serving complaints: 18917763
-- Observed Serving complaints: 18917763
-- Difference: 0
-- Check passed: TRUE

-- Interpretation:
-- Both checks reconcile exactly.
-- The difference between Curated and Serving is fully
-- explained by the intentional reporting-period cutoff.
