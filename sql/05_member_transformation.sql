
USE DATABASE SKYPOINTS_DB;
USE SCHEMA STAGING;

-- ============================================================
-- 05_MEMBER_TRANSFORMATION.SQL
-- Normalize source feeds, derive member attributes,
-- validate mandatory fields and merge into staging.
--
-- Mandatory fields:
--   MEMBER_NAME
--   MEMBER_ID
--   ENROLLMENT_DATE
--
-- Optional fields:
--   DOB, FLIGHT_DATE, TIER_CODE, AGENT_NAME, STATE,
--   COUNTRY_CODE, POST_CODE, IS_ACTIVE
--
-- Design assumption:
--   Member Name uniqueness is checked within COUNTRY_CODE.
--   The assignment does not explicitly define the scope.
-- ============================================================

MERGE INTO STAGING.MEMBER_STG T

USING (

    WITH NORMALIZED AS (

        -- ----------------------------------------------------
        -- AUSTRALIA EXCEL
        -- ----------------------------------------------------
        SELECT
            RAW_ID,
            SOURCE_COUNTRY,
            SOURCE_FILE,
            BATCH_ID,

            RAW_RECORD:"Unique ID"::VARCHAR AS MEMBER_ID,
            RAW_RECORD:"Member Name"::VARCHAR AS MEMBER_NAME,

            TRY_TO_DATE(
                SUBSTR(
                    RAW_RECORD:"Date of Birth"::VARCHAR,
                    1,
                    10
                ),
                'YYYY-MM-DD'
            ) AS DOB,

            RAW_RECORD:"Tier Type"::VARCHAR AS TIER_CODE,

            TRY_TO_DATE(
                SUBSTR(
                    RAW_RECORD:"Date of Enrollment"::VARCHAR,
                    1,
                    10
                ),
                'YYYY-MM-DD'
            ) AS ENROLLMENT_DATE,

            TRY_TO_DATE(
                SUBSTR(
                    RAW_RECORD:"Date of Flight"::VARCHAR,
                    1,
                    10
                ),
                'YYYY-MM-DD'
            ) AS FLIGHT_DATE,

            NULL::VARCHAR AS MEMBER_TYPE,
            SOURCE_COUNTRY AS COUNTRY_CODE,
            NULL::VARCHAR AS AGENT_NAME,
            NULL::VARCHAR AS STATE,
            NULL::VARCHAR AS POST_CODE,
            NULL::VARCHAR AS IS_ACTIVE

        FROM RAW.MEMBER_RAW
        WHERE SOURCE_FILE = 'AUS_members.jsonl'


        UNION ALL


        -- ----------------------------------------------------
        -- INDIA EXCEL
        -- ----------------------------------------------------
        SELECT
            RAW_ID,
            SOURCE_COUNTRY,
            SOURCE_FILE,
            BATCH_ID,

            RAW_RECORD:"ID"::VARCHAR,
            RAW_RECORD:"Name"::VARCHAR,

            TRY_TO_DATE(
                SUBSTR(
                    RAW_RECORD:"DOB"::VARCHAR,
                    1,
                    10
                ),
                'YYYY-MM-DD'
            ),

            RAW_RECORD:"TierCode"::VARCHAR,

            TRY_TO_DATE(
                SUBSTR(
                    RAW_RECORD:"EnrollmentDate"::VARCHAR,
                    1,
                    10
                ),
                'YYYY-MM-DD'
            ),

            TRY_TO_DATE(
                SUBSTR(
                    RAW_RECORD:"Flight Date"::VARCHAR,
                    1,
                    10
                ),
                'YYYY-MM-DD'
            ),

            RAW_RECORD:"Individual or Corporate"::VARCHAR,
            SOURCE_COUNTRY,
            NULL::VARCHAR,
            NULL::VARCHAR,
            NULL::VARCHAR,
            NULL::VARCHAR

        FROM RAW.MEMBER_RAW
        WHERE SOURCE_FILE = 'IND_members.jsonl'


        UNION ALL


        -- ----------------------------------------------------
        -- USA EXCEL
        -- Dates supplied in MMDDYYYY format.
        -- DOB is not supplied in this source.
        -- ----------------------------------------------------
        SELECT
            RAW_ID,
            SOURCE_COUNTRY,
            SOURCE_FILE,
            BATCH_ID,

            RAW_RECORD:"ID"::VARCHAR,
            RAW_RECORD:"Name"::VARCHAR,

            NULL::DATE,

            RAW_RECORD:"TierCode"::VARCHAR,

            TRY_TO_DATE(
                LPAD(
                    RAW_RECORD:"EnrollmentDate"::VARCHAR,
                    8,
                    '0'
                ),
                'MMDDYYYY'
            ),

            TRY_TO_DATE(
                LPAD(
                    RAW_RECORD:"FlightDate"::VARCHAR,
                    8,
                    '0'
                ),
                'MMDDYYYY'
            ),

            NULL::VARCHAR,
            SOURCE_COUNTRY,
            NULL::VARCHAR,
            NULL::VARCHAR,
            NULL::VARCHAR,
            NULL::VARCHAR

        FROM RAW.MEMBER_RAW
        WHERE SOURCE_FILE = 'USA_members.jsonl'


        UNION ALL


        -- ----------------------------------------------------
        -- FLAT FILE JSONL
        -- DOB: MMDDYYYY
        -- Enrollment Date: YYYYMMDD
        -- Flight Date: YYYYMMDD
        -- AU normalized to AUS for routing.
        -- ----------------------------------------------------
        SELECT
            RAW_ID,
            SOURCE_COUNTRY,
            SOURCE_FILE,
            BATCH_ID,

            RAW_RECORD:"Member_Id"::VARCHAR,
            RAW_RECORD:"Member_Name"::VARCHAR,

            TRY_TO_DATE(
                RAW_RECORD:"DOB"::VARCHAR,
                'MMDDYYYY'
            ),

            RAW_RECORD:"Tier_Code"::VARCHAR,

            TRY_TO_DATE(
                RAW_RECORD:"Enrollment_Date"::VARCHAR,
                'YYYYMMDD'
            ),

            TRY_TO_DATE(
                RAW_RECORD:"Last_Flight_Date"::VARCHAR,
                'YYYYMMDD'
            ),

            NULL::VARCHAR,

            CASE
                WHEN SOURCE_COUNTRY = 'AU' THEN 'AUS'
                ELSE SOURCE_COUNTRY
            END,

            RAW_RECORD:"Agent_Name"::VARCHAR,
            RAW_RECORD:"State"::VARCHAR,
            RAW_RECORD:"Post_Code"::VARCHAR,
            RAW_RECORD:"Is_Active"::VARCHAR

        FROM RAW.MEMBER_RAW
        WHERE SOURCE_FILE = 'flat_file_members.jsonl'

    ),


    -- --------------------------------------------------------
    -- DUPLICATE MEMBER NAME CHECK
    -- Uniqueness is checked within each country.
    -- --------------------------------------------------------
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


    -- --------------------------------------------------------
    -- MANDATORY FIELD AND DUPLICATE VALIDATION
    -- Collect all applicable error messages.
    -- --------------------------------------------------------
    VALIDATION_ERRORS AS (

        SELECT
            *,

            NULLIF(
                ARRAY_TO_STRING(
                    ARRAY_CONSTRUCT_COMPACT(

                        IFF(
                            MEMBER_NAME IS NULL
                            OR TRIM(MEMBER_NAME) = '',
                            'Missing Member Name',
                            NULL
                        ),

                        IFF(
                            MEMBER_ID IS NULL
                            OR TRIM(MEMBER_ID) = '',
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
            ) AS ERROR_REASON

        FROM DUPLICATE_CHECK

    ),


    -- --------------------------------------------------------
    -- DERIVED COLUMNS AND FINAL VALIDATION STATUS
    -- --------------------------------------------------------
    DERIVED AS (

        SELECT
            *,

            CASE
                WHEN ERROR_REASON IS NOT NULL
                    THEN 'REJECTED'
                ELSE 'VALID'
            END AS VALIDATION_STATUS,


            -- Calculate age accurately, accounting for
            -- whether the birthday has occurred this year.
            CASE
                WHEN DOB IS NOT NULL THEN

                    DATEDIFF(
                        YEAR,
                        DOB,
                        CURRENT_DATE()
                    )

                    -

                    CASE
                        WHEN DATEADD(
                            YEAR,
                            DATEDIFF(
                                YEAR,
                                DOB,
                                CURRENT_DATE()
                            ),
                            DOB
                        ) > CURRENT_DATE()
                        THEN 1
                        ELSE 0
                    END

            END AS AGE,


            -- A missing flight date produces NULL.
            CASE
                WHEN FLIGHT_DATE IS NOT NULL
                THEN DATEDIFF(
                    DAY,
                    FLIGHT_DATE,
                    CURRENT_DATE()
                ) > 90
            END AS STALE_MEMBER

        FROM VALIDATION_ERRORS

    )

    SELECT *
    FROM DERIVED

) S

ON T.RAW_ID = S.RAW_ID


-- ------------------------------------------------------------
-- UPDATE EXISTING STAGING RECORDS
-- ------------------------------------------------------------
WHEN MATCHED THEN UPDATE SET

    T.MEMBER_ID = S.MEMBER_ID,
    T.MEMBER_NAME = S.MEMBER_NAME,
    T.DOB = S.DOB,
    T.TIER_CODE = S.TIER_CODE,
    T.ENROLLMENT_DATE = S.ENROLLMENT_DATE,
    T.FLIGHT_DATE = S.FLIGHT_DATE,
    T.MEMBER_TYPE = S.MEMBER_TYPE,

    T.COUNTRY_CODE = S.COUNTRY_CODE,
    T.SOURCE_COUNTRY = S.SOURCE_COUNTRY,

    T.AGENT_NAME = S.AGENT_NAME,
    T.STATE = S.STATE,
    T.POST_CODE = S.POST_CODE,
    T.IS_ACTIVE = S.IS_ACTIVE,

    T.AGE = S.AGE,
    T.STALE_MEMBER = S.STALE_MEMBER,

    T.SOURCE_FILE = S.SOURCE_FILE,
    T.BATCH_ID = S.BATCH_ID,

    T.VALIDATION_STATUS = S.VALIDATION_STATUS,
    T.ERROR_REASON = S.ERROR_REASON,

    T.PROCESSED_AT = CURRENT_TIMESTAMP()


-- ------------------------------------------------------------
-- INSERT NEW STAGING RECORDS
-- ------------------------------------------------------------
WHEN NOT MATCHED THEN INSERT (

    RAW_ID,
    MEMBER_ID,
    MEMBER_NAME,
    DOB,
    TIER_CODE,
    ENROLLMENT_DATE,
    FLIGHT_DATE,
    MEMBER_TYPE,
    COUNTRY_CODE,
    SOURCE_COUNTRY,

    AGENT_NAME,
    STATE,
    POST_CODE,
    IS_ACTIVE,

    AGE,
    STALE_MEMBER,

    SOURCE_FILE,
    BATCH_ID,

    VALIDATION_STATUS,
    ERROR_REASON,
    PROCESSED_AT

)

VALUES (

    S.RAW_ID,
    S.MEMBER_ID,
    S.MEMBER_NAME,
    S.DOB,
    S.TIER_CODE,
    S.ENROLLMENT_DATE,
    S.FLIGHT_DATE,
    S.MEMBER_TYPE,
    S.COUNTRY_CODE,
    S.SOURCE_COUNTRY,

    S.AGENT_NAME,
    S.STATE,
    S.POST_CODE,
    S.IS_ACTIVE,

    S.AGE,
    S.STALE_MEMBER,

    S.SOURCE_FILE,
    S.BATCH_ID,

    S.VALIDATION_STATUS,
    S.ERROR_REASON,
    CURRENT_TIMESTAMP()

);
