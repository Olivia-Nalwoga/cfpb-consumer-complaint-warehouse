
-- P3: Product classification profiling and reporting mapping
-- Mapping version: v1

-- Profile original product classifications

SELECT
    product,
    COUNT(*) AS complaint_count,
    MIN(date_received) AS earliest_date,
    MAX(date_received) AS latest_date
FROM `seis-732-olivia.cfpb_curated.complaints_curated`
GROUP BY product
ORDER BY complaint_count DESC;

-- Profile product and sub-product combinations

SELECT
    product,
    sub_product,
    COUNT(*) AS complaint_count,
    MIN(date_received) AS earliest_date,
    MAX(date_received) AS latest_date
FROM `seis-732-olivia.cfpb_curated.complaints_curated`
GROUP BY product, sub_product
ORDER BY product, complaint_count DESC;

-- Create warehouse dataset

CREATE SCHEMA IF NOT EXISTS
    `seis-732-olivia.cfpb_dw`
OPTIONS (location = 'US');

-- Create reporting classification mapping

CREATE OR REPLACE TABLE
    `seis-732-olivia.cfpb_dw.product_reporting_map`
AS

WITH classifications AS (
    SELECT DISTINCT product, sub_product
    FROM `seis-732-olivia.cfpb_curated.complaints_curated`
)

SELECT
    product,
    sub_product,
    'v1' AS mapping_version,

    CASE
        WHEN product = 'Debt or credit management'
            THEN 'Debt and credit management'

        WHEN product IN (
            'Other financial service',
            'Money transfer, virtual currency, or money service',
            'Credit reporting, credit repair services, or other personal consumer reports'
        )
        AND sub_product IN (
            'Debt settlement',
            'Credit repair',
            'Credit repair services'
        )
            THEN 'Debt and credit management'

        WHEN product = 'Consumer Loan'
        AND sub_product IN ('Vehicle loan', 'Vehicle lease')
            THEN 'Vehicle loans and leases'

        WHEN product = 'Vehicle loan or lease'
        AND sub_product = 'Title loan'
            THEN 'Personal and short-term loans'

        WHEN product = 'Vehicle loan or lease'
            THEN 'Vehicle loans and leases'

        WHEN product IN (
            'Consumer Loan',
            'Payday loan',
            'Payday loan, title loan, or personal loan',
            'Payday loan, title loan, personal loan, or advance loan'
        )
            THEN 'Personal and short-term loans'

        WHEN product IN (
            'Credit reporting',
            'Credit reporting or other personal consumer reports',
            'Credit reporting, credit repair services, or other personal consumer reports'
        )
            THEN 'Credit reporting'

        WHEN product IN (
            'Bank account or service',
            'Checking or savings account'
        )
            THEN 'Banking services'

        WHEN product IN (
            'Credit card',
            'Credit card or prepaid card',
            'Prepaid card'
        )
            THEN 'Credit and prepaid cards'

        WHEN product IN (
            'Money transfers',
            'Virtual currency',
            'Money transfer, virtual currency, or money service',
            'Other financial service'
        )
            THEN 'Money transfers and related services'

        WHEN product = 'Debt collection'
            THEN 'Debt collection'

        WHEN product = 'Mortgage'
            THEN 'Mortgage'

        WHEN product = 'Student loan'
            THEN 'Student loans'

        ELSE 'Other or unmapped'

    END AS reporting_product_group

FROM classifications;

-- Validate mapping uniqueness

SELECT
    COUNT(*) AS mapping_rows,
    COUNT(DISTINCT TO_JSON_STRING(
        STRUCT(product, sub_product, mapping_version)
    )) AS distinct_mapping_keys,
    COUNTIF(reporting_product_group = 'Other or unmapped')
        AS unmapped_classifications
FROM `seis-732-olivia.cfpb_dw.product_reporting_map`;

-- Validate join and preserve complaint-level grain

SELECT
    COUNT(*) AS joined_rows,
    COUNT(DISTINCT c.complaint_id) AS distinct_complaint_ids,
    COUNTIF(m.reporting_product_group IS NULL)
        AS unmatched_complaints,
    COUNTIF(m.reporting_product_group = 'Other or unmapped')
        AS unresolved_complaints
FROM `seis-732-olivia.cfpb_curated.complaints_curated` AS c
LEFT JOIN `seis-732-olivia.cfpb_dw.product_reporting_map` AS m
ON c.product IS NOT DISTINCT FROM m.product
AND c.sub_product IS NOT DISTINCT FROM m.sub_product
AND m.mapping_version = 'v1';

-- Profile final reporting groups

SELECT
    m.reporting_product_group,
    COUNT(*) AS complaint_count
FROM `seis-732-olivia.cfpb_curated.complaints_curated` AS c
LEFT JOIN `seis-732-olivia.cfpb_dw.product_reporting_map` AS m
ON c.product IS NOT DISTINCT FROM m.product
AND c.sub_product IS NOT DISTINCT FROM m.sub_product
AND m.mapping_version = 'v1'
GROUP BY m.reporting_product_group
ORDER BY complaint_count DESC;
