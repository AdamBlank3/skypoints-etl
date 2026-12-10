
import json

INPUT_FILE = "data/raw/json/flat_file_members.jsonl"

EXPECTED_KEYS = [
    "Member_Name",
    "Member_Id",
    "Enrollment_Date",
    "Last_Flight_Date",
    "Tier_Code",
    "Agent_Name",
    "State",
    "Country",
    "DOB",
    "Is_Active",
    "Post_Code"
]


def validate_jsonl():

    records = []

    with open(INPUT_FILE, "r") as file:
        for line_number, line in enumerate(file, start=1):

            record = json.loads(line)

            if set(record.keys()) != set(EXPECTED_KEYS):
                raise ValueError(
                    "Unexpected fields at line {}".format(line_number)
                )

            records.append(record)

    if len(records) != 5:
        raise ValueError("Expected 5 records, found {}".format(len(records)))

    # Verify that leading zeros are preserved
    elena = records[0]

    assert elena["Member_Id"] == "223457"
    assert elena["DOB"] == "03051985"
    assert elena["Post_Code"] is None

    print("JSONL validation successful.")
    print("Total records:", len(records))
    print("Expected fields: Present")
    print("Leading zeros: Preserved")


if __name__ == "__main__":
    validate_jsonl()
