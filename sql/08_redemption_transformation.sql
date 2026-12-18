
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
-- Merge key: REDEMPTION_RAW_ID + TXN_ID
--
-- One JSON document can contain multiple redemptions.
-- LATERAL FLATTEN converts each redemption into one row.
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

    ),

    DEDUPLICATED AS (

        SELECT *
        FROM FLATTENED

        QUALIFY ROW_NUMBER() OVER (
            PARTITION BY REDEMPTION_RAW_ID, TXN_ID
            ORDER BY REDEMPTION_RAW_ID
        ) = 1

    )

    SELECT *
    FROM DEDUPLICATED

) S

ON T.REDEMPTION_RAW_ID = S.REDEMPTION_RAW_ID
AND T.TXN_ID = S.TXN_ID

WHEN MATCHED THEN UPDATE SET

    T.MEMBER_ID = S.MEMBER_ID,
    T.FEED_DATE = S.FEED_DATE,
    T.TXN_DATE = S.TXN_DATE,
    T.PARTNER = S.PARTNER,
    T.MILES_REDEEMED = S.MILES_REDEEMED,
    T.STATUS = S.STATUS,
    T.SOURCE_FILE = S.SOURCE_FILE,
    T.BATCH_ID = S.BATCH_ID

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
    VALIDATION_STATUS,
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
    'PENDING',
    CURRENT_TIMESTAMP()

);
