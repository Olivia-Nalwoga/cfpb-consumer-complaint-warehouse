# Consumer Financial Complaint Operations & Risk Intelligence Warehouse

**Olivia Nalwoga | MS Data Science**  
University of St. Thomas | SEIS 732 — Data Warehousing | Fall 2026

## Project Overview

This project uses the Consumer Financial Protection Bureau (CFPB) Consumer Complaint Database to develop a reproducible analytical data warehouse in Google BigQuery and an interactive Power BI report.

The project focuses on complaint monitoring, historical product classification, data quality, pipeline reliability, response timeliness, and customer-operations decision support.

## Audience and Business Questions

The intended audience is compliance and customer-operations managers at financial-services organizations.

**Primary question:**

Which comparable financial product groups show changes in monthly complaint volume over time, and where do these patterns suggest a need for further investigation?

**Supporting question:**

How does the late-response rate vary across comparable product groups over time?

## Final Data Product — Power BI

The Executive Overview dashboard uses actual BigQuery Serving results to provide interactive complaint monitoring and analysis.

The report includes:

- Historical monthly complaint volume and composition.
- Interactive 2-year, 5-year, and full-history selections.
- Complaint count and percentage share comparisons.
- Credit reporting complaint concentration.
- Monthly product group rankings.
- Credit reporting trends in 2026.
- Response timeliness and CFPB forwarding efficiency.

**Power BI report:** [Download the interactive Power BI dashboard (.pbix)](powerbi/CFPB_Complaint_Intelligence.pbix)

### Dashboard Preview

![Power BI Executive Overview](powerbi/executive-overview.png)

## Key Findings

Reporting period: December 2011 through October 2026.

| Metric | Result |
|---|---:|
| Total source complaints | 19,028,339 |
| Complaints in reporting period | 18,917,763 |
| October 2026 complaints | 754,226 |
| Comparable product groups | 10 |
| Distinct company labels | 8,211 |
| Timely-response rate | 99.40% |
| Late-response rate | 0.60% |
| Total late responses | 113,609 |
| Average days to forward | 0.59 days |
| Same-day forwarding rate | 94.05% |
| October credit reporting share | 93.5% |

Credit reporting accounted for 704,954 of the 754,226 complaints received in October 2026.

Credit reporting complaint volume increased by approximately 20.1% between August and October 2026.

These findings help managers identify areas of increasing complaint workload and prioritize further investigation.

## Data Source

**Provider:** Consumer Financial Protection Bureau (CFPB)

**Dataset:** Consumer Complaint Database

- [Official CFPB Consumer Complaint Database](https://www.consumerfinance.gov/data-research/consumer-complaints/)
- [Download all complaint data (CSV ZIP)](https://files.consumerfinance.gov/ccdb/complaints.csv.zip)
- [CFPB field reference](https://cfpb.github.io/api/ccdb/fields.html)

The retained source extract contains complaints received between December 1, 2011 and November 9, 2026.

The original source files are stored privately in Google Cloud Storage and loaded into BigQuery.

Incomplete November 2026 data was excluded from the Serving layer to avoid misleading monthly comparisons.

## Tools and Technologies

- Google Cloud Storage
- Google BigQuery
- SQL
- Microsoft Power BI
- DAX
- GitHub
- Dimensional modeling
- Data quality and reconciliation
- Data lineage and pipeline reliability

## Data Warehouse Architecture

```mermaid
flowchart TD
    A[CFPB Consumer Complaint Database] --> B[Google Cloud Storage]
    B --> C[Raw Layer]
    C --> D[Curated Layer]
    D --> E[Versioned Product Mapping]
    D --> F[Monthly Product Serving]
    E --> F
    D --> G[Monthly Company Forwarding]
    F --> H[Power BI Dashboard]
    G --> H
```

### BigQuery Environment

- Google Cloud project: `seis-732-olivia`
- Processing location: `US`

| Layer | Table | Grain |
|---|---|---|
| Raw | cfpb_raw.complaints_raw | One row per complaint |
| Curated | cfpb_curated.complaints_curated | One row per complaint |
| Mapping | cfpb_dw.product_reporting_map | One row per product, sub-product and mapping version |
| Serving | cfpb_serving.monthly_product_response | One row per month and reporting product group |
| Serving | cfpb_serving.monthly_company_forwarding | One row per month and company |

### Raw Layer

The Raw layer preserves the original source records for traceability and reproducibility.

### Curated Layer

The Curated layer standardizes text fields, parses dates, preserves original classifications, and creates complaint counts, response flags and forwarding-duration measures.

The complaint ID remains unique at the complaint grain.

### Serving Layer

The Serving layer aggregates the complaint-level data into analytical tables suitable for Power BI.

The monthly product Serving table contains 1,702 rows.

The monthly company forwarding table contains 213,256 rows.

Both tables represent the same reporting population of 18,917,763 complaints.

The full dimensional star schema was designed during P1. The current implementation uses a direct Curated-to-Serving pipeline with a versioned reporting mapping.

[View proposed dimensional model](docs/model.png)

## Historical Product Classification

One of the major challenges in this project was that CFPB product classifications changed in 2017 and 2023.

Using the original product names directly would reduce the comparability of historical complaint trends.

To address this, I created a separate versioned reporting mapping while preserving the original product and sub-product values.

### Ten Comparable Reporting Groups

1. Banking services
2. Credit and prepaid cards
3. Credit reporting
4. Debt and credit management
5. Debt collection
6. Money transfers and related services
7. Mortgage
8. Personal and short-term loans
9. Student loans
10. Vehicle loans and leases

### Design Decision and Supporting Evidence

The historical Consumer Loan category contained:

| Sub-product classification | Complaints |
|---|---:|
| Vehicle loans | 17,769 |
| Vehicle leases | 2,654 |
| Other consumer loans | 11,136 |
| Total | 31,559 |

Mapping the entire Consumer Loan category to vehicle loans and leases would have incorrectly classified 11,136 complaints.

I therefore used both product and sub-product classifications where necessary.

The final mapping preserved all complaint records without introducing duplicate, unmatched or unresolved complaints in the retained extract.

[View product mapping SQL](sql/05_product_mapping.sql)

## Business Rules and Metric Definitions

| Measure | Definition |
|---|---|
| Complaint count | One count per complaint |
| Late response | Timely response equals No |
| Eligible response | Timely response equals Yes or No |
| Late-response rate | Total late responses divided by total eligible responses |
| Timely-response rate | One minus the late-response rate |
| Days to forward | Date sent to company minus date received |
| Average days to forward | Total valid forwarding days divided by valid forwarding records |
| Same-day forwarding rate | Same-day records divided by valid forwarding records |

Missing or reversed date pairs are excluded from forwarding-duration calculations but retained in complaint counts.

Rates and averages are calculated using their underlying numerators and denominators rather than averaging individual percentages.

## Data Quality and Validation

| Validation check | Observed result |
|---|---|
| Raw rows | 19,028,339 |
| Curated rows | 19,028,339 |
| Duplicate complaint IDs | 0 |
| Missing complaint IDs | 0 |
| Unmatched mapping records | 0 |
| Duplicate product Serving keys | 0 |
| Incomplete November complaints excluded | 110,576 |
| Final reporting complaints | 18,917,763 |
| Valid forwarding records | 18,910,713 |
| Invalid forwarding records | 7,050 |

An independent reconciliation of October 2026 complaint counts returned 754,226 complaints in both Curated and Serving, with a difference of zero.

### P4 Validation Evidence

- [Company forwarding validation](evidence/p4-company-forwarding-validation.png)
- [Product and company Serving reconciliation](evidence/p4-serving-reconciliation%20%281%29.png)

Both Serving tables reconcile to 18,917,763 complaints,
113,609 late responses and 18,917,763 eligible responses.

## Data Lineage — Check One Number

I selected October 2026 student loan complaints to verify the late-response rate.

The original timely_response field was standardized in Curated and used to derive the late-response and eligible-response flags.

These flags were aggregated in Serving.

| Measure | Result |
|---|---:|
| Student loan complaints | 1,359 |
| Eligible responses | 1,359 |
| Late responses | 71 |
| Late-response rate | 5.2244% |

Calculation:

71 / 1,359 × 100 = 5.2244%

This demonstrates how a Serving result can be traced back to the original source field and transformation logic.

[View Serving validation SQL](sql/07_serving_checks.sql)

## Pipeline Reliability — Trace One Change

I performed a controlled change experiment using an isolated test dataset.

I changed one response indicator from timely to late, rebuilt the affected downstream tables, and then restored the original value.

| Measure | Original | Changed | Restored |
|---|---:|---:|---:|
| Complaint count | 1,359 | 1,359 | 1,359 |
| Eligible responses | 1,359 | 1,359 | 1,359 |
| Late responses | 71 | 72 | 71 |
| Late-response rate | 5.2244% | 5.2980% | 5.2244% |

The observed results matched the predicted changes.

During testing, downstream physical tables initially retained stale values. Rebuilding Curated and Serving individually in dependency order resolved the mismatch.

A final comparison confirmed that the restored Serving output matched the original baseline exactly.

The original production data was not modified during this experiment.

A same-input rerun also produced identical Serving results with no duplicate Serving keys.

- [Same-input rerun check](sql/08_rerun_check.sql)
- [Controlled change and restoration](sql/11_change_restore_checks.sql)

## Reproducibility and Refresh Instructions

The warehouse uses a fixed source extract with reporting coverage through October 2026.

### Warehouse execution order

1. Verify the retained Raw input using `02_ingest.sql`.
2. Rebuild Curated using `03_curate.sql`.
3. Run acceptance checks using `04_acceptance.sql`.
4. Build the reporting mapping using `05_product_mapping.sql`.
5. Build monthly product Serving using `06_serving.sql`.
6. Run Serving reconciliation checks using `07_serving_checks.sql`.
7. Rebuild the monthly company forwarding Serving table using [12_monthly_company_forwarding.sql](sql/12_monthly_company_forwarding.sql).
8. Refresh the Power BI report.

### Power BI Refresh

The report uses the Google BigQuery connector in Import mode.

After rebuilding the Serving tables, open the Power BI report and select Home > Refresh.

Verify the refreshed KPI values against the BigQuery validation queries.

For a newer source extract, review the product mapping and update the reporting cutoff consistently before rebuilding the Serving tables.

The report is not a live, automatically refreshed product.

**Last successful Power BI refresh:** December 17, 2026.

## Limitations

- Complaint volume represents published complaint activity, not company failure rates.
- Complaint counts are not adjusted for company size or market share.
- Recent response rates may change as additional responses become available.
- Historical mapping improves comparability but cannot eliminate all changes in classification meaning.
- The CFPB dataset does not include an actual company response date.
- Average forwarding duration measures CFPB receipt-to-company routing time, not company response time.
- The current implementation uses a fixed extract and a manual refresh process.

## Future Improvements

- Expand company-level response investigation in Power BI.
- Add more detailed product and sub-product analysis.
- Implement the full proposed dimensional warehouse model.
- Automate data ingestion, transformations and report refreshes.
- Expand data quality monitoring and automated validation.

## AI and Tool Accountability

AI tools assisted with SQL development, troubleshooting, DAX calculations, dashboard design and documentation.

I verified analytical results by executing SQL in BigQuery, comparing Raw and Curated counts, checking mapping completeness, reconciling Serving totals and performing controlled change and restoration tests.

## Project Documentation

| Milestone | Documentation |
|---|---|
| P0 — Need, Audience and Feasibility | [P0 Feasibility Report](docs/p0-feasibility.md) |
| P1 — Grain, Model, History and Pipeline | [P1 Plan](docs/p1-plan.md) |
| P2 — Ingestion and Curation | [P2 Build](docs/p2-build.md) |
| P3 — Serving, Reliability and Lineage | [P3 Documentation](docs/p2-build.md#p3--serving-reliability-quality--lineage) |
| P4 — Final Data Product | Power BI Executive Overview |

### Additional Resources

- [SQL transformation scripts](sql/)
- [Feasibility evidence](evidence/p0-feasibility-results.md)
- [Dimensional model](docs/model.png)

## Important Note

This repository contains code, documentation, models and summarized analytical evidence.

Raw CFPB source data, downloaded extracts and credentials are intentionally excluded.

This is an independent academic project and is not an official CFPB report.

## Author

**Olivia Nalwoga**

MS Data Science  
University of St. Thomas  
SEIS 732 — Data Warehousing  
Fall 2026
