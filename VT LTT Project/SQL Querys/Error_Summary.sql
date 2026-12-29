/*
====================================================================
                 SOCKET-WISE ERROR SUMMARY REPORT
====================================================================

Project:
    eDCU 48V High Temperature Life Test

Database:
    edcu_48v_high_temperature_life_test_pv_19_11_2026_20_22_23

Source Table:
    error_log

Purpose:
    Generate a socket-wise error summary for FE and FF frame logs
    recorded during eDCU validation testing.

Description:
    This query identifies unique error categories and calculates
    the number of error occurrences for each TestStand socket.

    The test system consists of 6 sockets numbered from 0 to 5.

--------------------------------------------------------------------
FEATURES
--------------------------------------------------------------------

1. FRAME TYPE
   - Includes FE_FRAME_LOG and FF_FRAME_LOG.
   - FE errors are displayed first.
   - FF errors are displayed afterward.

2. UNIQUE ERROR IDENTIFICATION
   Errors are grouped using:
   - LIMITID
   - FRAME_TYPE
   - SIGNAL_NAME
   - COMPARISON_VALUE

   Each unique combination represents one error category.

3. SOCKET-WISE ERROR COUNT
   - SOCKET_0 : Errors recorded on Socket 0
   - SOCKET_1 : Errors recorded on Socket 1
   - SOCKET_2 : Errors recorded on Socket 2
   - SOCKET_3 : Errors recorded on Socket 3
   - SOCKET_4 : Errors recorded on Socket 4
   - SOCKET_5 : Errors recorded on Socket 5

4. TOTAL ERROR COUNT
   - Counts all recorded occurrences of each error category.
   - Includes repeated errors across different test cycles.
   - Includes errors from all sockets.

5. SORTING
   - FE_FRAME_LOG appears first.
   - FF_FRAME_LOG appears second.
   - Errors within each frame type are sorted by highest
     occurrence count.

6. REMARK
   - Adds an empty column for manual observations.
   - Intended for use after exporting results to Excel.

--------------------------------------------------------------------
IMPORTANT NOTES
--------------------------------------------------------------------

- Socket numbering starts from 0 and ends at 5.

- Every row in error_log is counted as one error occurrence.

- The query does not modify the database.

- LIMITID and COMPARISON_VALUE are used for grouping but are
  not displayed in the final output.

- The same SIGNAL_NAME may appear multiple times if it has
  different LIMITID or COMPARISON_VALUE values.

- TOTAL_ERRORS includes records with NULL or unexpected socket
  numbers, although such records are not counted in SOCKET_0
  through SOCKET_5.

====================================================================
*/


-- ================================================================
-- STEP 1: SELECT ERROR INFORMATION
-- ================================================================

SELECT

    -- Frame type: FE_FRAME_LOG or FF_FRAME_LOG
    FRAME_TYPE,

    -- Name of the signal that generated the error
    SIGNAL_NAME,


    -- ============================================================
    -- STEP 2: SOCKET-WISE ERROR COUNT
    -- ============================================================

    -- Count error occurrences recorded on Socket 0
    SUM(
        CASE WHEN SOCKET_NUMBER = 0 THEN 1 ELSE 0 END
    ) AS SOCKET_0,

    -- Count error occurrences recorded on Socket 1
    SUM(
        CASE WHEN SOCKET_NUMBER = 1 THEN 1 ELSE 0 END
    ) AS SOCKET_1,

    -- Count error occurrences recorded on Socket 2
    SUM(
        CASE WHEN SOCKET_NUMBER = 2 THEN 1 ELSE 0 END
    ) AS SOCKET_2,

    -- Count error occurrences recorded on Socket 3
    SUM(
        CASE WHEN SOCKET_NUMBER = 3 THEN 1 ELSE 0 END
    ) AS SOCKET_3,

    -- Count error occurrences recorded on Socket 4
    SUM(
        CASE WHEN SOCKET_NUMBER = 4 THEN 1 ELSE 0 END
    ) AS SOCKET_4,

    -- Count error occurrences recorded on Socket 5
    SUM(
        CASE WHEN SOCKET_NUMBER = 5 THEN 1 ELSE 0 END
    ) AS SOCKET_5,


    -- ============================================================
    -- STEP 3: TOTAL ERROR COUNT
    -- ============================================================

    -- Count all occurrences of this unique error category
    -- across all sockets, cycles, and test modes
    COUNT(*) AS TOTAL_ERRORS,


    -- ============================================================
    -- STEP 4: REMARK COLUMN
    -- ============================================================

    -- Empty column for manual analysis after exporting to Excel
    -- Examples:
    -- Known Issue
    -- Under Investigation
    -- Limit Setting Issue
    -- Intermittent Failure
    '' AS REMARK


-- ================================================================
-- STEP 5: SOURCE DATABASE AND TABLE
-- ================================================================

FROM
    edcu_48v_high_temperature_life_test_pv_19_11_2026_20_22_23.error_log


-- ================================================================
-- STEP 6: FRAME TYPE FILTER
-- ================================================================

-- Include only FE and FF frame error records
WHERE
    FRAME_TYPE IN (
        'FE_FRAME_LOG',
        'FF_FRAME_LOG'
    )


-- ================================================================
-- STEP 7: GROUP UNIQUE ERRORS
-- ================================================================

-- Each unique combination of the following fields represents
-- one error category.
GROUP BY
    LIMITID,
    FRAME_TYPE,
    SIGNAL_NAME,
    COMPARISON_VALUE


-- ================================================================
-- STEP 8: SORT ERROR SUMMARY
-- ================================================================

-- Sorting priority:
-- 1. FE_FRAME_LOG errors first
-- 2. FF_FRAME_LOG errors second
-- 3. Highest total error count first within each frame type

ORDER BY

    CASE
        WHEN FRAME_TYPE = 'FE_FRAME_LOG' THEN 1
        WHEN FRAME_TYPE = 'FF_FRAME_LOG' THEN 2
    END,

    TOTAL_ERRORS DESC;