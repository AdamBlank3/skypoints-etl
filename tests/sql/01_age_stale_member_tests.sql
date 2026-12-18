-- ============================================================
-- TEST 01: AGE AND STALE MEMBER REGRESSION TESTS
-- Read-only deterministic tests using a fixed reference date.
-- ============================================================

WITH TEST_INPUT AS (
    SELECT *
    FROM VALUES
        ('AGE_BIRTHDAY_PASSED', '2000-01-01', NULL, 26, NULL),
        ('AGE_BIRTHDAY_TODAY',  '2000-12-18', NULL, 26, NULL),
        ('AGE_BIRTHDAY_TOMORROW','2000-12-19', NULL, 25, NULL),
        ('AGE_MISSING_DOB',     NULL,         NULL, NULL, NULL),
        ('STALE_EXACTLY_90_DAYS',NULL, '2026-09-19', NULL, FALSE),
        ('STALE_91_DAYS',       NULL, '2026-09-18', NULL, TRUE),
        ('STALE_MISSING_FLIGHT',NULL,         NULL, NULL, NULL)
    AS T(TEST_NAME, DOB_TEXT, FLIGHT_DATE_TEXT, EXPECTED_AGE, EXPECTED_STALE)
),

PREPARED AS (
    SELECT
        TEST_NAME,
        TRY_TO_DATE(DOB_TEXT) AS DOB,
        TRY_TO_DATE(FLIGHT_DATE_TEXT) AS FLIGHT_DATE,
        EXPECTED_AGE,
        EXPECTED_STALE,
        TO_DATE('2026-12-18') AS AS_OF_DATE
    FROM TEST_INPUT
),

CALCULATED AS (
    SELECT
        *,
        CASE
            WHEN DOB IS NOT NULL THEN
                DATEDIFF(YEAR, DOB, AS_OF_DATE)
                -
                CASE
                    WHEN DATEADD(
                        YEAR,
                        DATEDIFF(YEAR, DOB, AS_OF_DATE),
                        DOB
                    ) > AS_OF_DATE
                    THEN 1
                    ELSE 0
                END
        END AS ACTUAL_AGE,

        CASE
            WHEN FLIGHT_DATE IS NOT NULL
            THEN DATEDIFF(DAY, FLIGHT_DATE, AS_OF_DATE) > 90
        END AS ACTUAL_STALE
    FROM PREPARED
)

SELECT
    TEST_NAME,
    ACTUAL_AGE,
    EXPECTED_AGE,
    ACTUAL_STALE,
    EXPECTED_STALE,
    CASE
        WHEN ACTUAL_AGE IS DISTINCT FROM EXPECTED_AGE
          OR ACTUAL_STALE IS DISTINCT FROM EXPECTED_STALE
        THEN 'FAIL'
        ELSE 'PASS'
    END AS TEST_RESULT
FROM CALCULATED
ORDER BY TEST_NAME;
