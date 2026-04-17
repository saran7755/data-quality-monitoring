-- Data Quality Alerts Model
-- Generates alerts for data quality issues that need attention

WITH quality_metrics AS (
    SELECT * FROM {{ ref('int_quality_metrics') }}
),

config AS (
    SELECT * FROM {{ ref('stg_data_quality_config') }}
),

null_rate_alerts AS (
    SELECT 
        'HIGH_NULL_RATE' as alert_type,
        qm.table_name,
        'multiple_columns' as column_name,
        qm.overall_null_pct as severity_score,
        CONCAT('High null rate (', qm.overall_null_pct, '%) detected in table ', qm.table_name) as alert_message,
        CASE 
            WHEN qm.overall_null_pct > 20 THEN 'CRITICAL'
            WHEN qm.overall_null_pct > 10 THEN 'HIGH'
            WHEN qm.overall_null_pct > 5 THEN 'MEDIUM'
            ELSE 'LOW'
        END as priority_level,
        CURRENT_TIMESTAMP() as alert_timestamp,
        'NEW' as alert_status,
        'Investigate data source and ETL process for null values' as recommended_action
    FROM quality_metrics qm
    WHERE qm.overall_null_pct > 5
),

duplicate_alerts AS (
    SELECT 
        'DUPLICATE_RECORDS' as alert_type,
        qm.table_name,
        'primary_key' as column_name,
        qm.duplicate_primary_key_pct as severity_score,
        CONCAT('High duplicate rate (', qm.duplicate_primary_key_pct, '%) in primary key of table ', qm.table_name) as alert_message,
        CASE 
            WHEN qm.duplicate_primary_key_pct > 10 THEN 'CRITICAL'
            WHEN qm.duplicate_primary_key_pct > 5 THEN 'HIGH'
            WHEN qm.duplicate_primary_key_pct > 1 THEN 'MEDIUM'
            ELSE 'LOW'
        END as priority_level,
        CURRENT_TIMESTAMP() as alert_timestamp,
        'NEW' as alert_status,
        'Review data deduplication logic and primary key constraints' as recommended_action
    FROM quality_metrics qm
    WHERE qm.duplicate_primary_key_pct > 1
),

freshness_alerts AS (
    SELECT 
        'STALE_DATA' as alert_type,
        qm.table_name,
        'timestamp_column' as column_name,
        qm.days_since_latest as severity_score,
        CONCAT('Data is stale (', qm.days_since_latest, ' days old) in table ', qm.table_name) as alert_message,
        CASE 
            WHEN qm.days_since_latest > 14 THEN 'CRITICAL'
            WHEN qm.days_since_latest > 7 THEN 'HIGH'
            WHEN qm.days_since_latest > 3 THEN 'MEDIUM'
            ELSE 'LOW'
        END as priority_level,
        CURRENT_TIMESTAMP() as alert_timestamp,
        'NEW' as alert_status,
        'Check data pipeline and source system for data freshness issues' as recommended_action
    FROM quality_metrics qm
    WHERE qm.days_since_latest > 3
),

volume_alerts AS (
    SELECT 
        'LOW_VOLUME' as alert_type,
        qm.table_name,
        'row_count' as column_name,
        ABS(qm.total_rows - qc.expected_min_rows) * 100.0 / qc.expected_min_rows as severity_score,
        CONCAT('Low row count (', qm.total_rows, ') detected in table ', qm.table_name, ', expected minimum: ', qc.expected_min_rows) as alert_message,
        CASE 
            WHEN qm.total_rows < qc.expected_min_rows * 0.3 THEN 'CRITICAL'
            WHEN qm.total_rows < qc.expected_min_rows * 0.5 THEN 'HIGH'
            WHEN qm.total_rows < qc.expected_min_rows * 0.7 THEN 'MEDIUM'
            ELSE 'LOW'
        END as priority_level,
        CURRENT_TIMESTAMP() as alert_timestamp,
        'NEW' as alert_status,
        'Verify data ingestion process and check for missing data loads' as recommended_action
    FROM quality_metrics qm
    JOIN config qc ON qm.table_name = qc.table_name AND qc.alert_level = 'MEDIUM'
    WHERE qm.total_rows < qc.expected_min_rows
),

quality_score_alerts AS (
    SELECT 
        'POOR_QUALITY_SCORE' as alert_type,
        qm.table_name,
        'overall_score' as column_name,
        qm.overall_score as severity_score,
        CONCAT('Poor overall quality score (', qm.overall_score, ') for table ', qm.table_name) as alert_message,
        CASE 
            WHEN qm.overall_score < 40 THEN 'CRITICAL'
            WHEN qm.overall_score < 60 THEN 'HIGH'
            WHEN qm.overall_score < 70 THEN 'MEDIUM'
            ELSE 'LOW'
        END as priority_level,
        CURRENT_TIMESTAMP() as alert_timestamp,
        'NEW' as alert_status,
        'Comprehensive data quality review and remediation required' as recommended_action
    FROM quality_metrics qm
    WHERE qm.overall_score < 70
),

all_alerts AS (
    SELECT * FROM null_rate_alerts
    UNION ALL
    SELECT * FROM duplicate_alerts
    UNION ALL
    SELECT * FROM freshness_alerts
    UNION ALL
    SELECT * FROM volume_alerts
    UNION ALL
    SELECT * FROM quality_score_alerts
)

SELECT 
    alert_type,
    table_name,
    column_name,
    severity_score,
    alert_message,
    priority_level,
    alert_timestamp,
    alert_status,
    recommended_action,
    -- Generate unique alert ID for tracking
    CONCAT(
        alert_type, '_',
        REPLACE(table_name, '.', '_'), '_',
        REPLACE(column_name, '.', '_'), '_',
        TO_VARCHAR(alert_timestamp, 'YYYYMMDDHH24MISS')
    ) as alert_id,
    -- Additional metadata
    CURRENT_TIMESTAMP() as created_at,
    'data_quality_monitoring' as source_system
FROM all_alerts
ORDER BY 
    CASE priority_level 
        WHEN 'CRITICAL' THEN 1
        WHEN 'HIGH' THEN 2
        WHEN 'MEDIUM' THEN 3
        WHEN 'LOW' THEN 4
    END,
    alert_timestamp DESC;
