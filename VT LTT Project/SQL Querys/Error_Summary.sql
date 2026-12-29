/*
====================================================================
                 LTT SOCKET-WISE ERROR SUMMARY REPORT
====================================================================

Purpose:
    Generate a socket-wise error summary for FE and FF frame logs
    recorded during product validation, endurance, or lifetime tests.

Applicability:
    Product-independent. Supports any test database containing
    the required error_log table structure.

Configuration:
    Change only @SCHEMA_NAME to select the required test database.

Database Requirements:
    MySQL 8.0 or later
    Table: error_log

--------------------------------------------------------------------
REPORT FEATURES
--------------------------------------------------------------------

1. FRAME CLASSIFICATION
   - Includes FE_FRAME_LOG and FF_FRAME_LOG.
   - FE errors appear first, followed by FF errors.

2. UNIQUE SIGNAL IDENTIFICATION
   Errors are grouped using:
   - FRAME_TYPE
   - SIGNAL_NAME

   Each signal appears only once per frame type.

   Different LIMITID and COMPARISON_VALUE entries for the same
   signal are combined into one summary row.

3. SOCKET-WISE ERROR COUNT
   Supports 6 TestStand sockets numbered 0 to 5.

   - SOCKET_0 : Error occurrences on Socket 0
   - SOCKET_1 : Error occurrences on Socket 1
   - SOCKET_2 : Error occurrences on Socket 2
   - SOCKET_3 : Error occurrences on Socket 3
   - SOCKET_4 : Error occurrences on Socket 4
   - SOCKET_5 : Error occurrences on Socket 5

4. TOTAL ERROR COUNT
   - Counts all recorded occurrences of each signal.
   - Includes repeated errors across test cycles and modes.
   - Combines errors associated with different limit conditions.

5. SORTING
   - FE_FRAME_LOG errors appear first.
   - FF_FRAME_LOG errors appear second.
   - Highest error count first within each frame type.

6. REMARK
   - Adds a blank column for manual observations.

--------------------------------------------------------------------
IMPORTANT NOTES
--------------------------------------------------------------------

- Socket numbering starts from 0 and ends at 5.
- Every row in error_log is counted as one error occurrence.
- Each SIGNAL_NAME appears once per FRAME_TYPE.
- The same signal can appear once under FE and once under FF.
- TOTAL_ERRORS includes records with NULL or unexpected socket
  numbers, although they are not counted in SOCKET_0 to SOCKET_5.
- This query is read-only and does not modify database records.

====================================================================
*/


-- ================================================================
-- STEP 1: CONFIGURATION
-- ================================================================

-- Change only this schema name for another test database.
SET @SCHEMA_NAME =
'edcu_48v_high_temperature_life_test_pv_19_11_2026_20_22_23';


-- ================================================================
-- STEP 2: BUILD DYNAMIC SQL QUERY
-- ================================================================

-- MySQL does not support schema variables directly in FROM.
-- Dynamic SQL is used to select the required schema.
-- Backticks in the schema name are escaped.

SET @SQL_QUERY = CONCAT(

'SELECT

    -- ============================================================
    -- FRAME AND SIGNAL INFORMATION
    -- ============================================================

    -- Frame type: FE_FRAME_LOG or FF_FRAME_LOG
    FRAME_TYPE,

    -- Name of the signal that generated the error
    SIGNAL_NAME,


    -- ============================================================
    -- SOCKET-WISE ERROR COUNT
    -- ============================================================

    -- Number of errors recorded on Socket 0
    SUM(
        CASE WHEN SOCKET_NUMBER = 0 THEN 1 ELSE 0 END
    ) AS SOCKET_0,

    -- Number of errors recorded on Socket 1
    SUM(
        CASE WHEN SOCKET_NUMBER = 1 THEN 1 ELSE 0 END
    ) AS SOCKET_1,

    -- Number of errors recorded on Socket 2
    SUM(
        CASE WHEN SOCKET_NUMBER = 2 THEN 1 ELSE 0 END
    ) AS SOCKET_2,

    -- Number of errors recorded on Socket 3
    SUM(
        CASE WHEN SOCKET_NUMBER = 3 THEN 1 ELSE 0 END
    ) AS SOCKET_3,

    -- Number of errors recorded on Socket 4
    SUM(
        CASE WHEN SOCKET_NUMBER = 4 THEN 1 ELSE 0 END
    ) AS SOCKET_4,

    -- Number of errors recorded on Socket 5
    SUM(
        CASE WHEN SOCKET_NUMBER = 5 THEN 1 ELSE 0 END
    ) AS SOCKET_5,


    -- ============================================================
    -- TOTAL ERROR COUNT
    -- ============================================================

    -- Count all logged occurrences for this signal and frame type.
    -- Includes errors from different LIMITID and COMPARISON_VALUE.
    COUNT(*) AS TOTAL_ERRORS,


    -- ============================================================
    -- REMARK COLUMN
    -- ============================================================

    -- Blank field for manual analysis after exporting to Excel.
    '''' AS REMARK


FROM `',
REPLACE(@SCHEMA_NAME, '`', '``'),
'`.error_log


-- ================================================================
-- FRAME TYPE FILTER
-- ================================================================

-- Include only FE and FF frame errors.
WHERE FRAME_TYPE IN (
    ''FE_FRAME_LOG'',
    ''FF_FRAME_LOG''
)


-- ================================================================
-- UNIQUE SIGNAL GROUPING
-- ================================================================

-- Each signal appears only once per frame type.
-- All limit variations for the same signal are combined.
GROUP BY
    FRAME_TYPE,
    SIGNAL_NAME


-- ================================================================
-- SORTING
-- ================================================================

-- FE errors first, followed by FF errors.
-- Highest error count first within each frame type.
ORDER BY

    CASE
        WHEN FRAME_TYPE = ''FE_FRAME_LOG'' THEN 1
        WHEN FRAME_TYPE = ''FF_FRAME_LOG'' THEN 2
        ELSE 3
    END,

    TOTAL_ERRORS DESC'

);


-- ================================================================
-- STEP 3: EXECUTE REPORT
-- ================================================================

-- Prepare the dynamically generated SQL statement.
PREPARE stmt FROM @SQL_QUERY;

-- Execute and display the socket-wise error summary.
EXECUTE stmt;

-- Release the prepared statement.
DEALLOCATE PREPARE stmt;