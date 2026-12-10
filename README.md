# SkyPoints ETL Pipeline

## 1. Project Overview

This project implements an ETL pipeline for a global airline loyalty program, SkyPoints.

The pipeline processes two member-related input formats:

- Excel workbooks containing country-specific member profiles.
- Flat files containing member profile records.

It also includes the Snowflake database foundation for processing raw, staging and target data.

## 2. Project Structure

```text
Incubyte/
├── data/
│   ├── raw/                  # Original files and generated data (not committed)
│   └── samples/              # Synthetic test input files
├── python/
│   ├── excel_to_json.py
│   ├── flat_file_to_json.py
│   └── validate_flat_file.py
├── sql/
│   └── 01_database_setup.sql
├── tests/
│   └── test_flat_file_parser.py
├── .gitignore
└── README.md
```

## 3. Technology Stack

- Python
- Pandas
- OpenPyXL
- JSON Lines (JSONL)
- Snowflake SQL
- Python unittest

## 4. Input Data

### Excel Workbooks

The pipeline expects the following files in `data/raw/`:

- IND.xlsx
- USA.xlsx
- AUS.xlsx

Each workbook has its own source column structure.

### Flat File

A synthetic sample is provided at:

`data/samples/members_sample.txt`

The file contains header (`H`) and detail (`D`) records.

## 5. Pipeline Execution

Run commands from the project root.

### Step 1: Convert Excel files to JSONL

```bash
python python/excel_to_json.py
```

Expected outputs:

- data/raw/json/IND_members.jsonl
- data/raw/json/USA_members.jsonl
- data/raw/json/AUS_members.jsonl

### Step 2: Convert flat file to JSONL

```bash
python python/flat_file_to_json.py
```

Expected output:

- data/raw/json/flat_file_members.jsonl

The parser validates the header, record type and field count. It also uses temporary output files to avoid publishing incomplete output.

### Step 3: Validate flat-file JSONL

```bash
python python/validate_flat_file.py
```

### Step 4: Run automated tests

```bash
python -m unittest discover -s tests -v
```

## 6. Snowflake Setup

Execute the following SQL script in Snowflake:

`sql/01_database_setup.sql`

It creates the project database and schemas:

- SKYPOINTS_DB.RAW
- SKYPOINTS_DB.STAGING
- SKYPOINTS_DB.TARGET

## 7. Data Design Notes and Assumptions

- The physical flat-file layout contains 10 fields, while the source specification lists an additional `Post_Code` field. The parser currently populates `Post_Code` as NULL.
- DOB values in the sample flat file are provisionally interpreted as MMDDYYYY during Snowflake transformation. This format requires source-owner confirmation.
- Country values require standardization because source files use different country codes and aliases.
- Member ID alone is not a reliable global identifier across the supplied country workbooks.
- Latest-record-wins processing requires a reliable global member identifier and source update timestamp. These are not supplied in the sample workbooks.

## 8. Data Security

Original Excel files and generated JSONL files are kept under `data/raw/` and excluded through `.gitignore`.

Only synthetic sample data is included in the repository.

Do not commit confidential source data, credentials, passwords or environment files.

## 9. Current Implementation Status

Implemented:

- Excel-to-JSONL conversion for three country workbooks.
- Flat-file-to-JSONL conversion.
- Flat-file structural validation.
- Atomic output handling in both conversion scripts.
- Automated flat-file parser tests.
- Snowflake database and schema setup.

Further work:

- Complete RAW, STAGING and TARGET SQL scripts.
- Redemption JSON ingestion and flattening.
- Member validation and rejection handling.
- Country-based target routing.
- Latest-record-wins implementation with a reliable source identity.
- End-to-end reconciliation and testing.
- Production-scale ingestion design.
