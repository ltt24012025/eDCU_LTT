/*
====================================================================
               CONSOLIDATED LIFETIME TEST ERROR SUMMARY REPORT
====================================================================

Purpose:
    Generate a consolidated FE/FF error summary for product
    validation, endurance, and lifetime testing.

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

1. UNIQUE SIGNAL IDENTIFICATION
   - Errors are grouped by FRAME_TYPE and SIGNAL_NAME.
   - Each signal appears only once per frame type.
   - Different LIMITID and COMPARISON_VALUE entries are combined.

2. SOCKET INFORMATION
   - Supports 6 sockets numbered 0 to 5.
   - Displays affected sockets or ALL.
   - Provides individual error counts for each socket.

3. FRAME CLASSIFICATION
   - FE_FRAME_LOG errors appear first.
   - FF_FRAME_LOG errors appear afterward.

4. TEST MODE
   - Extracts numeric mode identifiers from TEST_MODE.
   - Supports multi-digit modes such as 10, 12, and 15.
   - Combines unique mode numbers in ascending order.

5. SIGNAL VALUE RANGE
   - Calculates minimum and maximum numeric signal values.
   - Displays values with 3 decimal places.

6. LIMIT CONDITION
   - Combines unique comparison conditions.
   - Includes Excel CSV compatibility handling.

7. ERROR START AND STOP
   - Uses DATE_TIME and ID to identify first and last errors.
   - Displays corresponding cycle numbers and timestamps.

8. ERROR COUNT
   - Counts all occurrences of each signal per frame type.
   - Provides socket-wise counts and total error count.

9. SORTING
   - FE errors first, followed by FF errors.
   - Highest error count first within each frame type.

10. REMARK
    - Blank column for manual observations.

--------------------------------------------------------------------
FINAL OUTPUT COLUMN ORDER
--------------------------------------------------------------------

 1. No.
 2. Frame Type
 3. Parameter
 4. Sockets
 5. Test Mode
 6. Value Range
 7. Limit Condition
 8. Total Error Count
 9. SOCKET_0
10. SOCKET_1
11. SOCKET_2
12. SOCKET_3
13. SOCKET_4
14. SOCKET_5
15. Error Start Cycle
16. Error Start Date Time
17. Error Stop Cycle
18. Error Stop Date Time
19. Remark

--------------------------------------------------------------------
IMPORTANT NOTES
--------------------------------------------------------------------

1. PRODUCT INDEPENDENCE
   - Change only @SCHEMA_NAME for another test database.
   - The database must contain the required error_log table.

2. UNIQUE SIGNAL GROUPING
   - Each SIGNAL_NAME appears once per FRAME_TYPE.
   - Different limit conditions are combined.
   - The same signal may appear once under FE and once under FF.

3. SOCKET NUMBERING
   - Supports sockets 0, 1, 2, 3, 4, and 5.
   - ALL means the error occurred on all six sockets.
   - ALL does not imply equal counts across sockets.

4. ERROR COUNTING
   - Every error_log row counts as one occurrence.
   - Repeated errors within the same cycle are counted.
   - TOTAL_ERROR_COUNT includes NULL or unexpected socket numbers.
   - Such records are excluded from SOCKET_0 through SOCKET_5.

5. TEST MODE EXTRACTION
   - Extracts the first numeric sequence from TEST_MODE.
   - Duplicate mode numbers are removed.
   - Mode numbers are sorted numerically.
   - Descriptions containing numbers before the mode identifier
     may produce incorrect extraction.

6. SIGNAL VALUE RANGE
   - SIGNAL_VALUE is stored as VARCHAR.
   - Only numeric values are included.
   - Values are rounded to 3 decimal places.
   - If no numeric values exist, Value Range returns NULL.

7. LIMIT CONDITION AND EXCEL
   - Unique limit conditions are combined.
   - Values beginning with =, +, -, or @ receive a leading
     apostrophe to help prevent Excel formula interpretation.
   - For reliable CSV import, set Limit Condition to Text
     using Excel Power Query.

8. ERROR START AND STOP
   - Start represents the earliest recorded occurrence.
   - Stop represents the latest recorded occurrence.
   - Cycle numbers correspond to those error records.
   - Stop does not necessarily mean the issue was resolved.

9. DATABASE SAFETY
   - Query is read-only.
   - No database records are modified.

10. PERFORMANCE
    - ROW_NUMBER() identifies first and last occurrences.
    - GROUP_CONCAT() combines modes, sockets, and conditions.
    - Long concatenated values may be truncated according
      to group_concat_max_len.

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

SET @SQL_QUERY = CONCAT(

'WITH RankedErrors AS (

    SELECT
        ID,
        FRAME_TYPE,
        SIGNAL_NAME,
        COMPARISON_VALUE,
        SOCKET_NUMBER,
        TEST_MODE,
        SIGNAL_VALUE,
        CYCLE_NUMBER,
        DATE_TIME,

        -- Identify first occurrence of each signal and frame type.
        ROW_NUMBER() OVER (
            PARTITION BY
                FRAME_TYPE,
                SIGNAL_NAME
            ORDER BY
                DATE_TIME ASC,
                ID ASC
        ) AS FIRST_ERROR_RANK,

        -- Identify last occurrence of each signal and frame type.
        ROW_NUMBER() OVER (
            PARTITION BY
                FRAME_TYPE,
                SIGNAL_NAME
            ORDER BY
                DATE_TIME DESC,
                ID DESC
        ) AS LAST_ERROR_RANK

    FROM `',
    REPLACE(@SCHEMA_NAME, '`', '``'),
    '`.error_log

    WHERE FRAME_TYPE IN (
        ''FE_FRAME_LOG'',
        ''FF_FRAME_LOG''
    )
),

ErrorSummary AS (

    SELECT
        FRAME_TYPE,
        SIGNAL_NAME,

        -- Count affected sockets.
        COUNT(DISTINCT SOCKET_NUMBER) AS SOCKET_COUNT,

        -- Combine affected socket numbers.
        GROUP_CONCAT(
            DISTINCT SOCKET_NUMBER
            ORDER BY SOCKET_NUMBER
            SEPARATOR '',''
        ) AS SOCKET_LIST,

        -- Extract unique test mode numbers.
        GROUP_CONCAT(
            DISTINCT CAST(
                REGEXP_SUBSTR(
                    TEST_MODE,
                    ''[0-9]+''
                ) AS UNSIGNED
            )
            ORDER BY
                CAST(
                    REGEXP_SUBSTR(
                        TEST_MODE,
                        ''[0-9]+''
                    ) AS UNSIGNED
                )
            SEPARATOR '',''
        ) AS TEST_MODES,

        -- Minimum numeric signal value.
        MIN(
            CASE
                WHEN TRIM(SIGNAL_VALUE) REGEXP
                     ''^-?[0-9]+([.][0-9]+)?$''
                THEN CAST(SIGNAL_VALUE AS DECIMAL(20,6))
            END
        ) AS MIN_VALUE,

        -- Maximum numeric signal value.
        MAX(
            CASE
                WHEN TRIM(SIGNAL_VALUE) REGEXP
                     ''^-?[0-9]+([.][0-9]+)?$''
                THEN CAST(SIGNAL_VALUE AS DECIMAL(20,6))
            END
        ) AS MAX_VALUE,

        -- Combine unique limit conditions.
        GROUP_CONCAT(
            DISTINCT COMPARISON_VALUE
            ORDER BY COMPARISON_VALUE
            SEPARATOR '', ''
        ) AS LIMIT_CONDITIONS,

        -- Total error occurrences across all sockets.
        COUNT(*) AS TOTAL_ERROR_COUNT,

        -- ========================================================
        -- SOCKET-WISE ERROR COUNTS
        -- ========================================================

        SUM(CASE WHEN SOCKET_NUMBER = 0 THEN 1 ELSE 0 END)
            AS SOCKET_0,

        SUM(CASE WHEN SOCKET_NUMBER = 1 THEN 1 ELSE 0 END)
            AS SOCKET_1,

        SUM(CASE WHEN SOCKET_NUMBER = 2 THEN 1 ELSE 0 END)
            AS SOCKET_2,

        SUM(CASE WHEN SOCKET_NUMBER = 3 THEN 1 ELSE 0 END)
            AS SOCKET_3,

        SUM(CASE WHEN SOCKET_NUMBER = 4 THEN 1 ELSE 0 END)
            AS SOCKET_4,

        SUM(CASE WHEN SOCKET_NUMBER = 5 THEN 1 ELSE 0 END)
            AS SOCKET_5,

        -- ========================================================
        -- ERROR START AND STOP INFORMATION
        -- ========================================================

        -- Cycle of first recorded error.
        MAX(
            CASE
                WHEN FIRST_ERROR_RANK = 1
                THEN CYCLE_NUMBER
            END
        ) AS ERROR_START_CYCLE,

        -- First recorded error timestamp.
        MIN(DATE_TIME) AS ERROR_START_DATE_TIME,

        -- Cycle of last recorded error.
        MAX(
            CASE
                WHEN LAST_ERROR_RANK = 1
                THEN CYCLE_NUMBER
            END
        ) AS ERROR_STOP_CYCLE,

        -- Last recorded error timestamp.
        MAX(DATE_TIME) AS ERROR_STOP_DATE_TIME

    FROM RankedErrors

    GROUP BY
        FRAME_TYPE,
        SIGNAL_NAME
)

SELECT

    -- Serial number based on report sorting.
    ROW_NUMBER() OVER (
        ORDER BY
            CASE
                WHEN FRAME_TYPE = ''FE_FRAME_LOG'' THEN 1
                WHEN FRAME_TYPE = ''FF_FRAME_LOG'' THEN 2
                ELSE 3
            END,
            TOTAL_ERROR_COUNT DESC,
            SIGNAL_NAME
    ) AS `No.`,

    -- Frame classification.
    FRAME_TYPE AS `Frame Type`,

    -- Signal name.
    SIGNAL_NAME AS `Parameter`,

    -- Affected sockets.
    CASE
        WHEN SOCKET_COUNT = 6
             AND SOCKET_LIST = ''0,1,2,3,4,5''
        THEN ''ALL''
        ELSE SOCKET_LIST
    END AS `Sockets`,

    -- Test mode numbers.
    TEST_MODES AS `Test Mode`,

    -- Signal value range with 3 decimal places.
    CASE
        WHEN MIN_VALUE IS NULL THEN NULL

        WHEN ROUND(MIN_VALUE, 3) = ROUND(MAX_VALUE, 3)
        THEN CAST(
            CAST(
                ROUND(MIN_VALUE, 3)
                AS DECIMAL(20,3)
            ) AS CHAR
        )

        ELSE CONCAT(
            CAST(
                CAST(
                    ROUND(MIN_VALUE, 3)
                    AS DECIMAL(20,3)
                ) AS CHAR
            ),
            ''-'',
            CAST(
                CAST(
                    ROUND(MAX_VALUE, 3)
                    AS DECIMAL(20,3)
                ) AS CHAR
            )
        )
    END AS `Value Range`,

    -- Excel-compatible limit condition.
    CASE
        WHEN LEFT(TRIM(LIMIT_CONDITIONS), 1)
             IN (''='', ''+'', ''-'', ''@'')
        THEN CONCAT(CHAR(39), LIMIT_CONDITIONS)
        ELSE LIMIT_CONDITIONS
    END AS `Limit Condition`,

    -- Total errors.
    TOTAL_ERROR_COUNT AS `Total Error Count`,

    -- Socket-wise counts.
    SOCKET_0,
    SOCKET_1,
    SOCKET_2,
    SOCKET_3,
    SOCKET_4,
    SOCKET_5,

    -- First error information.
    ERROR_START_CYCLE AS `Error Start Cycle`,
    ERROR_START_DATE_TIME AS `Error Start Date Time`,

    -- Last error information.
    ERROR_STOP_CYCLE AS `Error Stop Cycle`,
    ERROR_STOP_DATE_TIME AS `Error Stop Date Time`,

    -- Blank remark field.
    '''' AS `Remark`

FROM ErrorSummary

ORDER BY `No.`'

);


-- ================================================================
-- STEP 3: EXECUTE REPORT
-- ================================================================

PREPARE stmt FROM @SQL_QUERY;

EXECUTE stmt;

DEALLOCATE PREPARE stmt;