
-- =====================================================
-- SKYPOINTS ETL PROJECT
-- Script: 01_database_setup.sql
-- Purpose: Create database and schemas
-- =====================================================

-- Create project database
CREATE DATABASE IF NOT EXISTS SKYPOINTS_DB;

-- Create required schemas
CREATE SCHEMA IF NOT EXISTS SKYPOINTS_DB.RAW;
CREATE SCHEMA IF NOT EXISTS SKYPOINTS_DB.STAGING;
CREATE SCHEMA IF NOT EXISTS SKYPOINTS_DB.TARGET;

-- Set project context
USE DATABASE SKYPOINTS_DB;
USE SCHEMA RAW;

-- Verify database and schemas
SHOW SCHEMAS IN DATABASE SKYPOINTS_DB;

-- Explicit schema verification
SELECT
    CATALOG_NAME AS DATABASE_NAME,
    SCHEMA_NAME
FROM SKYPOINTS_DB.INFORMATION_SCHEMA.SCHEMATA
WHERE SCHEMA_NAME IN ('RAW', 'STAGING', 'TARGET')
ORDER BY SCHEMA_NAME;
