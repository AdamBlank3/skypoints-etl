
USE DATABASE SKYPOINTS_DB;
USE SCHEMA STAGING;

-- ============================================================
-- 09_REDEMPTION_VALIDATION.SQL
--
-- Purpose:
-- Validate flattened redemption transactions.
--
-- Checks:
-- 1. Mandatory fields
-- 2. Duplicate transaction IDs
-- 3. Non-negative miles
-- 4. Valid transaction/feed date relationship
--
-- Duplicate transaction IDs are checked across all staging
-- records, including records within the same JSON document.
--
-- Business STATUS is not changed by data validation.
-- ============================================================

MERGE INTO STAGING.REDEMPTION_STG T

USING (

    WITH DUPLICATE_CHECK AS (

        SELECT
            *,
            COUNT_IF(
                TXN_ID IS NOT NULL
                AND TRIM(TXN_ID) <> ''
            ) OVER (
                PARTITION BY UPPER(TRIM(TXN_ID))
            ) AS TXN_ID_COUNT

        FROM STAGING.REDEMPTION_STG

    ),

    VALIDATION_ERRORS AS (

        SELECT
            REDEMPTION_STG_ID,

            NULLIF(
                ARRAY_TO_STRING(
                    ARRAY_CONSTRUCT_COMPACT(

                        IFF(
                            MEMBER_ID IS NULL
                            OR TRIM(MEMBER_ID) = '',
                            'Missing Member ID',
                            NULL
                        ),

                        IFF(
                            FEED_DATE IS NULL,
                            'Missing or Invalid Feed Date',
                            NULL
                        ),

                        IFF(
                            TXN_ID IS NULL
                            OR TRIM(TXN_ID) = '',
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
                            PARTNER IS NULL
                            OR TRIM(PARTNER) = '',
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
            ) AS ERROR_REASON

        FROM DUPLICATE_CHECK

    )

    SELECT
        REDEMPTION_STG_ID,
        ERROR_REASON,

        CASE
            WHEN ERROR_REASON IS NULL THEN 'VALID'
            ELSE 'REJECTED'
        END AS VALIDATION_STATUS

    FROM VALIDATION_ERRORS

) S

ON T.REDEMPTION_STG_ID = S.REDEMPTION_STG_ID

WHEN MATCHED THEN UPDATE SET

    T.VALIDATION_STATUS = S.VALIDATION_STATUS,
    T.ERROR_REASON = S.ERROR_REASON,
    T.PROCESSED_AT = CURRENT_TIMESTAMP();
