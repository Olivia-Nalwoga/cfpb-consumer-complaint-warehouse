-- P3 Part 3: Controlled change experiment
-- Rebuild Curated from the isolated test input.
-- Numeric response indicator: 0 = Yes, 1 = No.

CREATE OR REPLACE TABLE `seis-732-olivia.cfpb_test.complaints_curated_test`
AS
WITH
  cleaned AS (
    SELECT
      NULLIF(TRIM(complaint_id), '') AS complaint_id,
      NULLIF(TRIM(date_received), '') AS date_received_text,
      NULLIF(TRIM(date_sent_to_company), '') AS date_sent_to_company_text,
      NULLIF(TRIM(product), '') AS product,
      NULLIF(TRIM(sub_product), '') AS sub_product,
      NULLIF(TRIM(issue), '') AS issue,
      NULLIF(TRIM(sub_issue), '') AS sub_issue,
      NULLIF(TRIM(company_public_response), '') AS company_public_response,
      NULLIF(TRIM(company), '') AS company,
      NULLIF(TRIM(state), '') AS state,
      NULLIF(TRIM(zip_code), '') AS zip_code,
      NULLIF(TRIM(tags), '') AS tags,
      NULLIF(TRIM(submitted_via), '') AS submitted_via,
      NULLIF(TRIM(company_response_to_consumer), '')
        AS company_response_to_consumer,
      CASE
        WHEN response_indicator = 0 THEN 'Yes'
        WHEN response_indicator = 1 THEN 'No'
        ELSE NULL
        END AS timely_response
    FROM
      `seis-732-olivia.cfpb_test.complaints_raw_test`
  ),
  parsed AS (
    SELECT
      *,
      SAFE.PARSE_DATE(
        '%Y-%m-%d', date_received_text) AS date_received,
      SAFE.PARSE_DATE(
        '%Y-%m-%d', date_sent_to_company_text) AS date_sent_to_company
    FROM cleaned
  )
SELECT
  complaint_id,
  date_received,
  date_sent_to_company,
  product,
  sub_product,
  issue,
  sub_issue,
  company_public_response,
  company,
  state,
  zip_code,
  tags,
  submitted_via,
  company_response_to_consumer,
  timely_response,
  1 AS complaint_count,
  CASE
    WHEN timely_response = 'No' THEN 1
    ELSE 0
    END AS late_response_flag,
  CASE
    WHEN timely_response IN ('Yes', 'No') THEN 1
    ELSE 0
    END AS eligible_response_flag,
  CASE
    WHEN
      date_received IS NOT NULL
      AND date_sent_to_company IS NOT NULL
      AND date_sent_to_company >= date_received
      THEN
        DATE_DIFF(
          date_sent_to_company, date_received, DAY)
    ELSE NULL
    END AS days_to_forward,
  CASE
    WHEN date_received_text IS NULL
      THEN 'missing_received_date'
    WHEN date_received IS NULL
      THEN 'malformed_received_date'
    WHEN date_sent_to_company_text IS NULL
      THEN 'missing_sent_date'
    WHEN date_sent_to_company IS NULL
      THEN 'malformed_sent_date'
    WHEN date_sent_to_company < date_received
      THEN 'reversed_date_pair'
    ELSE 'valid'
    END AS date_quality_status,
  date_received_text,
  date_sent_to_company_text
FROM parsed;

-- Validate test Curated before the controlled change

SELECT
  COUNT(*) AS curated_rows,
  COUNT(DISTINCT complaint_id) AS distinct_complaint_ids,
  COUNTIF(complaint_id IS NULL) AS missing_complaint_ids,
  COUNTIF(date_quality_status = 'reversed_date_pair')
    AS reversed_date_pairs,
  SUM(late_response_flag) AS late_responses,
  SUM(eligible_response_flag) AS eligible_responses
FROM
  `seis-732-olivia.cfpb_test.complaints_curated_test`;

-- Observed original results:
-- Curated rows: 19028339
-- Distinct complaint IDs: 19028339
-- Missing complaint IDs: 0
-- Reversed date pairs: 7050
-- Late responses: 113609
-- Eligible responses: 19028339

-- Verify selected complaint after each rebuild

SELECT
  complaint_id,
  timely_response,
  late_response_flag,
  eligible_response_flag
FROM
  `seis-732-olivia.cfpb_test.complaints_curated_test`
WHERE
  complaint_id = '28731440';

-- Observed original: Yes, 0, 1
-- Observed after update: No, 1, 1
-- Observed after restoration: Yes, 0, 1

-- Rebuild this table after changing or restoring
-- the numeric indicator in the test Raw table.
-- Next, executing 10_serving_test.sql.
