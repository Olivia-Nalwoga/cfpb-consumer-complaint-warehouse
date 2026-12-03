-- P3 Part 1: Build the Serving output
-- Audience: Compliance or customer-operations manager
-- Grain: One row per completed received calendar month
-- and comparable reporting product group.
-- Mapping version: v1

-- Create Serving dataset

CREATE SCHEMA IF NOT EXISTS `seis-732-olivia.cfpb_serving`
  OPTIONS (location = 'US');

-- Build monthly Serving table

CREATE OR REPLACE TABLE `seis-732-olivia.cfpb_serving.monthly_product_response`
AS
SELECT
  DATE_TRUNC(c.date_received, MONTH)
    AS complaint_month,
  COALESCE(
    m.reporting_product_group,
    'Other or unmapped') AS reporting_product_group,
  SUM(c.complaint_count)
    AS complaint_count,
  SUM(c.late_response_flag)
    AS late_response_count,
  SUM(c.eligible_response_flag)
    AS eligible_response_count,
  SAFE_DIVIDE(
    SUM(c.late_response_flag),
    SUM(c.eligible_response_flag)) AS late_response_rate
FROM
  `seis-732-olivia.cfpb_curated.complaints_curated` AS c
LEFT JOIN
  `seis-732-olivia.cfpb_dw.product_reporting_map` AS m
  ON
    c.product IS NOT DISTINCT FROM m.product
    AND c.sub_product IS NOT DISTINCT FROM m.sub_product
    AND m.mapping_version = 'v1'

-- Exclude incomplete November 2026 reporting period
WHERE
  c.date_received IS NOT NULL
  AND c.date_received < DATE '2026-11-01'
GROUP BY
  complaint_month,
  reporting_product_group;

-- Inspect the Serving output

SELECT
  complaint_month,
  reporting_product_group,
  complaint_count,
  late_response_count,
  eligible_response_count,
  ROUND(late_response_rate * 100, 4)
    AS late_response_rate_pct
FROM
  `seis-732-olivia.cfpb_serving.monthly_product_response`
ORDER BY
  complaint_month DESC,
  complaint_count DESC
LIMIT 30;

-- Verify Serving grain and reporting coverage

SELECT
  COUNT(*) AS serving_rows,
  COUNT(
    DISTINCT
      TO_JSON_STRING(
        STRUCT(
          complaint_month,
          reporting_product_group))) AS distinct_serving_keys,
  COUNT(DISTINCT reporting_product_group)
    AS reporting_groups,
  SUM(complaint_count)
    AS total_served_complaints,
  MIN(complaint_month)
    AS earliest_month,
  MAX(complaint_month)
    AS latest_month
FROM
  `seis-732-olivia.cfpb_serving.monthly_product_response`;

-- Observed results:
-- Serving rows: 1702
-- Distinct Serving keys: 1702
-- Reporting groups: 10
-- Total complaints: 18917763
-- Earliest month: 2011-12-01
-- Latest month: 2026-10-01
