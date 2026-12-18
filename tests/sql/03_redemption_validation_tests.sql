-- ============================================================
-- TEST 03: REDEMPTION VALIDATION REGRESSION TESTS
-- Read-only deterministic tests.
-- Mirrors sql/09_redemption_validation.sql.
-- ============================================================

WITH TEST_INPUT AS (
    SELECT
        COLUMN1::VARCHAR AS TEST_ID,
        COLUMN2::VARCHAR AS MEMBER_ID,
        COLUMN3::VARCHAR AS FEED_DATE_TEXT,
        COLUMN4::VARCHAR AS TXN_ID,
        COLUMN5::VARCHAR AS TXN_DATE_TEXT,
        COLUMN6::VARCHAR AS PARTNER,
        COLUMN7::NUMBER(18,2) AS MILES_REDEEMED,
        COLUMN8::VARCHAR AS EXPECTED_STATUS,
        COLUMN9::VARCHAR AS EXPECTED_ERROR
    FROM VALUES
        ('T01', 'M001', '2024-01-15', 'TXN001', '2024-01-10', 'AeroLink', 12000, 'VALID', NULL),
        ('T02', NULL,   '2024-01-15', 'TXN002', '2024-01-10', 'AeroLink', 1000, 'REJECTED', 'Missing Member ID'),
        ('T03', 'M003', NULL,         'TXN003', '2024-01-10', 'AeroLink', 1000, 'REJECTED', 'Missing or Invalid Feed Date'),
        ('T04', 'M004', '2024-01-15', NULL,     '2024-01-10', 'AeroLink', 1000, 'REJECTED', 'Missing Transaction ID'),
        ('T05', 'M005', '2024-01-15', 'DUP001', '2024-01-10', 'AeroLink', 1000, 'REJECTED', 'Duplicate Transaction ID'),
        ('T06', 'M006', '2024-01-15', ' dup001 ', '2024-01-10', 'AeroLink', 1000, 'REJECTED', 'Duplicate Transaction ID'),
        ('T07', 'M007', '2024-01-15', 'TXN007', NULL,         'AeroLink', 1000, 'REJECTED', 'Missing or Invalid Transaction Date'),
        ('T08', 'M008', '2024-01-15', 'TXN008', '2024-01-10', NULL,      1000, 'REJECTED', 'Missing Partner'),
        ('T09', 'M009', '2024-01-15', 'TXN009', '2024-01-10', 'AeroLink', NULL, 'REJECTED', 'Missing Miles Redeemed'),
        ('T10', 'M010', '2024-01-15', 'TXN010', '2024-01-10', 'AeroLink', -500, 'REJECTED', 'Negative Miles Redeemed'),
        ('T11', 'M011', '2024-01-15', 'TXN011', '2024-01-20', 'AeroLink', 1000, 'REJECTED', 'Transaction Date After Feed Date'),
        ('T12', 'M012', '2024-01-15', 'TXN012', '2024-01-10', '   ',      1000, 'REJECTED', 'Missing Partner')
),

NORMALIZED AS (
    SELECT
        *,
        TRY_TO_DATE(FEED_DATE_TEXT) AS FEED_DATE,
        TRY_TO_DATE(TXN_DATE_TEXT) AS TXN_DATE
    FROM TEST_INPUT
),

DUPLICATE_CHECK AS (
    SELECT
        *,
        COUNT_IF(
            TXN_ID IS NOT NULL
            AND TRIM(TXN_ID) <> ''
        ) OVER (
            PARTITION BY UPPER(TRIM(TXN_ID))
        ) AS TXN_ID_COUNT
    FROM NORMALIZED
),

VALIDATION_ERRORS AS (
    SELECT
        *,
        NULLIF(
            ARRAY_TO_STRING(
                ARRAY_CONSTRUCT_COMPACT(
                    IFF(
                        MEMBER_ID IS NULL OR TRIM(MEMBER_ID) = '',
                        'Missing Member ID',
                        NULL
                    ),
                    IFF(
                        FEED_DATE IS NULL,
                        'Missing or Invalid Feed Date',
                        NULL
                    ),
                    IFF(
                        TXN_ID IS NULL OR TRIM(TXN_ID) = '',
                        'Missing Transaction ID',
                        NULL
                    ),
                    IFF(
                        TXN_ID IS NOT NULL
                        AND TRIM(TXN_ID) <> ''
                        AND TXN_ID_COUNT > 1,
                        'Duplicate Transaction ID',
                        NULL
                    ),
                    IFF(
                        TXN_DATE IS NULL,
                        'Missing or Invalid Transaction Date',
                        NULL
                    ),
                    IFF(
                        PARTNER IS NULL OR TRIM(PARTNER) = '',
                        'Missing Partner',
                        NULL
                    ),
                    IFF(
                        MILES_REDEEMED IS NULL,
                        'Missing Miles Redeemed',
                        NULL
                    ),
                    IFF(
                        MILES_REDEEMED < 0,
                        'Negative Miles Redeemed',
                        NULL
                    ),
                    IFF(
                        TXN_DATE IS NOT NULL
                        AND FEED_DATE IS NOT NULL
                        AND TXN_DATE > FEED_DATE,
                        'Transaction Date After Feed Date',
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
        IFF(ACTUAL_ERROR IS NULL, 'VALID', 'REJECTED') AS ACTUAL_STATUS
    FROM VALIDATION_ERRORS
)

SELECT
    TEST_ID,
    TXN_ID,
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
