# SkyPoints ETL Pipeline

## 1. Project Overview

SkyPoints ETL is a data engineering project designed to process airline loyalty member profiles and mileage redemption transactions using Python and Snowflake.

The solution processes two daily source feeds:

- **Member Profile Feed:** Excel workbooks and flat-file records containing member information.
- **Redemption Feed:** Semi-structured JSON containing mileage redemption transactions from partner airlines.

The pipeline follows a layered architecture:

**RAW → STAGING → TARGET**

It includes source normalization, data validation, derived attributes, country-specific routing, redemption transaction processing, rejection auditing, and reconciliation.

The solution is designed with scalability, data quality, traceability, and repeatable processing in mind.

## 2. Architecture

```text
             SOURCE SYSTEM
                   |
          ---------------------
          |                   |
     Excel Files          Flat Files
          |                   |
          ------ Python ETL ---
                   |
                JSONL
                   |
                   v
             SNOWFLAKE RAW
                   |
                   v
           SNOWFLAKE STAGING
                   |
        -------------------------
        |                       |
 Member Transformation    Redemption
        |                 Transformation
        |                       |
 Validation               Validation
        |                       |
 Rejection Audit           Redemption STG
        |
        v
    COUNTRY ROUTING
        |
  -------------------------------
  |       |       |       |      |
 AUS     IND     USA     PHIL   CAN
  |       |       |       |      |
  -------------------------------
          |
     TARGET TABLES
          |
    UNIFIED MEMBER VIEW
          |
   REDEMPTION-TO-MEMBER JOIN
          |
     RECONCILIATION
```

## 3. Project Structure

```text
Incubyte/
├── data/
│   ├── raw/             # Source files and generated JSONL
│   └── samples/
│       └── members_sample.txt
│
├── python/
│   ├── excel_to_json.py
│   ├── flat_file_to_json.py
│   └── validate_flat_file.py
│
├── sql/
│   ├── 01_database_setup.sql
│   ├── 02_raw_tables.sql
│   ├── 03_staging_tables.sql
│   ├── 04_target_tables.sql
│   ├── 05_member_transformation.sql
│   ├── 06_member_rejection_audit.sql
│   ├── 07_country_routing.sql
│   ├── 08_redemption_transformation.sql
│   ├── 09_redemption_validation.sql
│   ├── 10_member_reconciliation.sql
│   └── 11_unified_member_view.sql
│
├── tests/
│   └── test_flat_file_parser.py
│
├── .gitignore
└── README.md
```

## 4. Technology Stack

- Python
- Pandas
- OpenPyXL
- JSON Lines (JSONL)
- Snowflake SQL
- Snowflake VARIANT
- LATERAL FLATTEN
- SQL MERGE
- Python unittest
- Git and GitHub

## 5. Input Data

### 5.1 Excel Workbooks

The pipeline processes three country-specific Excel workbooks:

- `IND.xlsx`
- `USA.xlsx`
- `AUS.xlsx`

Each workbook has a different source column structure.

The Python transformation scripts normalize these source structures into JSONL records.

### 5.2 Flat File

Sample input:

`data/samples/members_sample.txt`

The file contains:

- Header records (`H`)
- Detail records (`D`)

The parser validates record types, header structure, field counts, and duplicate headers.

It uses temporary output files to prevent incomplete output from being published.

### 5.3 Redemption JSON

The partner airline supplies semi-structured JSON containing:

- Member ID
- Feed date
- Redemption transaction ID
- Transaction date
- Partner
- Miles redeemed
- Transaction status

A single JSON document can contain multiple redemption transactions.

## 6. Python ETL Execution

Run the following commands from the project root.

### Step 1: Convert Excel files to JSONL

```bash
python python/excel_to_json.py
```

Expected outputs:

- `data/raw/json/IND_members.jsonl`
- `data/raw/json/USA_members.jsonl`
- `data/raw/json/AUS_members.jsonl`

### Step 2: Convert flat file to JSONL

```bash
python python/flat_file_to_json.py
```

Expected output:

- `data/raw/json/flat_file_members.jsonl`

### Step 3: Validate flat-file JSONL

```bash
python python/validate_flat_file.py
```

### Step 4: Run automated tests

```bash
python -m unittest discover -s tests -v
```

The parser test suite previously passed eight unit tests.

## 7. Snowflake Database Design

The database is organized into three schemas:

- `SKYPOINTS_DB.RAW`
- `SKYPOINTS_DB.STAGING`
- `SKYPOINTS_DB.TARGET`

### RAW Layer

Stores original source records in semi-structured VARIANT columns, along with ingestion metadata.

Main tables:

- `RAW.MEMBER_RAW`
- `RAW.REDEMPTION_RAW`

### STAGING Layer

Contains normalized and validated records.

Main tables:

- `STAGING.MEMBER_STG`
- `STAGING.REDEMPTION_STG`
- `STAGING.MEMBER_REJECTED`

### TARGET Layer

Contains country-specific member tables:

- `TARGET.MEMBER_AUS`
- `TARGET.MEMBER_INDIA`
- `TARGET.MEMBER_USA`
- `TARGET.MEMBER_PHIL`
- `TARGET.MEMBER_CAN`

A unified view, `TARGET.ALL_MEMBERS_VW`, provides logical access to members across all five country tables.

## 8. Member Transformation and Validation

### 8.1 Source Normalization

The member transformation handles four source formats:

- Australia Excel
- India Excel
- USA Excel
- Flat-file JSONL

Source-specific column mappings and date formats are normalized into a common staging structure.

Country aliases are standardized for routing. For example:

`AU → AUS`

The original source country value is retained separately.

### 8.2 Derived Attributes

Two additional attributes are calculated:

**AGE**

Calculated using DOB and the current date, accounting for whether the member's birthday has occurred in the current year.

**STALE_MEMBER**

Set to TRUE when the number of days since the last flight exceeds 90.

If DOB or Flight Date is unavailable, the corresponding derived value remains NULL.

### 8.3 Mandatory Field Validation

Based on the source specification, the mandatory fields are:

| Field            | Mandatory |
| ---------------- | --------- |
| Member Name      | Yes       |
| Member ID        | Yes       |
| Enrollment Date  | Yes       |
| Last Flight Date | No        |
| Tier Code        | No        |
| Agent Name       | No        |
| State            | No        |
| Country          | No        |
| Post Code        | No        |
| DOB              | No        |
| Active Member    | No        |

Additional checks include:

- Duplicate member-name detection.
- Date parsing and validity checks.
- Country normalization.
- Country-routing eligibility.

Member Name uniqueness is currently interpreted at the country level. This is a documented assumption because the assignment does not specify the uniqueness scope.

Records that fail validation are marked REJECTED and retained in the rejection audit table.

The rejection audit uses MERGE to avoid duplicate audit entries when validation is rerun.

## 9. Country-Specific Routing

Validated records are routed according to their normalized country code.

| Country Code | Target Table |
| ------------ | ------------ |
| AUS          | MEMBER_AUS   |
| IND          | MEMBER_INDIA |
| USA          | MEMBER_USA   |
| PHIL         | MEMBER_PHIL  |
| CAN          | MEMBER_CAN   |

The routing process uses SQL MERGE operations to support repeatable processing.

`RAW_ID` is used as the source-record lineage key.

### Change-Aware MERGE Processing

The country-routing MERGE operations use null-safe comparisons to detect changes in source attributes.

- **Conditional updates:** Existing target records are updated only when one or more source attributes change.
- **Timestamp preservation:** CREATED_AT remains unchanged for existing records.
- **Accurate update tracking:** UPDATED_AT is refreshed only when an actual source-data change occurs.
- **Idempotent processing:** Reprocessing unchanged staging records results in zero inserts and zero updates.
- **Source lineage:** RAW_ID remains the merge key for identifying individual source records.

The implementation was tested by rerunning the routing process with unchanged data and by temporarily changing a member's tier code. Both scenarios produced the expected results.

### Latest Record Wins: Design Limitation

The assignment requires the latest member record to win when a member moves between countries.

The supplied sample feeds do not provide a reliable global member identifier or authoritative source update timestamp.

Additionally, Member ID values are reused across different countries for different people.

Therefore, the current implementation does not claim to solve cross-country member identity resolution or fully implement latest-record-wins migration.

A production implementation would require:

- A globally unique member identifier.
- An authoritative source update timestamp or sequence.
- Deterministic conflict-resolution rules.
- A process to remove or deactivate the previous country assignment when a member migrates.

These source-system requirements are documented rather than replaced with unreliable assumptions.

## 10. Redemption JSON Processing

The redemption JSON feed is stored in the RAW layer using Snowflake VARIANT.

Snowflake `LATERAL FLATTEN` is used to expand the nested redemption array into individual transaction records.

Each flattened transaction contains:

- Member ID
- Feed date
- Transaction ID
- Transaction date
- Partner
- Miles redeemed
- Transaction status
- Source lineage information

A MERGE operation uses the raw document ID and transaction ID to support repeatable staging loads.

### Redemption Validation

The redemption validation process checks:

- Mandatory member and transaction identifiers.
- Valid feed and transaction dates.
- Transaction ID uniqueness.
- Non-negative miles redeemed.
- Transaction date not later than feed date.
- Partner availability.

Business transaction status is kept separate from data validation status.

For example:

- `STATUS = COMPLETED`
- `VALIDATION_STATUS = VALID`

These fields represent different concepts.

### Redemption Pipeline Hardening

The redemption transformation includes additional safeguards for data quality and repeatable processing.

- **Source array index tracking:** Each flattened transaction retains its original JSON array position.
- **Duplicate preservation:** Duplicate transaction IDs are not silently discarded during transformation.
- **Duplicate validation:** All occurrences of duplicate transaction IDs are marked REJECTED.
- **Change-aware MERGE:** Existing staging records are updated only when source transaction attributes change.
- **Validation status preservation:** Unchanged records retain their previous validation status. Changed records are reset to PENDING for revalidation.
- **Idempotency:** Repeated processing of unchanged source documents does not create additional staging records.

These behaviors were verified using the supplied sample transactions and a separate synthetic duplicate-transaction test.

- **Uniqueness assumption:** Transaction IDs are assumed to be globally unique across all redemption feeds.
- **Source ordering assumption:** The source array index is used to identify each transaction within a raw document; the array ordering must remain stable for that document.

### Joining Redemption Transactions to Members

The unified member view provides a common access point for all country-specific member tables.

Redemption transactions are joined to member profiles using Member ID.

A left join is used to preserve transactions even when the corresponding member profile cannot be identified.

The implementation also checks whether the join produces:

- A unique match.
- An unmatched transaction.
- An ambiguous match.

Member ID is not assumed to be globally unique.

## 11. Scalability and Production Design

The assignment describes a workload involving billions of records every day.

The current implementation demonstrates the transformation and validation logic using sample data. It is not a benchmarked billions-of-records deployment.

For production-scale processing, the proposed architecture would use:

1. Source-side file extraction and partitioned delivery.
2. Cloud object storage for scalable file landing.
3. Snowflake internal or external stages.
4. Bulk ingestion through `COPY INTO`.
5. Snowpipe or scheduled ingestion for continuous file arrival.
6. Set-based SQL transformations instead of row-by-row Python processing.
7. Batch identifiers and source lineage for traceability.
8. Idempotent MERGE operations and controlled retry handling.
9. Reconciliation metrics and operational monitoring.
10. Appropriate partitioning of ingestion workloads and warehouse sizing based on measured volume.

Python is used for source parsing, structural validation, and file preparation. Large-scale transformation and processing are delegated to Snowflake.

## 12. Data Design Notes and Assumptions

- The physical flat-file sample contains fewer fields than the full source specification. Post Code is currently populated as NULL.
- DOB in the flat file is provisionally interpreted as MMDDYYYY and requires source-owner confirmation.
- Country aliases are normalized before target routing.
- The source data reuses Member ID values across countries.
- Member Name is marked as the key in the specification, but its uniqueness scope is not defined.
- Member Name uniqueness is currently checked within each country.
- GLOBAL_MEMBER_ID and SOURCE_UPDATED_AT are available as nullable design fields but are not populated from the supplied source feeds.
- Cross-country latest-record-wins processing requires additional source-system identity and update metadata.

## 13. Data Security

Original Excel files and generated JSONL files are stored under `data/raw/` and excluded through `.gitignore`.

Only synthetic sample data is intended to be included in the repository.

Credentials, passwords, private source data, and environment files must never be committed.

## 14. Sample Execution Results

The current sample execution produced the following results:

### Member Processing

| Metric                                | Result |
| ------------------------------------- | -----: |
| RAW member records                    |     14 |
| STAGING member records                |     14 |
| Valid members                         |     13 |
| Rejected members                      |      1 |
| Records reconciled to country targets |     13 |

### Country Target Distribution

| Country   | Records |
| --------- | ------: |
| AUS       |       3 |
| IND       |       4 |
| USA       |       4 |
| PHIL      |       1 |
| CAN       |       1 |
| **Total** |  **13** |

### Redemption Processing

| Metric                   | Result |
| ------------------------ | -----: |
| Raw redemption documents |      1 |
| Flattened transactions   |      2 |
| Valid transactions       |      2 |
| Total miles redeemed     | 17,000 |
| Unique member matches    |      2 |

These results are based on the supplied sample dataset and are not production throughput benchmarks.

## 15. Implementation Status

Implemented and tested against the sample data:

- Excel-to-JSONL conversion.
- Flat-file-to-JSONL conversion.
- Flat-file structural validation.
- Python unit tests.
- Snowflake RAW, STAGING and TARGET table creation.
- Member source normalization.
- Age and stale-member calculations.
- Mandatory-field validation.
- Rejection auditing.
- Country-specific target routing.
- Redemption JSON flattening.
- Redemption validation.
- Unified member view.
- Redemption-to-member matching.
- Member and redemption reconciliation.

Remaining engineering work:

- Complete production-grade global identity resolution.
- Implement latest-record-wins country migration once source identity and update metadata are available.
- Add comprehensive automated tests for SQL transformations and validation scenarios.
- Implement scalable ingestion and operational monitoring for production-scale volumes.
- Perform a final repository review and deployment verification.

## 16. Repository

Source code, SQL scripts, tests, and project documentation are maintained in the public GitHub repository:

https://github.com/AdamBlank3/skypoints-etl

## Latest-Record-Wins and Member Migration

### Overview

The pipeline supports member migration between countries. When multiple valid records exist for the same member across countries, only the latest received record is retained in the country target tables.

### Current identity and ordering rules

- Provisional member identity: `MEMBER_ID` + normalized `MEMBER_NAME` (`UPPER(TRIM(MEMBER_NAME))`).
- Latest record selection: `INGESTED_AT DESC`, with `RAW_ID DESC` as a tie-breaker.
- The latest-record logic is implemented in `STAGING.MEMBER_LATEST_VW`.
- `sql/13_member_migration_routing.sql` removes superseded country assignments and routes the winning record to the appropriate country table within a transaction.

### Execution order

1. Run `sql/12_member_latest_view.sql`.
2. Run `sql/13_member_migration_routing.sql`.

The original `sql/07_country_routing.sql` is the initial country-routing implementation. Do not rerun it after the migration-routing script, because it reads directly from staging and can reintroduce superseded assignments.

### Important assumptions and production considerations

The source data does not currently provide a populated global member identifier or authoritative source-update timestamp. Therefore, the current implementation uses a provisional composite identity and ingestion timestamp.

`INGESTED_AT` represents when a record was received, not necessarily when the source system last changed it. A production implementation should use a reliable global member identifier and source-system update timestamp to determine identity and record precedence accurately.
