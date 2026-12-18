
USE DATABASE SKYPOINTS_DB;
USE SCHEMA STAGING;

-- ============================================================
-- 08_REDEMPTION_TRANSFORMATION.SQL
--
-- Purpose:
-- Flatten nested redemption JSON into queryable staging rows.
--
-- Source: RAW.REDEMPTION_RAW
-- Target: STAGING.REDEMPTION_STG
--
-- Merge key:
-- REDEMPTION_RAW_ID + SOURCE_REDEMPTION_INDEX
--
-- Design:
-- 1. Preserve every JSON array element.
-- 2. Do not silently discard duplicate transaction IDs.
-- 3. Revalidate only when source transaction data changes.
-- 4. Keep unchanged validation results intact.
-- ============================================================

MERGE INTO STAGING.REDEMPTION_STG T

USING (

    WITH FLATTENED AS (

        SELECT
            R.RAW_ID AS REDEMPTION_RAW_ID,
            R.SOURCE_FILE,
            R.BATCH_ID,

            R.RAW_RECORD:"member_id"::VARCHAR AS MEMBER_ID,

            TRY_TO_DATE(
                R.RAW_RECORD:"feed_date"::VARCHAR,
                'YYYYMMDD'
            ) AS FEED_DATE,

            F.INDEX::NUMBER(38,0) AS SOURCE_REDEMPTION_INDEX,

            F.VALUE:"txn_id"::VARCHAR AS TXN_ID,

            TRY_TO_DATE(
                F.VALUE:"txn_date"::VARCHAR,
                'YYYYMMDD'
            ) AS TXN_DATE,

            F.VALUE:"partner"::VARCHAR AS PARTNER,

            TRY_TO_NUMBER(
                F.VALUE:"miles_redeemed"::VARCHAR
            ) AS MILES_REDEEMED,

            F.VALUE:"status"::VARCHAR AS STATUS

        FROM RAW.REDEMPTION_RAW R,

        LATERAL FLATTEN(
            INPUT => R.RAW_RECORD:"redemptions"
        ) F

    )

    SELECT *
    FROM FLATTENED

) S

ON T.REDEMPTION_RAW_ID = S.REDEMPTION_RAW_ID
AND T.SOURCE_REDEMPTION_INDEX = S.SOURCE_REDEMPTION_INDEX

-- Update only when source data actually changes.
WHEN MATCHED AND (
       T.MEMBER_ID IS DISTINCT FROM S.MEMBER_ID
    OR T.FEED_DATE IS DISTINCT FROM S.FEED_DATE
    OR T.TXN_ID IS DISTINCT FROM S.TXN_ID
    OR T.TXN_DATE IS DISTINCT FROM S.TXN_DATE
    OR T.PARTNER IS DISTINCT FROM S.PARTNER
    OR T.MILES_REDEEMED IS DISTINCT FROM S.MILES_REDEEMED
    OR T.STATUS IS DISTINCT FROM S.STATUS
    OR T.SOURCE_FILE IS DISTINCT FROM S.SOURCE_FILE
    OR T.BATCH_ID IS DISTINCT FROM S.BATCH_ID
) THEN UPDATE SET

    T.MEMBER_ID = S.MEMBER_ID,
    T.FEED_DATE = S.FEED_DATE,
    T.TXN_ID = S.TXN_ID,
    T.TXN_DATE = S.TXN_DATE,
    T.PARTNER = S.PARTNER,
    T.MILES_REDEEMED = S.MILES_REDEEMED,
    T.STATUS = S.STATUS,
    T.SOURCE_FILE = S.SOURCE_FILE,
    T.BATCH_ID = S.BATCH_ID,

    -- Source changed: previous validation is no longer reliable.
    T.VALIDATION_STATUS = 'PENDING',
    T.ERROR_REASON = NULL,
    T.PROCESSED_AT = CURRENT_TIMESTAMP()

WHEN NOT MATCHED THEN INSERT (

    MEMBER_ID,
    FEED_DATE,
    TXN_ID,
    TXN_DATE,
    PARTNER,
    MILES_REDEEMED,
    STATUS,
    REDEMPTION_RAW_ID,
    SOURCE_FILE,
    BATCH_ID,
    SOURCE_REDEMPTION_INDEX,
    VALIDATION_STATUS,
    ERROR_REASON,
    PROCESSED_AT

)

VALUES (

    S.MEMBER_ID,
    S.FEED_DATE,
    S.TXN_ID,
    S.TXN_DATE,
    S.PARTNER,
    S.MILES_REDEEMED,
    S.STATUS,
    S.REDEMPTION_RAW_ID,
    S.SOURCE_FILE,
    S.BATCH_ID,
    S.SOURCE_REDEMPTION_INDEX,
    'PENDING',
    NULL,
    CURRENT_TIMESTAMP()

);
