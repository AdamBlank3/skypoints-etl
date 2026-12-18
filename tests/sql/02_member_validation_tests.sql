-- ============================================================
-- TEST 02: MEMBER VALIDATION REGRESSION TESTS
-- Read-only deterministic tests.
-- ============================================================

WITH TEST_INPUT AS (
    SELECT
        COLUMN1::VARCHAR AS TEST_ID,
        COLUMN2::VARCHAR AS MEMBER_ID,
        COLUMN3::VARCHAR AS MEMBER_NAME,
        COLUMN4::VARCHAR AS COUNTRY_CODE,
        COLUMN5::VARCHAR AS ENROLLMENT_DATE_TEXT,
        COLUMN6::VARCHAR AS EXPECTED_STATUS,
        COLUMN7::VARCHAR AS EXPECTED_ERROR
    FROM VALUES
        ('T01', 'M001', 'Alice Smith', 'AUS', '2024-01-01', 'VALID', NULL),
        ('T02', 'M002', NULL,          'AUS', '2024-01-01', 'REJECTED', 'Missing Member Name'),
        ('T03', 'M003', '   ',         'AUS', '2024-01-01', 'REJECTED', 'Missing Member Name'),
        ('T04', NULL,   'Bob Smith',   'AUS', '2024-01-01', 'REJECTED', 'Missing Member ID'),
        ('T05', '  ',   'Carol Smith', 'AUS', '2024-01-01', 'REJECTED', 'Missing Member ID'),
        ('T06', 'M006', 'David Smith', 'AUS', 'invalid-date', 'REJECTED', 'Missing or Invalid Enrollment Date'),
        ('T07', 'M007', 'Maya Chen',   'AUS', '2024-01-01', 'REJECTED', 'Duplicate Member Name within Country'),
        ('T08', 'M008', ' maya chen ', 'AUS', '2024-01-01', 'REJECTED', 'Duplicate Member Name within Country'),
        ('T09', 'M009', 'MAYA CHEN',   'IND', '2024-01-01', 'VALID', NULL)
),

NORMALIZED AS (
    SELECT
        *,
        TRY_TO_DATE(ENROLLMENT_DATE_TEXT) AS ENROLLMENT_DATE
    FROM TEST_INPUT
),

DUPLICATE_CHECK AS (
    SELECT
        *,
        COUNT(*) OVER (
            PARTITION BY
                COUNTRY_CODE,
                UPPER(TRIM(MEMBER_NAME))
        ) AS NAME_COUNT
    FROM NORMALIZED
),

VALIDATION_ERRORS AS (
    SELECT
        *,
        NULLIF(
            ARRAY_TO_STRING(
                ARRAY_CONSTRUCT_COMPACT(
                    IFF(
                        MEMBER_NAME IS NULL OR TRIM(MEMBER_NAME) = '',
                        'Missing Member Name',
                        NULL
                    ),
                    IFF(
                        MEMBER_ID IS NULL OR TRIM(MEMBER_ID) = '',
                        'Missing Member ID',
                        NULL
                    ),
                    IFF(
                        ENROLLMENT_DATE IS NULL,
                        'Missing or Invalid Enrollment Date',
                        NULL
                    ),
                    IFF(
                        COUNTRY_CODE IS NOT NULL
                        AND MEMBER_NAME IS NOT NULL
                        AND TRIM(MEMBER_NAME) <> ''
                        AND NAME_COUNT > 1,
                        'Duplicate Member Name within Country',
                        NULL
                    )
                ),
                '; '
            ),
            ''
        ) AS ACTUAL_ERROR
    FROM DUPLICATE_CHECK
),

RESULTS AS (
    SELECT
        *,
        IFF(ACTUAL_ERROR IS NOT NULL, 'REJECTED', 'VALID') AS ACTUAL_STATUS
    FROM VALIDATION_ERRORS
)

SELECT
    TEST_ID,
    MEMBER_ID,
    MEMBER_NAME,
    COUNTRY_CODE,
    ACTUAL_STATUS,
    EXPECTED_STATUS,
    ACTUAL_ERROR,
    EXPECTED_ERROR,
    IFF(
        ACTUAL_STATUS IS DISTINCT FROM EXPECTED_STATUS
        OR ACTUAL_ERROR IS DISTINCT FROM EXPECTED_ERROR,
        'FAIL',
        'PASS'
    ) AS TEST_RESULT
FROM RESULTS
ORDER BY TEST_ID;
