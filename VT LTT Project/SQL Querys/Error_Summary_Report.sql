/*
====================================================================
                    ERROR SUMMARY REPORT
====================================================================

Purpose:
    Generate a consolidated FE/FF error summary for eDCU testing.

Configuration:
    Change only @SCHEMA_NAME to run the report on another database.

Features:
    - 6 sockets (0 to 5)
    - FE errors first, followed by FF errors
    - Highest error count first within each frame type
    - Unique error grouping by limit, frame, signal and condition
    - Affected sockets and test modes combined
    - Signal value range with 3 decimal places
    - First recorded cycle number
    - Total error count
    - Blank Remark column

====================================================================
*/


-- ================================================================
-- STEP 1: CONFIGURATION
-- ================================================================

-- Change the schema name here
SET @SCHEMA_NAME =
'edcu_48v_high_temperature_life_test_pv_19_11_2026_20_22_23';


-- ================================================================
-- STEP 2: BUILD DYNAMIC SQL QUERY
-- ================================================================

SET @SQL_QUERY = CONCAT(

'WITH ErrorSummary AS (

    SELECT

        -- Unique error identification
        LIMITID,
        FRAME_TYPE,
        SIGNAL_NAME,
        COMPARISON_VALUE,

        -- Count the number of affected sockets
        COUNT(DISTINCT SOCKET_NUMBER) AS SOCKET_COUNT,

        -- Combine affected socket numbers
        GROUP_CONCAT(
            DISTINCT SOCKET_NUMBER
            ORDER BY SOCKET_NUMBER
            SEPARATOR '',''
        ) AS SOCKET_LIST,

        -- Combine unique test modes
        GROUP_CONCAT(
            DISTINCT TEST_MODE
            ORDER BY TEST_MODE
            SEPARATOR '', ''
        ) AS TEST_MODES,

        -- Minimum recorded numeric signal value
        MIN(
            CASE
                WHEN TRIM(SIGNAL_VALUE) REGEXP
                     ''^-?[0-9]+([.][0-9]+)?$''
                THEN CAST(SIGNAL_VALUE AS DECIMAL(20,6))
            END
        ) AS MIN_VALUE,

        -- Maximum recorded numeric signal value
        MAX(
            CASE
                WHEN TRIM(SIGNAL_VALUE) REGEXP
                     ''^-?[0-9]+([.][0-9]+)?$''
                THEN CAST(SIGNAL_VALUE AS DECIMAL(20,6))
            END
        ) AS MAX_VALUE,

        -- Earliest cycle number for this error
        MIN(CYCLE_NUMBER) AS START_CYCLE,

        -- Total occurrences of this error
        COUNT(*) AS TOTAL_ERROR_COUNT

    FROM `',
    REPLACE(@SCHEMA_NAME, '`', '``'),
    '`.error_log

    -- Include only FE and FF frame errors
    WHERE FRAME_TYPE IN (
        ''FE_FRAME_LOG'',
        ''FF_FRAME_LOG''
    )

    -- Group unique errors
    GROUP BY
        LIMITID,
        FRAME_TYPE,
        SIGNAL_NAME,
        COMPARISON_VALUE
)

SELECT

    -- Generate serial numbers
    ROW_NUMBER() OVER (
        ORDER BY
            CASE
                WHEN FRAME_TYPE = ''FE_FRAME_LOG'' THEN 1
                WHEN FRAME_TYPE = ''FF_FRAME_LOG'' THEN 2
                ELSE 3
            END,
            TOTAL_ERROR_COUNT DESC,
            SIGNAL_NAME,
            LIMITID
    ) AS `No.`,

    -- Frame category
    FRAME_TYPE AS `Frame Type`,

    -- Failed signal
    SIGNAL_NAME AS `Parameter`,

    -- Display ALL when all 6 sockets are affected
    CASE
        WHEN SOCKET_COUNT = 6
             AND SOCKET_LIST = ''0,1,2,3,4,5''
        THEN ''ALL''
        ELSE SOCKET_LIST
    END AS `Sockets`,

    -- Test modes where the error occurred
    TEST_MODES AS `Test Mode`,

    -- Signal value range with 3 decimal places
    CASE
        WHEN MIN_VALUE IS NULL THEN NULL

        WHEN ROUND(MIN_VALUE, 3) = ROUND(MAX_VALUE, 3)
        THEN CAST(
            CAST(ROUND(MIN_VALUE, 3) AS DECIMAL(20,3))
            AS CHAR
        )

        ELSE CONCAT(
            CAST(
                CAST(ROUND(MIN_VALUE, 3) AS DECIMAL(20,3))
                AS CHAR
            ),
            ''-'',
            CAST(
                CAST(ROUND(MAX_VALUE, 3) AS DECIMAL(20,3))
                AS CHAR
            )
        )
    END AS `Value Range`,

    -- Configured limit condition
    COMPARISON_VALUE AS `Limit Condition`,

    -- First recorded cycle number
    START_CYCLE AS `Start Cycle`,

    -- Total logged occurrences
    TOTAL_ERROR_COUNT AS `Total Error Count`,

    -- Blank field for manual analysis
    '''' AS `Remark`

FROM ErrorSummary

ORDER BY `No.`'

);


-- ================================================================
-- STEP 3: EXECUTE THE QUERY
-- ================================================================

-- Prepare the dynamically generated SQL
PREPARE stmt FROM @SQL_QUERY;

-- Execute and display the error summary
EXECUTE stmt;

-- Release the prepared statement
DEALLOCATE PREPARE stmt;