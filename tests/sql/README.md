# SQL Regression Tests

This folder contains read-only Snowflake SQL regression tests for the SkyPoints ETL pipeline.

## Test suites

| File                                 | Coverage                                                                 | Test cases |
| ------------------------------------ | ------------------------------------------------------------------------ | ---------: |
| `01_age_stale_member_tests.sql`      | Birthday-aware age and stale-member boundary logic                       |          7 |
| `02_member_validation_tests.sql`     | Mandatory fields, invalid dates and duplicate names within countries     |          9 |
| `03_redemption_validation_tests.sql` | Mandatory fields, duplicate transaction IDs, miles and date validation   |         12 |
| `04_member_migration_tests.sql`      | Latest-record uniqueness, target completeness and superseded assignments |          4 |

## Execution

1. Open Snowflake Snowsight.
2. Execute each SQL file independently in numerical order.
3. Verify that every test returns `PASS`.

## Test design

- Tests use controlled input data or read-only checks against the current target tables.
- Age and stale-member tests use a fixed reference date for deterministic results.
- Member and redemption validation tests reproduce the corresponding production validation rules.
- Migration tests verify the consistency of the latest-record view and country target tables.
- The synthetic India-to-USA migration scenario was also executed separately to verify country movement and rerun behavior.

## Results

All 32 SQL regression checks passed during development.

These tests provide functional regression coverage. They are not a substitute for production-scale performance or load testing.
