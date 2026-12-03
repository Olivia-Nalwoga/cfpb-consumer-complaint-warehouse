-- P3 Part 3: Controlled numeric change and restoration
-- Execute the numbered sections separately.
-- Do not execute the entire file at once.

-- SECTION 1: Create isolated test input

CREATE SCHEMA IF NOT EXISTS `seis-732-olivia.cfpb_test`
  OPTIONS (location = 'US');

CREATE OR REPLACE TABLE `seis-732-olivia.cfpb_test.complaints_raw_test`
AS
SELECT
  *,
  CASE
    WHEN TRIM(timely_response) = 'Yes' THEN 0
    WHEN TRIM(timely_response) = 'No' THEN 1
    ELSE NULL
    END AS response_indicator
FROM
  `seis-732-olivia.cfpb_raw.complaints_raw`;

-- Validate the test input

SELECT
  COUNT(*) AS test_rows,
  COUNT(DISTINCT complaint_id) AS distinct_complaint_ids,
  COUNTIF(response_indicator = 0) AS timely_responses,
  COUNTIF(response_indicator = 1) AS late_responses,
  COUNTIF(response_indicator IS NULL) AS unknown_responses
FROM
  `seis-732-olivia.cfpb_test.complaints_raw_test`;

-- Observed results:
-- Test rows: 19028339
-- Distinct complaint IDs: 19028339
-- Timely responses: 18914730
-- Late responses: 113609
-- Unknown responses: 0

-- SECTION 2: Establish test baseline
-- Run 09_curate_test.sql followed by 10_serving_test.sql.
-- Then execute this comparison.

WITH
  test_minus_original AS (
    SELECT *
    FROM `seis-732-olivia.cfpb_test.monthly_product_response_test`
    EXCEPT DISTINCT
    SELECT *
    FROM `seis-732-olivia.cfpb_serving.serving_baseline`
  ),
  original_minus_test AS (
    SELECT *
    FROM `seis-732-olivia.cfpb_serving.serving_baseline`
    EXCEPT DISTINCT
    SELECT *
    FROM `seis-732-olivia.cfpb_test.monthly_product_response_test`
  )
SELECT
  (SELECT COUNT(*) FROM test_minus_original)
    AS test_minus_original,
  (SELECT COUNT(*) FROM original_minus_test)
    AS original_minus_test,
  COUNT(*) AS test_serving_rows,
  SUM(complaint_count) AS complaint_count,
  SUM(late_response_count) AS late_count,
  SUM(eligible_response_count) AS eligible_count
FROM
  `seis-732-olivia.cfpb_test.monthly_product_response_test`;

-- Observed baseline comparison:
-- Test minus original: 0
-- Original minus test: 0
-- Serving rows: 1702
-- Complaint count: 18917763
-- Late responses: 113609
-- Eligible responses: 18917763

-- SECTION 3: Trace original values
-- Repeat this query after the update and restoration.

SELECT
  r.complaint_id,
  r.response_indicator AS raw_indicator,
  c.timely_response AS curated_response,
  c.late_response_flag AS curated_late_flag,
  s.complaint_count AS serving_complaint_count,
  s.late_response_count AS serving_late_count,
  s.eligible_response_count AS serving_eligible_count,
  ROUND(s.late_response_rate * 100, 4)
    AS serving_late_rate_pct
FROM
  `seis-732-olivia.cfpb_test.complaints_raw_test` AS r
JOIN
  `seis-732-olivia.cfpb_test.complaints_curated_test` AS c
  ON TRIM(r.complaint_id) = c.complaint_id
CROSS JOIN
  `seis-732-olivia.cfpb_test.monthly_product_response_test` AS s
WHERE
  c.complaint_id = '28731440'
  AND s.complaint_month = DATE '2026-10-01'
  AND s.reporting_product_group = 'Student loans';

-- Original observed values:
-- Raw indicator: 0
-- Curated response: Yes
-- Curated late flag: 0
-- Serving complaints: 1359
-- Serving late responses: 71
-- Serving eligible responses: 1359
-- Late-response rate: 5.2244%

-- SECTION 4: Controlled numeric UPDATE
-- Prediction: late responses increase from 71 to 72.
-- Complaint and eligible counts remain unchanged.

UPDATE
  `seis-732-olivia.cfpb_test.complaints_raw_test`
SET
  response_indicator = 1
WHERE
  TRIM(complaint_id) = '28731440'
  AND response_indicator = 0;

-- STOP: Rebuild downstream tables in this order:
-- 1. Run 09_curate_test.sql
-- 2. Run 10_serving_test.sql
-- 3. Repeat the trace query in Section 3.

-- Observed changed values:
-- Raw indicator: 1
-- Curated response: No
-- Curated late flag: 1
-- Serving complaints: 1359
-- Serving late responses: 72
-- Serving eligible responses: 1359
-- Late-response rate: 5.2980%

-- SECTION 5: Identify affected Serving rows

SELECT
  COALESCE(b.complaint_month, t.complaint_month)
    AS complaint_month,
  COALESCE(
    b.reporting_product_group,
    t.reporting_product_group)
    AS reporting_product_group,
  b.complaint_count AS original_complaint_count,
  t.complaint_count AS changed_complaint_count,
  b.late_response_count AS original_late_count,
  t.late_response_count AS changed_late_count,
  b.eligible_response_count AS original_eligible_count,
  t.eligible_response_count AS changed_eligible_count,
  ROUND(b.late_response_rate * 100, 4)
    AS original_late_rate_pct,
  ROUND(t.late_response_rate * 100, 4)
    AS changed_late_rate_pct
FROM
  `seis-732-olivia.cfpb_serving.serving_baseline` AS b
FULL OUTER JOIN
  `seis-732-olivia.cfpb_test.monthly_product_response_test` AS t
  ON
    b.complaint_month = t.complaint_month
    AND b.reporting_product_group = t.reporting_product_group
WHERE
  b.complaint_count IS DISTINCT FROM t.complaint_count
  OR b.late_response_count
    IS DISTINCT FROM t.late_response_count
  OR b.eligible_response_count
    IS DISTINCT FROM t.eligible_response_count
  OR b.late_response_rate
    IS DISTINCT FROM t.late_response_rate
  OR b.complaint_month IS NULL
  OR t.complaint_month IS NULL;

-- Observed: Exactly one affected Serving row.
-- October 2026, Student loans.
-- Late-response count increased from 71 to 72.

-- SECTION 6: Restore original input

UPDATE
  `seis-732-olivia.cfpb_test.complaints_raw_test`
SET
  response_indicator = 0
WHERE
  TRIM(complaint_id) = '28731440'
  AND response_indicator = 1;

-- STOP: Rebuild downstream tables in this order:
-- 1. Run 09_curate_test.sql
-- 2. Run 10_serving_test.sql
-- 3. Repeat the trace query in Section 3.

-- Observed restored values:
-- Raw indicator: 0
-- Curated response: Yes
-- Curated late flag: 0
-- Serving complaints: 1359
-- Serving late responses: 71
-- Serving eligible responses: 1359
-- Late-response rate: 5.2244%

-- SECTION 7: Final restoration verification

WITH
  restored_minus_baseline AS (
    SELECT *
    FROM `seis-732-olivia.cfpb_test.monthly_product_response_test`
    EXCEPT DISTINCT
    SELECT *
    FROM `seis-732-olivia.cfpb_serving.serving_baseline`
  ),
  baseline_minus_restored AS (
    SELECT *
    FROM `seis-732-olivia.cfpb_serving.serving_baseline`
    EXCEPT DISTINCT
    SELECT *
    FROM `seis-732-olivia.cfpb_test.monthly_product_response_test`
  )
SELECT
  (SELECT COUNT(*) FROM restored_minus_baseline)
    AS restored_minus_baseline,
  (SELECT COUNT(*) FROM baseline_minus_restored)
    AS baseline_minus_restored,
  COUNT(*) AS restored_serving_rows,
  COUNT(*) - COUNT(
    DISTINCT
      TO_JSON_STRING(
        STRUCT(complaint_month, reporting_product_group)))
    AS duplicate_serving_keys,
  SUM(complaint_count)
    AS restored_complaint_count,
  SUM(late_response_count)
    AS restored_late_count,
  SUM(eligible_response_count)
    AS restored_eligible_count
FROM
  `seis-732-olivia.cfpb_test.monthly_product_response_test`;

-- Observed final restoration results:
-- Restored minus baseline: 0
-- Baseline minus restored: 0
-- Restored Serving rows: 1702
-- Duplicate Serving keys: 0
-- Restored complaint count: 18917763
-- Restored late count: 113609
-- Restored eligible count: 18917763

-- Reliability finding:
-- Downstream physical tables initially retained stale values
-- after the input change and restoration.
-- Rebuilding Curated and Serving individually in dependency
-- order resolved the mismatches.
-- The precise cause of the earlier unsuccessful rebuild
-- attempts was not established.
-- Final restored Serving values match the original baseline.
-- Original production input was not modified.
