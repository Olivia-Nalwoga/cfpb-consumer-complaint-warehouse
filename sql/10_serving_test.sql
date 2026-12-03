-- P3 Part 3: Controlled change experiment
-- Build Serving from test Curated.
-- Run after 09_curate_test.sql.

CREATE OR REPLACE TABLE `seis-732-olivia.cfpb_test.monthly_product_response_test`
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
  `seis-732-olivia.cfpb_test.complaints_curated_test` AS c
LEFT JOIN
  `seis-732-olivia.cfpb_dw.product_reporting_map` AS m
  ON
    c.product IS NOT DISTINCT FROM m.product
    AND c.sub_product IS NOT DISTINCT FROM m.sub_product
    AND m.mapping_version = 'v1'
WHERE
  c.date_received IS NOT NULL
  AND c.date_received < DATE '2026-11-01'
GROUP BY
  complaint_month,
  reporting_product_group;

-- Verify the affected reporting month and product group

SELECT
  complaint_month,
  reporting_product_group,
  complaint_count,
  late_response_count,
  eligible_response_count,
  ROUND(late_response_rate * 100, 4)
    AS late_response_rate_pct
FROM
  `seis-732-olivia.cfpb_test.monthly_product_response_test`
WHERE
  complaint_month = DATE '2026-10-01'
  AND reporting_product_group = 'Student loans';

-- Observed original results:
-- Complaint count: 1359
-- Late response count: 71
-- Eligible response count: 1359
-- Late response rate: 5.2244%

-- Observed results after numeric update:
-- Complaint count: 1359
-- Late response count: 72
-- Eligible response count: 1359
-- Late response rate: 5.2980%

-- Observed results after restoration:
-- Complaint count: 1359
-- Late response count: 71
-- Eligible response count: 1359
-- Late response rate: 5.2244%

-- Interpretation:
-- Changing one response indicator increased the late
-- response count by one without changing complaint
-- volume or the number of eligible responses.
-- Restoring the input recovered the original result.
