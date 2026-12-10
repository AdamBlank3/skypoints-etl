
import os
import tempfile
from pathlib import Path

import pandas as pd


# Project directories
PROJECT_DIR = Path(__file__).resolve().parent.parent
INPUT_DIR = PROJECT_DIR / "data" / "raw"
OUTPUT_DIR = INPUT_DIR / "json"

# Expected source columns for each country
EXPECTED_COLUMNS = {
    "IND": [
        "ID",
        "Name",
        "DOB",
        "TierCode",
        "EnrollmentDate",
        "Individual or Corporate",
        "Flight Date"
    ],
    "USA": [
        "ID",
        "Name",
        "TierCode",
        "EnrollmentDate",
        "FlightDate"
    ],
    "AUS": [
        "Unique ID",
        "Member Name",
        "Tier Type",
        "Date of Birth",
        "Date of Enrollment",
        "Date of Flight"
    ]
}

# Excel files to process
EXCEL_FILES = {
    country: INPUT_DIR / "{}.xlsx".format(country)
    for country in EXPECTED_COLUMNS
}


def validate_columns(dataframe, country):
    """Check whether the workbook contains expected source columns."""

    expected = EXPECTED_COLUMNS[country]
    actual = list(dataframe.columns)

    missing_columns = [
        column for column in expected
        if column not in actual
    ]

    if missing_columns:
        raise ValueError(
            "Missing columns in {} workbook: {}".format(
                country,
                ", ".join(missing_columns)
            )
        )


def convert_excel_file(country, file_path):
    """Convert one country Excel workbook into JSONL."""

    if not file_path.exists():
        raise FileNotFoundError(
            "Source file not found: {}".format(file_path)
        )

    # Read the first worksheet
    dataframe = pd.read_excel(
        file_path,
        engine="openpyxl"
    )

    if dataframe.empty:
        raise ValueError(
            "{} workbook contains no records.".format(country)
        )

    validate_columns(dataframe, country)

    output_file = OUTPUT_DIR / "{}_members.jsonl".format(country)

    temp_file_path = None

    try:
        # Create a temporary file in the output directory
        # so the final file is replaced only after conversion.
        temp_file = tempfile.NamedTemporaryFile(
            mode="w",
            encoding="utf-8",
            dir=str(OUTPUT_DIR),
            suffix=".tmp",
            delete=False
        )

        temp_file_path = temp_file.name
        temp_file.close()

        # Convert Excel rows into JSON Lines
        dataframe.to_json(
            temp_file_path,
            orient="records",
            lines=True,
            date_format="iso",
            force_ascii=False
        )

        # Publish only after successful conversion
        os.replace(
            temp_file_path,
            str(output_file)
        )

        temp_file_path = None

        return len(dataframe), output_file

    finally:
        # Clean up temporary files after failures
        if temp_file_path and os.path.exists(temp_file_path):
            os.remove(temp_file_path)


def main():

    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

    successful_files = 0
    failed_files = 0
    total_records = 0

    print("Starting Excel-to-JSONL conversion...\n")

    for country, file_path in EXCEL_FILES.items():

        try:
            record_count, output_file = convert_excel_file(
                country,
                file_path
            )

            successful_files += 1
            total_records += record_count

            print(
                "[SUCCESS] {}: {} records converted.".format(
                    country,
                    record_count
                )
            )
            print("Output:", output_file)

        except Exception as error:
            failed_files += 1

            print(
                "[FAILED] {}: {}".format(
                    country,
                    error
                )
            )

    print("\nConversion Summary")
    print("------------------")
    print("Successful files:", successful_files)
    print("Failed files:", failed_files)
    print("Total records converted:", total_records)

    if failed_files > 0:
        raise SystemExit(1)

    print("\nExcel conversion completed successfully.")


if __name__ == "__main__":
    main()
