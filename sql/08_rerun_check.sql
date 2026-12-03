-- P3 Part 3: Reliability and same-input rerun
-- Run the baseline creation once before rebuilding.

CREATE OR REPLACE TABLE `seis-732-olivia.cfpb_serving.serving_baseline`
AS
SELECT *
FROM
  `seis-732-olivia.cfpb_serving.monthly_product_response`;

-- Record baseline results

SELECT
  COUNT(*) AS baseline_serving_rows,
  SUM(complaint_count) AS baseline_complaint_count,
  SUM(late_response_count) AS baseline_late_count,
  SUM(eligible_response_count) AS baseline_eligible_count
FROM
  `seis-732-olivia.cfpb_serving.serving_baseline`;

-- Observed baseline:
-- Serving rows: 1702
-- Complaint count: 18917763
-- Late responses: 113609
-- Eligible responses: 18917763

-- STOP: Rerun the following scripts in order
-- before executing the comparison below.
--
-- 02_ingest.sql
-- 03_curate.sql
-- 04_acceptance.sql
-- 05_product_mapping.sql
-- 06_serving.sql
-- 07_serving_checks.sql
--
-- Use the same retained Raw input.
-- Do not recreate the baseline after the rerun.

-- Compare original and rerun Serving results

WITH
  after_minus_before AS (
    SELECT *
    FROM
      `seis-732-olivia.cfpb_serving.monthly_product_response`
    EXCEPT DISTINCT
    SELECT *
    FROM
      `seis-732-olivia.cfpb_serving.serving_baseline`
  ),
  before_minus_after AS (
    SELECT *
    FROM
      `seis-732-olivia.cfpb_serving.serving_baseline`
    EXCEPT DISTINCT
    SELECT *
    FROM
      `seis-732-olivia.cfpb_serving.monthly_product_response`
  )
SELECT
  (
    SELECT COUNT(*)
    FROM
      `seis-732-olivia.cfpb_serving.serving_baseline`
  ) AS baseline_rows,
  (
    SELECT COUNT(*)
    FROM
      `seis-732-olivia.cfpb_serving.monthly_product_response`
  ) AS rerun_rows,
  (
    SELECT COUNT(*)
    FROM after_minus_before
  ) AS after_minus_before,
  (
    SELECT COUNT(*)
    FROM before_minus_after
  ) AS before_minus_after,
  (
    SELECT
      COUNT(*) - COUNT(
        DISTINCT
          TO_JSON_STRING(
            STRUCT(
              complaint_month,
              reporting_product_group)))
    FROM
      `seis-732-olivia.cfpb_serving.monthly_product_response`
  ) AS duplicate_serving_keys;

-- Observed results:
-- Baseline rows: 1702
-- Rerun rows: 1702
-- After minus before: 0
-- Before minus after: 0
-- Duplicate Serving keys: 0

-- Interpretation:
-- The same-input rerun produced identical Serving
-- rows and values in both comparison directions.
-- This demonstrates idempotency for the fixed-input
-- pipeline without introducing duplicate Serving keys.
