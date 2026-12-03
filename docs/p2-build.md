# P2 — Working Ingestion, Curation & Acceptance Checks

## 1. Establish the input and run ingestion

### Audience and primary analytical question

The primary audience is a compliance or customer-operations manager at a financial-services organization.

The primary analytical question is which comparable product groups show changes in monthly complaint volume over time and where these changes may require further investigation.

A supporting question is how the late-response rate changes across reporting product groups over time.

P2 builds and verifies the Source-to-Raw-to-Curated path needed to support these questions. There are no changes to the approved source or intended complaint grain from P1.

### Source identification and Raw setup

The source is the Consumer Financial Protection Bureau (CFPB) Consumer Complaint Database identified and approved in P0.

- [Official CFPB source](https://www.consumerfinance.gov/data-research/consumer-complaints/)
- [Direct CSV ZIP download](https://files.consumerfinance.gov/ccdb/complaints.csv.zip)
- [CFPB field documentation](https://cfpb.github.io/api/ccdb/fields.html)
- Google Cloud Storage bucket: `seis-732-olivia-cfpb`
- Google Cloud project: `seis-732-olivia`
- Raw dataset: `cfpb_raw`
- Raw table: `seis-732-olivia.cfpb_raw.complaints_raw`
- Processing location: `US`

I selected the official CFPB CSV download because the existing BigQuery public dataset was not current enough for this project.

### Source-to-Raw ingestion process

The original ingestion process established in P0 was:

1. Download the official `complaints.csv.zip` file from the CFPB website.
2. Retain the original ZIP file in the private Google Cloud Storage bucket.
3. Extract `complaints.csv` and upload it to the same bucket.
4. Load the CSV into the BigQuery Raw table.
5. Verify the row count, complaint identifiers, and date coverage.

The original ZIP file was approximately 364.6 MB, and the extracted CSV was approximately 5.8 GB.

P2 reuses the existing Raw table instead of downloading or loading a newer version of the source.

The existing Raw input can be verified using [`sql/02_ingest.sql`](../sql/02_ingest.sql).

### Observed Raw results

| Check | Observed result |
|---|---:|
| Total Raw rows | 19,028,339 |
| Distinct complaint IDs | 19,028,339 |
| Missing complaint IDs | 0 |
| Earliest received date | 2011-12-01 |
| Latest received date | 2026-11-09 |

One Raw row represents one published consumer complaint, identified by `complaint_id`.

The CFPB database changes over time, so downloading a new version may produce different results. Reproducing this build with the same counts requires using the retained original extract.

## 2. Build Curated at the intended grain

The Curated table is created using [`sql/03_curate.sql`](../sql/03_curate.sql).

- Curated dataset: `cfpb_curated`
- Curated table: `seis-732-olivia.cfpb_curated.complaints_curated`

### Grain and transformation rules

One Curated row represents one consumer complaint, identified by `complaint_id`.

The Curated build applies the following rules:

- Trim text fields and convert empty strings to NULL.
- Convert received and sent-to-company dates into DATE values using safe parsing.
- Preserve the original product and sub-product classifications for the reporting-group mapping planned in P3.
- Preserve ZIP codes as text to avoid losing leading zeros.
- Create `complaint_count` with a value of 1 for each complaint.
- Create `late_response_flag` and `eligible_response_flag` from `timely_response`.
- Calculate `days_to_forward` only when both dates are valid and the sent-to-company date is not earlier than the received date.
- Retain date-quality information to identify problematic date records.

I did not remove complaint records with reversed date pairs because those complaints are still part of the complaint population. Instead, the affected forwarding-duration values are treated as NULL.

### Observed Curated results

| Check | Observed result |
|---|---:|
| Raw rows | 19,028,339 |
| Curated rows | 19,028,339 |
| Distinct Curated complaint IDs | 19,028,339 |
| Missing complaint IDs | 0 |
| Reversed date pairs | 7,050 |

The Raw and Curated row counts match, and every complaint ID remains unique. This confirms that the Curated build preserves the intended complaint-level grain.

These transformations prepare the data for monthly complaint-volume analysis and late-response-rate reporting without changing the original complaint classifications.

The response-flag field trace and acceptance checks are documented in Section 3 below.


## 3. Run and interpret two acceptance checks

The executable acceptance checks are stored in
[`sql/04_acceptance.sql`](../sql/04_acceptance.sql).

| Risk and affected result | Check code | Expected result and why | Observed result | Interpretation or action |
|---|---|---|---|---|
| Curation could duplicate complaints, remove records, or break the one-row-per-complaint grain. This would inflate or reduce complaint counts in later reporting. | `sql/04_acceptance.sql` — Check 1 | Raw and Curated row counts should match, missing complaint IDs should equal 0, and repeated complaint-ID groups should equal 0. | Raw rows = 19,028,339; Curated rows = 19,028,339; missing complaint IDs = 0; repeated complaint-ID groups = 0. | The Curated build preserved all complaint rows and maintained the intended one-row-per-`complaint_id` grain. No corrective action was required. |
| Incorrect response-flag logic could misstate the planned late-response rate. | `sql/04_acceptance.sql` — Check 2 | The number of Raw records with `timely_response = 'No'` should equal the sum of `late_response_flag`. The Raw count of `Yes` or `No` responses should equal the sum of `eligible_response_flag`. | Raw late count = 113,609; Curated late count = 113,609; Raw eligible count = 19,028,339; Curated eligible count = 19,028,339. Both reconciliation checks returned TRUE. | The Curated response flags exactly reconcile to the Raw source values, so the transformation preserves the meaning needed for the planned late-response-rate measure. |

### Field / measure trace

The source field `timely_response` is preserved from the CFPB extract in
`cfpb_raw.complaints_raw`.

In Curated, it is trimmed and used to create:

- `late_response_flag = 1` when `timely_response = 'No'`
- `eligible_response_flag = 1` when `timely_response` is either `Yes` or `No`

The acceptance check observed 113,609 late-response records and
19,028,339 eligible-response records, and both counts reconciled exactly
between Raw and Curated.

In P3, these fields are planned to support:

`late-response rate = SUM(late_response_flag) / SUM(eligible_response_flag)`

grouped by completed received month and comparable reporting product group.

## 4. Make the run reproducible and record the next step

The P2 build uses the following execution order:

1. Verify the existing CFPB Raw input using [`sql/02_ingest.sql`](../sql/02_ingest.sql).
   The Raw input is stored in `seis-732-olivia.cfpb_raw.complaints_raw`.

2. Run [`sql/03_curate.sql`](../sql/03_curate.sql).
   This recreates `seis-732-olivia.cfpb_curated.complaints_curated`
   from the current Raw input.

3. Review the Curated verification results:
   - Curated rows = 19,028,339
   - Distinct complaint IDs = 19,028,339
   - Missing complaint IDs = 0
   - Reversed date pairs = 7,050

4. Run [`sql/04_acceptance.sql`](../sql/04_acceptance.sql).

5. Compare the observed acceptance-check results with the expected results
   documented in this build note.

The Raw table must already exist before the Curated build runs. The Curated script
uses `CREATE OR REPLACE TABLE`, so rerunning it replaces the Curated table using the
current Raw input. The acceptance checks do not modify data; they only inspect and
reconcile Raw and Curated results.

### Main limitation

This P2 build validates the complaint-level Raw-to-Curated path, but it does not yet
create the dimensional model, the comparable reporting product-group mapping, or the
final Serving output.

The original CFPB product and sub-product values are preserved in Curated because the
source classification structure changes over time. Cross-period reporting harmonization
will be implemented later rather than overwriting the original classifications.

### Next P3 step

The next P3 step is to build the warehouse dimensions and `fact_complaint`, implement
the reporting product-group mapping, and create the Serving output for monthly complaint
volume and late-response rate. P3 will also test same-input reruns, changed input, and
the reporting effect of historical classification changes.

### AI/tool assistance

AI assistance was used to help organize the SQL and documentation. All SQL was run in
BigQuery, and the row counts and reconciliation results reported here were checked
against the actual project tables.


---

# P3 — Serving, Reliability, Quality & Lineage

## Part 1: Build a Serving output

### Audience and purpose

The Serving output supports the audience and analytical
questions established in P2: monthly complaint volumes
and late-response rates across comparable product groups.

### Reporting classification mapping

The original CFPB product classifications changed over time,
particularly in 2017 and 2023. I created a separate versioned
reporting mapping to improve historical comparability while
preserving the original product and sub-product values.

Mapping table:
`seis-732-olivia.cfpb_dw.product_reporting_map`

Mapping version: v1.

One important design decision concerned the historical
Consumer Loan classification.

| Classification | Complaint count |
|---|---:|
| Vehicle loan | 17,769 |
| Vehicle lease | 2,654 |
| Other consumer-loan sub-products | 11,136 |
| Total | 31,559 |

Only 20,423 complaints belonged to vehicle loans and leases.
Mapping the entire Consumer Loan category to vehicle loans
would have incorrectly classified 11,136 complaints.

The reporting mapping creates 10 comparable analytical
product groups.

### Mapping validation

| Check | Observed result |
|---|---:|
| Joined complaint rows | 19,028,339 |
| Distinct complaint IDs | 19,028,339 |
| Unmatched complaints | 0 |
| Unresolved complaints | 0 |

The mapping join preserved the complaint-level grain
without dropping or duplicating complaint records.

SQL: [Product mapping](../sql/05_product_mapping.sql)

### Serving output and grain

BigQuery Serving table:

`seis-732-olivia.cfpb_serving.monthly_product_response`

One row represents one completed received calendar month
and one comparable reporting product group.

The Serving columns are:

- complaint_month
- reporting_product_group
- complaint_count
- late_response_count
- eligible_response_count
- late_response_rate

The table aggregates complaint-level Curated records through
the versioned reporting mapping.

The current implementation uses a direct Curated-to-Serving
path through the mapping. The full dimensional model
proposed in P1 has not yet been implemented.

### Reporting-period decision

The retained extract ends on November 9, 2026.
Serving uses a fixed cutoff of November 1, 2026,
to prevent incomplete monthly data from being
misinterpreted as declining complaint volume.

### Observed Serving results

| Measure | Observed result |
|---|---:|
| Serving rows | 1,702 |
| Distinct Serving keys | 1,702 |
| Duplicate Serving keys | 0 |
| Reporting product groups | 10 |
| Total complaints | 18,917,763 |
| Earliest month | December 2011 |
| Latest month | October 2026 |

Example monthly complaint volumes:

| Month | Reporting group | Complaints |
|---|---|---:|
| August 2026 | Credit reporting | 586,806 |
| September 2026 | Credit reporting | 609,623 |
| October 2026 | Credit reporting | 704,954 |

The results show increasing credit-reporting complaint
volume between August and October 2026.

This pattern could warrant further investigation by the
intended audience.

SQL: [Serving transformation](../sql/06_serving.sql)

## Part 2: Quality and traceability

### Independent quality check

I selected the total October 2026 complaint count as
an important Serving measure.

I independently calculated the expected number using
COUNT(*) against the Curated complaint records and
compared it with SUM(complaint_count) in Serving.

| Measure | Result |
|---|---:|
| Expected complaint count | 754,226 |
| Observed complaint count | 754,226 |
| Difference | 0 |
| Check passed | TRUE |

The expected and observed results reconcile exactly.

This confirms that the October Serving aggregation
preserves the upstream complaint volume.

### Additional quality check

I also investigated the difference between the complete
Curated complaint count and the Serving complaint count.

| Measure | Result |
|---|---:|
| Total Curated complaints | 19,028,339 |
| Missing received dates | 0 |
| Excluded incomplete-period complaints | 110,576 |
| Expected Serving complaints | 18,917,763 |
| Observed Serving complaints | 18,917,763 |
| Difference | 0 |
| Check passed | TRUE |

The difference is fully explained by the intentional
exclusion of incomplete November 2026 data.

No complaints were excluded because of missing
received dates.

SQL: [Independent quality checks](../sql/07_serving_checks.sql)

### Extended lineage from P2 to Serving

The Raw field timely_response is standardized in Curated.

Curated creates:

- late_response_flag = 1 when timely_response is No.
- eligible_response_flag = 1 when timely_response is Yes or No.
- complaint_count = 1 for each complaint.

Serving groups the complaint records by received calendar
month and comparable reporting product group.

The Serving calculations are:

- complaint_count = SUM(Curated complaint_count)
- late_response_count = SUM(Curated late_response_flag)
- eligible_response_count = SUM(Curated eligible_response_flag)
- late_response_rate = SAFE_DIVIDE(
  late_response_count, eligible_response_count)

For example, the October 2026 Student loans reporting
group contains 71 late responses and 1,359 eligible
responses.

The resulting late-response rate is:

71 / 1,359 x 100 = 5.2244%.

This connects the final analytical measure to the
original Raw response field.

## Part 3: Reliability and controlled change

### Same-input pipeline rerun

I saved the original Serving output in:

`seis-732-olivia.cfpb_serving.serving_baseline`

I reran the pipeline using the same retained input,
curation rules, mapping and reporting cutoff.

I compared all Serving columns using EXCEPT DISTINCT
in both directions.

| Check | Observed result |
|---|---:|
| Baseline Serving rows | 1,702 |
| Rerun Serving rows | 1,702 |
| After minus before | 0 |
| Before minus after | 0 |
| Duplicate Serving keys | 0 |

The same-input rerun produced identical Serving rows
and values without introducing duplicate keys.

SQL: [Same-input reliability check](../sql/08_rerun_check.sql)

### Isolated test input

The original CFPB timely_response field is categorical.
To conduct a numeric UPDATE, I created an isolated
test copy of Raw with an additional response indicator.

The numeric representation is:

- 0 = Yes
- 1 = No
- NULL = Unknown

The test Curated transformation interprets this indicator
before applying the original response-flag calculations.

The test objects are:

- `seis-732-olivia.cfpb_test.complaints_raw_test`
- `seis-732-olivia.cfpb_test.complaints_curated_test`
- `seis-732-olivia.cfpb_test.monthly_product_response_test`

Before making the change, I verified that the test
pipeline reproduced the original Serving results.

| Baseline comparison | Result |
|---|---:|
| Test minus original | 0 |
| Original minus test | 0 |
| Serving rows | 1,702 |
| Complaint count | 18,917,763 |
| Late responses | 113,609 |
| Eligible responses | 18,917,763 |

### Numeric UPDATE experiment

I selected complaint ID 28731440.

Complaint details:

- Received date: October 1, 2026
- Product: Student loan
- Sub-product: Federal student loan servicing
- Original response: Yes
- Original numeric response indicator: 0

I used UPDATE to change the response indicator from
0 to 1 in the test input table.

I predicted that the October Student loans late-response
count would increase from 71 to 72 while complaint
volume and eligible responses remained unchanged.

I rebuilt the test Curated and Serving tables.

### Before, after and restored results

| Measure | Original | Changed | Restored |
|---|---:|---:|---:|
| Raw response indicator | 0 | 1 | 0 |
| Curated late-response flag | 0 | 1 | 0 |
| Serving complaint count | 1,359 | 1,359 | 1,359 |
| Serving late-response count | 71 | 72 | 71 |
| Serving eligible responses | 1,359 | 1,359 | 1,359 |
| Serving late-response rate | 5.2244% | 5.2980% | 5.2244% |

The observed change matched the predicted result.

A comparison against the baseline identified exactly
one affected Serving row: October 2026, Student loans.

### Reliability risk and investigation

During the update and restoration experiments,
downstream tables initially retained stale values.

During restoration, Raw returned to 0 while Curated
retained a late-response flag of 1 and Serving retained
72 late responses.

I diagnosed the mismatch by tracing the complaint across
all three layers. Rebuilding Curated and Serving
individually in dependency order resolved the mismatch.

The precise cause of the earlier unsuccessful rebuild
attempts was not established. The experiment demonstrates
the risk of stale downstream tables and the importance
of verifying each rebuild.

### Restoration and verification

I restored the test input from 1 to 0 using UPDATE,
then rebuilt test Curated and Serving.

The original values were recovered, as shown in the
before, after and restored results table above.

I then compared the entire restored Serving output
against the original baseline.

| Final restoration check | Observed result |
|---|---:|
| Restored minus baseline | 0 |
| Baseline minus restored | 0 |
| Restored Serving rows | 1,702 |
| Duplicate Serving keys | 0 |
| Restored complaint count | 18,917,763 |
| Restored late-response count | 113,609 |
| Restored eligible responses | 18,917,763 |

The final restored Serving output matches the original
baseline exactly.

The original production input was not modified during
the controlled experiment.

SQL:

- [Test Curated transformation](../sql/09_curate_test.sql)
- [Test Serving transformation](../sql/10_serving_test.sql)
- [Numeric change and restoration](../sql/11_change_restore_checks.sql)

## Updated pipeline run order

### Production pipeline

1. Verify retained Raw input using `02_ingest.sql`.
2. Rebuild Curated using `03_curate.sql`.
3. Execute acceptance checks using `04_acceptance.sql`.
4. Build and validate the reporting mapping using
   `05_product_mapping.sql`.
5. Build Serving using `06_serving.sql`.
6. Execute independent quality checks using
   `07_serving_checks.sql`.

### Same-input reliability experiment

1. Save the original Serving baseline using the first
   section of `08_rerun_check.sql`.
2. Rerun the production pipeline using the same input.
3. Execute the comparison section of `08_rerun_check.sql`.
4. Do not overwrite the original baseline after rerunning.

### Controlled numeric change experiment

1. Create the isolated test input using Section 1 of
   `11_change_restore_checks.sql`.
2. Execute `09_curate_test.sql`.
3. Execute `10_serving_test.sql`.
4. Verify test baseline equivalence using Section 2.
5. Record original values using Section 3.
6. Apply the numeric UPDATE using Section 4.
7. Rebuild test Curated and test Serving in that order.
8. Repeat the trace query in Section 3.
9. Identify affected Serving rows using Section 5.
10. Restore the original input using Section 6.
11. Rebuild test Curated and test Serving in that order.
12. Repeat the trace query in Section 3.
13. Verify complete restoration using Section 7.

Execute the numbered sections separately rather than
running the complete change-and-restore file at once.

## Limitations and next steps

The pipeline uses a fixed CFPB extract rather than
a continuously refreshed source.

The comparable reporting groups improve consistency,
but changes in classification scope may still affect
historical comparisons.

Although incomplete November data was excluded,
reporting delays and the time available for companies
to respond may still influence recent results.

Complaint counts are not adjusted for company size
or market share and should not be interpreted as
direct measures of company performance.

The proposed next data product is an interactive
complaint-monitoring dashboard showing monthly
complaint volumes, comparable product groups and
late-response trends.

## AI/tool assistance

AI assistance was used to help develop SQL,
diagnose refresh issues and organize documentation.

The reported results were obtained by executing the
queries in BigQuery and inspecting the observed outputs.

