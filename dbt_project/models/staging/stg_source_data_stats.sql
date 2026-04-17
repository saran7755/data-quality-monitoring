-- Source Data Statistics Staging Model
-- Collects basic statistics from all source tables for quality monitoring

WITH source_table_stats AS (
    -- Customer table statistics
    SELECT 
        'RAW.CUSTOMERS' as table_name,
        'customer_id' as primary_key,
        COUNT(*) as total_rows,
        COUNT(CASE WHEN customer_id IS NULL THEN 1 END) as null_primary_key,
        COUNT(CASE WHEN email IS NULL THEN 1 END) as null_email,
        COUNT(CASE WHEN created_at IS NULL THEN 1 END) as null_created_at,
        COUNT(DISTINCT customer_id) as unique_primary_key,
        MAX(created_at) as latest_timestamp,
        CURRENT_TIMESTAMP() as checked_at
    FROM {{ source('raw_data', 'customers') }}
    
    UNION ALL
    
    -- Product table statistics
    SELECT 
        'RAW.PRODUCTS' as table_name,
        'product_id' as primary_key,
        COUNT(*) as total_rows,
        COUNT(CASE WHEN product_id IS NULL THEN 1 END) as null_primary_key,
        COUNT(CASE WHEN product_name IS NULL THEN 1 END) as null_product_name,
        COUNT(CASE WHEN price IS NULL THEN 1 END) as null_price,
        COUNT(DISTINCT product_id) as unique_primary_key,
        MAX(created_at) as latest_timestamp,
        CURRENT_TIMESTAMP() as checked_at
    FROM {{ source('raw_data', 'products') }}
    
    UNION ALL
    
    -- Order table statistics
    SELECT 
        'RAW.ORDERS' as table_name,
        'order_id' as primary_key,
        COUNT(*) as total_rows,
        COUNT(CASE WHEN order_id IS NULL THEN 1 END) as null_primary_key,
        COUNT(CASE WHEN customer_id IS NULL THEN 1 END) as null_customer_id,
        COUNT(CASE WHEN order_date IS NULL THEN 1 END) as null_order_date,
        COUNT(DISTINCT order_id) as unique_primary_key,
        MAX(order_date) as latest_timestamp,
        CURRENT_TIMESTAMP() as checked_at
    FROM {{ source('raw_data', 'orders') }}
    
    UNION ALL
    
    -- Order items table statistics
    SELECT 
        'RAW.ORDER_ITEMS' as table_name,
        'order_item_id' as primary_key,
        COUNT(*) as total_rows,
        COUNT(CASE WHEN order_item_id IS NULL THEN 1 END) as null_primary_key,
        COUNT(CASE WHEN order_id IS NULL THEN 1 END) as null_order_id,
        COUNT(CASE WHEN product_id IS NULL THEN 1 END) as null_product_id,
        COUNT(DISTINCT order_item_id) as unique_primary_key,
        MAX(created_at) as latest_timestamp,
        CURRENT_TIMESTAMP() as checked_at
    FROM {{ source('raw_data', 'order_items') }}
),

calculated_metrics AS (
    SELECT 
        table_name,
        primary_key,
        total_rows,
        null_primary_key,
        null_email,
        null_created_at,
        null_product_name,
        null_price,
        null_customer_id,
        null_order_date,
        null_order_id,
        null_product_id,
        unique_primary_key,
        latest_timestamp,
        checked_at,
        -- Calculate null percentages
        ROUND(null_primary_key * 100.0 / total_rows, 2) as null_primary_key_pct,
        ROUND(null_email * 100.0 / total_rows, 2) as null_email_pct,
        ROUND(null_created_at * 100.0 / total_rows, 2) as null_created_at_pct,
        ROUND(null_product_name * 100.0 / total_rows, 2) as null_product_name_pct,
        ROUND(null_price * 100.0 / total_rows, 2) as null_price_pct,
        ROUND(null_customer_id * 100.0 / total_rows, 2) as null_customer_id_pct,
        ROUND(null_order_date * 100.0 / total_rows, 2) as null_order_date_pct,
        ROUND(null_order_id * 100.0 / total_rows, 2) as null_order_id_pct,
        ROUND(null_product_id * 100.0 / total_rows, 2) as null_product_id_pct,
        -- Calculate duplicate percentages
        ROUND((total_rows - unique_primary_key) * 100.0 / total_rows, 2) as duplicate_primary_key_pct,
        -- Calculate data freshness
        DATEDIFF(day, latest_timestamp, checked_at) as days_since_latest,
        -- Overall null percentage (average of all null columns)
        ROUND(
            (null_primary_key + COALESCE(null_email, 0) + COALESCE(null_created_at, 0) + 
             COALESCE(null_product_name, 0) + COALESCE(null_price, 0) + 
             COALESCE(null_customer_id, 0) + COALESCE(null_order_date, 0) + 
             COALESCE(null_order_id, 0) + COALESCE(null_product_id, 0)) * 100.0 / 
            (total_rows * 
             CASE 
                 WHEN table_name = 'RAW.CUSTOMERS' THEN 3
                 WHEN table_name = 'RAW.PRODUCTS' THEN 3
                 WHEN table_name = 'RAW.ORDERS' THEN 3
                 WHEN table_name = 'RAW.ORDER_ITEMS' THEN 3
                 ELSE 1
             END), 2) as overall_null_pct
    FROM source_table_stats
)

SELECT 
    table_name,
    primary_key,
    total_rows,
    null_primary_key,
    null_email,
    null_created_at,
    null_product_name,
    null_price,
    null_customer_id,
    null_order_date,
    null_order_id,
    null_product_id,
    unique_primary_key,
    latest_timestamp,
    checked_at,
    null_primary_key_pct,
    null_email_pct,
    null_created_at_pct,
    null_product_name_pct,
    null_price_pct,
    null_customer_id_pct,
    null_order_date_pct,
    null_order_id_pct,
    null_product_id_pct,
    duplicate_primary_key_pct,
    days_since_latest,
    overall_null_pct
FROM calculated_metrics
ORDER BY table_name;
