
import json
import os
import shutil
import tempfile
import unittest
from unittest.mock import patch

import python.flat_file_to_json as parser


class TestFlatFileParser(unittest.TestCase):

    def setUp(self):
        self.temp_dir = tempfile.mkdtemp()

        self.input_file = os.path.join(
            self.temp_dir, "members.txt"
        )

        self.output_dir = os.path.join(
            self.temp_dir, "output"
        )

        self.output_file = os.path.join(
            self.output_dir, "members.jsonl"
        )

    def tearDown(self):
        shutil.rmtree(self.temp_dir)

    def write_input(self, lines):
        with open(
            self.input_file, "w", encoding="utf-8"
        ) as file:
            file.write("\n".join(lines) + "\n")

    def run_parser(self):
        with patch.object(parser, "INPUT_FILE", self.input_file), \
             patch.object(parser, "OUTPUT_DIR", self.output_dir), \
             patch.object(parser, "OUTPUT_FILE", self.output_file):
            parser.parse_flat_file()

    def valid_header(self):
        return "|H|" + "|".join(parser.EXPECTED_HEADER)

    def valid_detail(self):
        return (
            "|D|Elena|223457|20101012|20121013|"
            "GLD|Sam|CA|USA|03051985|A"
        )

    def test_valid_file(self):
        self.write_input([
            self.valid_header(),
            self.valid_detail()
        ])

        self.run_parser()

        with open(
            self.output_file, "r", encoding="utf-8"
        ) as file:
            record = json.loads(file.readline())

        self.assertEqual(record["Member_Id"], "223457")
        self.assertEqual(record["DOB"], "03051985")
        self.assertIsNone(record["Post_Code"])

    def test_detail_before_header(self):
        self.write_input([self.valid_detail()])

        with self.assertRaises(ValueError):
            self.run_parser()

    def test_invalid_header(self):
        self.write_input([
            "|H|Wrong_Name|Member_Id"
        ])

        with self.assertRaises(ValueError):
            self.run_parser()

    def test_duplicate_header(self):
        self.write_input([
            self.valid_header(),
            self.valid_header(),
            self.valid_detail()
        ])

        with self.assertRaises(ValueError):
            self.run_parser()

    def test_incorrect_field_count(self):
        self.write_input([
            self.valid_header(),
            "|D|Elena|223457"
        ])

        with self.assertRaises(ValueError):
            self.run_parser()

    def test_unknown_record_type(self):
        self.write_input([
            self.valid_header(),
            "|X|Unexpected|Record"
        ])

        with self.assertRaises(ValueError):
            self.run_parser()

    def test_missing_header(self):
        self.write_input([])

        with self.assertRaises(ValueError):
            self.run_parser()

    def test_previous_output_preserved_on_failure(self):
        os.makedirs(self.output_dir, exist_ok=True)

        previous_content = '{"existing": "valid"}\n'

        with open(
            self.output_file, "w", encoding="utf-8"
        ) as file:
            file.write(previous_content)

        self.write_input([
            self.valid_header(),
            "|D|Elena|223457"
        ])

        with self.assertRaises(ValueError):
            self.run_parser()

        with open(
            self.output_file, "r", encoding="utf-8"
        ) as file:
            actual_content = file.read()

        self.assertEqual(actual_content, previous_content)

        temporary_files = [
            name for name in os.listdir(self.output_dir)
            if name.endswith(".tmp")
        ]

        self.assertEqual(temporary_files, [])


if __name__ == "__main__":
    unittest.main()
