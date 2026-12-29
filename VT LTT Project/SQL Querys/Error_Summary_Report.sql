/*
====================================================================
                    LTT TEST ERROR SUMMARY REPORT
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
   - Errors are grouped using FRAME_TYPE and SIGNAL_NAME.
   - Each signal appears only once per frame type.
   - Different LIMITID and COMPARISON_VALUE entries are combined.

2. SOCKET INFORMATION
   - Supports 6 sockets numbered 0 to 5.
   - Combines affected sockets into a comma-separated list.
   - Displays ALL when every socket is affected.

3. FRAME CLASSIFICATION
   - FE_FRAME_LOG errors appear first.
   - FF_FRAME_LOG errors appear afterward.

4. TEST MODE
   - Extracts mode numbers from TEST_MODE.
   - Example: Mode 12: Continuous Operation -> 12
   - Combines unique mode numbers in ascending order.
   - Supports single-digit and multi-digit mode numbers.

5. SIGNAL VALUE RANGE
   - Calculates minimum and maximum numeric signal values.
   - Displays values with 3 decimal places.
   - Ignores nonnumeric signal values.

6. LIMIT CONDITION
   - Combines unique comparison conditions for each signal.
   - Multiple conditions are separated by commas.

7. ERROR START INFORMATION
   - First error occurrence based on DATE_TIME.
   - Includes the corresponding CYCLE_NUMBER.

8. ERROR STOP INFORMATION
   - Last recorded error occurrence based on DATE_TIME.
   - Includes the corresponding CYCLE_NUMBER.
   - Does not necessarily indicate error resolution.

9. TOTAL ERROR COUNT
   - Counts every logged occurrence of each signal.
   - Displayed immediately after Limit Condition.

10. SORTING
    - FE errors first, followed by FF errors.
    - Highest error count first within each frame type.

11. REMARK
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
 9. Error Start Cycle
10. Error Start Date Time
11. Error Stop Cycle
12. Error Stop Date Time
13. Remark

--------------------------------------------------------------------
IMPORTANT NOTES
--------------------------------------------------------------------

1. PRODUCT INDEPENDENCE
   - Change only @SCHEMA_NAME for another test database.
   - The database must contain the required error_log table.

2. UNIQUE SIGNAL GROUPING
   - Each SIGNAL_NAME appears once per FRAME_TYPE.
   - Different LIMITID and COMPARISON_VALUE records are combined.
   - The same signal may appear once under FE and once under FF.

3. SOCKET NUMBERING
   - Supports sockets 0, 1, 2, 3, 4, and 5.
   - ALL is displayed only when all six sockets are affected.
   - ALL does not mean every socket has the same error count.

4. TOTAL ERROR COUNT
   - Every database row represents one error occurrence.
   - Repeated errors within the same cycle are counted separately.
   - All sockets and test modes are included.
   - NULL or unexpected socket numbers are also included.

5. TEST MODE EXTRACTION
   - Extracts the first numeric sequence from TEST_MODE.
   - Supports multi-digit modes such as 10, 12, and 15.
   - Duplicate mode numbers are removed.
   - Mode numbers are sorted numerically.
   - If another number appears before the mode number,
     the extracted result may be incorrect.

6. SIGNAL VALUE RANGE
   - SIGNAL_VALUE is stored as VARCHAR.
   - Only valid numeric values are included.
   - Minimum and maximum values are calculated across
     all occurrences of the signal within its frame type.
   - Values are displayed with 3 decimal places.
   - If no numeric values exist, Value Range returns NULL.
   - The range represents logged values, not configured limits.

7. LIMIT CONDITION
   - All unique comparison conditions are combined.
   - Duplicate conditions are removed.
   - Multiple conditions are separated by commas.
   - Long lists may be truncated by GROUP_CONCAT limits.

8. ERROR START INFORMATION
   - Uses the earliest DATE_TIME for each signal and frame type.
   - The corresponding CYCLE_NUMBER is displayed.
   - ID resolves identical timestamps.
   - Cycle numbering may reset during testing.

9. ERROR STOP INFORMATION
   - Uses the latest DATE_TIME for each signal and frame type.
   - The corresponding CYCLE_NUMBER is displayed.
   - Error Stop does not necessarily mean error resolution.

10. TIMESTAMP PRECISION
    - DATE_TIME uses DATETIME(3).
    - Millisecond precision is supported.
    - Accuracy depends on the logging system.

11. FRAME TYPE FILTERING
    - Only FE_FRAME_LOG and FF_FRAME_LOG are included.
    - Other frame types are excluded.

12. REMARK COLUMN
    - Blank column intended for manual analysis.
    - Remarks entered in Excel are not saved to MySQL.

13. DATABASE SAFETY
    - Query is read-only.
    - No database records are modified.
    - PREPARE, EXECUTE, and DEALLOCATE PREPARE are used
      to execute the dynamically generated SELECT.

14. PERFORMANCE CONSIDERATIONS
    - Large databases may require additional processing time.
    - ROW_NUMBER() identifies first and last occurrences.
    - GROUP_CONCAT() combines modes, sockets, and conditions.
    - GROUP_CONCAT output depends on group_concat_max_len.
    - Appropriate indexes may improve performance.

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

-- Dynamic SQL allows the schema name to be configured.
-- Backticks in the schema name are escaped.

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

        -- Identify the first occurrence of each signal
        -- within its frame type.
        ROW_NUMBER() OVER (
            PARTITION BY
                FRAME_TYPE,
                SIGNAL_NAME
            ORDER BY
                DATE_TIME ASC,
                ID ASC
        ) AS FIRST_ERROR_RANK,

        -- Identify the last occurrence of each signal
        -- within its frame type.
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

    -- Include only FE and FF frame errors.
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

        -- Extract and combine unique test mode numbers.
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

        -- Minimum recorded numeric signal value.
        MIN(
            CASE
                WHEN TRIM(SIGNAL_VALUE) REGEXP
                     ''^-?[0-9]+([.][0-9]+)?$''
                THEN CAST(SIGNAL_VALUE AS DECIMAL(20,6))
            END
        ) AS MIN_VALUE,

        -- Maximum recorded numeric signal value.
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

        -- Cycle number of the first recorded error.
        MAX(
            CASE
                WHEN FIRST_ERROR_RANK = 1
                THEN CYCLE_NUMBER
            END
        ) AS ERROR_START_CYCLE,

        -- Timestamp of the first recorded error.
        MIN(DATE_TIME) AS ERROR_START_DATE_TIME,

        -- Cycle number of the last recorded error.
        MAX(
            CASE
                WHEN LAST_ERROR_RANK = 1
                THEN CYCLE_NUMBER
            END
        ) AS ERROR_STOP_CYCLE,

        -- Timestamp of the last recorded error.
        MAX(DATE_TIME) AS ERROR_STOP_DATE_TIME,

        -- Total occurrences of this signal within its frame type.
        COUNT(*) AS TOTAL_ERROR_COUNT

    FROM RankedErrors

    -- Group only by frame type and signal name.
    GROUP BY
        FRAME_TYPE,
        SIGNAL_NAME
)

SELECT

    -- Generate serial numbers based on report sorting.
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

    -- Failed signal name.
    SIGNAL_NAME AS `Parameter`,

    -- Display ALL when all six sockets are affected.
    CASE
        WHEN SOCKET_COUNT = 6
             AND SOCKET_LIST = ''0,1,2,3,4,5''
        THEN ''ALL''
        ELSE SOCKET_LIST
    END AS `Sockets`,

    -- Unique test mode numbers.
    TEST_MODES AS `Test Mode`,

    -- Signal value range with three decimal places.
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

    -- Combined configured limit conditions.
    LIMIT_CONDITIONS AS `Limit Condition`,

    -- Total logged error occurrences.
    TOTAL_ERROR_COUNT AS `Total Error Count`,

    -- First recorded error cycle.
    ERROR_START_CYCLE AS `Error Start Cycle`,

    -- First recorded error timestamp.
    ERROR_START_DATE_TIME AS `Error Start Date Time`,

    -- Last recorded error cycle.
    ERROR_STOP_CYCLE AS `Error Stop Cycle`,

    -- Last recorded error timestamp.
    ERROR_STOP_DATE_TIME AS `Error Stop Date Time`,

    -- Blank field for manual observations.
    '''' AS `Remark`

FROM ErrorSummary

ORDER BY `No.`'

);


-- ================================================================
-- STEP 3: EXECUTE REPORT
-- ================================================================

-- Prepare the dynamically generated SQL statement.
PREPARE stmt FROM @SQL_QUERY;

-- Execute the query and display the error summary.
EXECUTE stmt;

-- Release the prepared statement.
DEALLOCATE PREPARE stmt;