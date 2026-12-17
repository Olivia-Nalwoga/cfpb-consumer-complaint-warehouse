-- P4: Company-month Serving summary, reproducing the validated reporting snapshot.
-- Grain: one row per complaint month and company.
CREATE OR REPLACE TABLE
    `seis-732-olivia.cfpb_serving.monthly_company_forwarding` AS
WITH prepared AS (
    SELECT
        DATE_TRUNC(date_received, MONTH) AS complaint_month,
        company,
        complaint_count,
        late_response_flag,
        eligible_response_flag,
        DATE_DIFF(date_sent_to_company, date_received, DAY) AS forward_days
    FROM `seis-732-olivia.cfpb_curated.complaints_curated`
    WHERE date_received >= DATE '2011-12-01'
      AND date_received < DATE '2026-11-01'
)
SELECT
    complaint_month,
    company,
    SUM(complaint_count) AS complaint_count,
    SUM(late_response_flag) AS late_response_count,
    SUM(eligible_response_flag) AS eligible_response_count,
    SUM(IF(forward_days >= 0, forward_days, 0)) AS forward_days_sum,
    COUNTIF(forward_days >= 0) AS forward_valid_count,
    COUNTIF(forward_days = 0) AS same_day_forward_count,
    COUNTIF(forward_days < 0 OR forward_days IS NULL) AS invalid_forward_count
FROM prepared
GROUP BY complaint_month, company;

-- Validate: expected 213256 rows, 18917763 complaints, 8211 companies,
-- 18910713 valid, 7050 invalid, 0.59 days, 94.05% same day, 0.60% late.
SELECT
    COUNT(*) AS serving_rows,
    SUM(complaint_count) AS total_complaints,
    COUNT(DISTINCT company) AS total_companies,
    SUM(forward_valid_count) AS valid_forwarding_records,
    SUM(invalid_forward_count) AS invalid_forwarding_records,
    ROUND(SAFE_DIVIDE(SUM(forward_days_sum), SUM(forward_valid_count)), 2) AS average_days_to_forward,
    ROUND(100 * SAFE_DIVIDE(SUM(same_day_forward_count), SUM(forward_valid_count)), 2) AS same_day_forward_percentage,
    ROUND(100 * SAFE_DIVIDE(SUM(late_response_count), SUM(eligible_response_count)), 2) AS late_response_percentage
FROM `seis-732-olivia.cfpb_serving.monthly_company_forwarding`;

-- Compare additive totals across the different Serving grains.
SELECT 'Product-month' AS serving_grain,
       SUM(complaint_count) AS complaints,
       SUM(late_response_count) AS late_responses,
       SUM(eligible_response_count) AS eligible_responses
FROM `seis-732-olivia.cfpb_serving.monthly_product_response`
UNION ALL
SELECT 'Company-month', SUM(complaint_count), SUM(late_response_count), SUM(eligible_response_count)
FROM `seis-732-olivia.cfpb_serving.monthly_company_forwarding`;
