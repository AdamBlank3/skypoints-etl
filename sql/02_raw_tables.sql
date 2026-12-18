
-- ============================================================
-- SKYPOINTS ETL PROJECT
-- Script: 02_raw_tables.sql
-- Purpose: Create RAW ingestion objects
-- Database: SKYPOINTS_DB
-- ============================================================

USE DATABASE SKYPOINTS_DB;
USE SCHEMA RAW;

-- ------------------------------------------------------------
-- 1. MEMBER RAW TABLE
-- Stores original member records as semi-structured VARIANT.
-- ------------------------------------------------------------

CREATE TABLE IF NOT EXISTS MEMBER_RAW (
    RAW_ID NUMBER AUTOINCREMENT START 1 INCREMENT 1,
    SOURCE_COUNTRY VARCHAR(5) NOT NULL,
    SOURCE_FILE VARCHAR(255) NOT NULL,
    SOURCE_ROW_NUMBER NUMBER,
    BATCH_ID VARCHAR(100) NOT NULL,
    RAW_RECORD VARIANT NOT NULL,
    INGESTED_AT TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

-- ------------------------------------------------------------
-- 2. REDEMPTION RAW TABLE
-- Stores original redemption feed records as VARIANT.
-- ------------------------------------------------------------

CREATE TABLE IF NOT EXISTS REDEMPTION_RAW (
    RAW_ID NUMBER AUTOINCREMENT START 1 INCREMENT 1,
    SOURCE_FILE VARCHAR(255) NOT NULL,
    BATCH_ID VARCHAR(100) NOT NULL,
    RAW_RECORD VARIANT NOT NULL,
    INGESTED_AT TIMESTAMP_NTZ DEFAULT CURRENT_TIMESTAMP()
);

-- ------------------------------------------------------------
-- 3. MEMBER FILE INTERNAL STAGE
-- Directory table enabled for file visibility.
-- ------------------------------------------------------------

CREATE STAGE IF NOT EXISTS MEMBER_FILE_STAGE
    DIRECTORY = (ENABLE = TRUE);

-- ------------------------------------------------------------
-- 4. JSON FILE FORMAT
-- Used for member JSONL and redemption JSON ingestion.
-- ------------------------------------------------------------

CREATE FILE FORMAT IF NOT EXISTS MEMBER_JSON_FORMAT
    TYPE = JSON
    COMPRESSION = AUTO
    SKIP_BYTE_ORDER_MARK = TRUE
    ALLOW_DUPLICATE = FALSE
    MULTI_LINE = TRUE;

-- ------------------------------------------------------------
-- 5. VERIFICATION
-- ------------------------------------------------------------

SHOW TABLES IN SCHEMA SKYPOINTS_DB.RAW;

SHOW STAGES IN SCHEMA SKYPOINTS_DB.RAW;

SHOW FILE FORMATS IN SCHEMA SKYPOINTS_DB.RAW;

-- Verify table structures
DESC TABLE SKYPOINTS_DB.RAW.MEMBER_RAW;

DESC TABLE SKYPOINTS_DB.RAW.REDEMPTION_RAW;
