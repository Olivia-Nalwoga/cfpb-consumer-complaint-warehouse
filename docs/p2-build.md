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
