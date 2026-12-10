
import json
import os
import tempfile

INPUT_FILE = "data/samples/members_sample.txt"
OUTPUT_DIR = "data/raw/json"
OUTPUT_FILE = os.path.join(
    OUTPUT_DIR,
    "flat_file_members.jsonl"
)

EXPECTED_HEADER = [
    "Member_Name",
    "Member_Id",
    "Enrollment_Date",
    "Last_Flight_Date",
    "Tier_Code",
    "Agent_Name",
    "State",
    "Country",
    "DOB",
    "Is_Active"
]


def parse_flat_file():

    os.makedirs(OUTPUT_DIR, exist_ok=True)

    records_processed = 0
    header_found = False

    temp_file_path = None

    try:
        # Create temporary output in the same directory
        # so os.replace can safely replace the final file.
        temp_file = tempfile.NamedTemporaryFile(
            mode="w",
            encoding="utf-8",
            newline="\n",
            dir=OUTPUT_DIR,
            suffix=".tmp",
            delete=False
        )

        temp_file_path = temp_file.name

        with open(
            INPUT_FILE,
            "r",
            encoding="utf-8-sig"
        ) as source_file, temp_file:

            for line_number, line in enumerate(
                source_file,
                start=1
            ):

                line = line.rstrip("\r\n")

                if not line.strip():
                    continue

                fields = line.split("|")

                # Validate header
                if len(fields) > 1 and fields[1] == "H":

                    if header_found:
                        raise ValueError(
                            "Duplicate header at line {}".format(
                                line_number
                            )
                        )

                    if fields[2:] != EXPECTED_HEADER:
                        raise ValueError(
                            "Invalid header at line {}".format(
                                line_number
                            )
                        )

                    header_found = True
                    continue

                if not header_found:
                    raise ValueError(
                        "Detail record before header at line {}".format(
                            line_number
                        )
                    )

                # Validate detail records
                if len(fields) > 1 and fields[1] == "D":

                    values = fields[2:]

                    if len(values) != len(EXPECTED_HEADER):
                        raise ValueError(
                            "Incorrect field count at line {}".format(
                                line_number
                            )
                        )

                    record = dict(
                        zip(EXPECTED_HEADER, values)
                    )

                    # Not present in the physical source layout.
                    record["Post_Code"] = None

                    temp_file.write(
                        json.dumps(
                            record,
                            ensure_ascii=False
                        ) + "\n"
                    )

                    records_processed += 1

                else:
                    raise ValueError(
                        "Unknown record type at line {}".format(
                            line_number
                        )
                    )

        if not header_found:
            raise ValueError("Header record not found")

        if records_processed == 0:
            raise ValueError("No detail records found")

        # Publish output only after the entire file is valid.
        os.replace(temp_file_path, OUTPUT_FILE)
        temp_file_path = None

        print("Flat-file processing completed.")
        print("Records processed:", records_processed)
        print("Output file:", OUTPUT_FILE)

    finally:
        # Remove temporary file after any failure.
        if temp_file_path and os.path.exists(temp_file_path):
            os.remove(temp_file_path)


if __name__ == "__main__":
    parse_flat_file()
