-- Data Quality Configuration Staging Model
-- Central configuration for quality thresholds and monitoring parameters

WITH quality_config AS (
    SELECT 
        -- Table configurations
        'RAW.CUSTOMERS' as table_name,
        1000 as expected_min_rows,
        1000000 as expected_max_rows,
        5.0 as max_null_percentage,
        1.0 as max_duplicate_percentage,
        7 as max_freshness_days,
        'customer_id' as primary_key,
        ARRAY_CONSTRUCT('customer_id', 'email', 'created_at') as critical_columns
    UNION ALL
    SELECT 
        'RAW.PRODUCTS' as table_name,
        10 as expected_min_rows,
        10000 as expected_max_rows,
        5.0 as max_null_percentage,
        1.0 as max_duplicate_percentage,
        30 as max_freshness_days,
        'product_id' as primary_key,
        ARRAY_CONSTRUCT('product_id', 'product_name', 'price') as critical_columns
    UNION ALL
    SELECT 
        'RAW.ORDERS' as table_name,
        1000 as expected_min_rows,
        1000000 as expected_max_rows,
        5.0 as max_null_percentage,
        1.0 as max_duplicate_percentage,
        3 as max_freshness_days,
        'order_id' as primary_key,
        ARRAY_CONSTRUCT('order_id', 'customer_id', 'order_date', 'order_amount') as critical_columns
    UNION ALL
    SELECT 
        'RAW.ORDER_ITEMS' as table_name,
        1000 as expected_min_rows,
        5000000 as expected_max_rows,
        5.0 as max_null_percentage,
        1.0 as max_duplicate_percentage,
        3 as max_freshness_days,
        'order_item_id' as primary_key,
        ARRAY_CONSTRUCT('order_item_id', 'order_id', 'product_id', 'quantity') as critical_columns
),

alert_thresholds AS (
    SELECT 
        'CRITICAL' as alert_level,
        20.0 as null_percentage_threshold,
        10.0 as duplicate_percentage_threshold,
        14 as freshness_days_threshold,
        50.0 as row_count_change_threshold
    UNION ALL
    SELECT 
        'HIGH' as alert_level,
        10.0 as null_percentage_threshold,
        5.0 as duplicate_percentage_threshold,
        7 as freshness_days_threshold,
        25.0 as row_count_change_threshold
    UNION ALL
    SELECT 
        'MEDIUM' as alert_level,
        5.0 as null_percentage_threshold,
        1.0 as duplicate_percentage_threshold,
        3 as freshness_days_threshold,
        10.0 as row_count_change_threshold
    UNION ALL
    SELECT 
        'LOW' as alert_level,
        1.0 as null_percentage_threshold,
        0.1 as duplicate_percentage_threshold,
        1 as freshness_days_threshold,
        5.0 as row_count_change_threshold
),

quality_weights AS (
    SELECT 
        'completeness' as metric_type,
        0.35 as weight
    UNION ALL
    SELECT 
        'uniqueness' as metric_type,
        0.35 as weight
    UNION ALL
    SELECT 
        'freshness' as metric_type,
        0.20 as weight
    UNION ALL
    SELECT 
        'volume' as metric_type,
        0.10 as weight
)

SELECT 
    qc.table_name,
    qc.expected_min_rows,
    qc.expected_max_rows,
    qc.max_null_percentage,
    qc.max_duplicate_percentage,
    qc.max_freshness_days,
    qc.primary_key,
    qc.critical_columns,
    at.alert_level,
    at.null_percentage_threshold,
    at.duplicate_percentage_threshold,
    at.freshness_days_threshold,
    at.row_count_change_threshold,
    qw.metric_type,
    qw.weight,
    CURRENT_TIMESTAMP() as config_updated_at
FROM quality_config qc
CROSS JOIN alert_thresholds at
CROSS JOIN quality_weights qw
ORDER BY qc.table_name, at.alert_level, qw.metric_type
