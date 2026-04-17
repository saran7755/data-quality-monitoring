-- Core Data Quality Dashboard
-- Executive dashboard for data quality monitoring

WITH quality_metrics AS (
    SELECT * FROM {{ ref('int_quality_metrics') }}
),

alert_summary AS (
    SELECT 
        table_name,
        COUNT(*) as total_alerts,
        COUNT(CASE WHEN priority_level = 'CRITICAL' THEN 1 END) as critical_alerts,
        COUNT(CASE WHEN priority_level = 'HIGH' THEN 1 END) as high_alerts,
        COUNT(CASE WHEN priority_level = 'MEDIUM' THEN 1 END) as medium_alerts,
        COUNT(CASE WHEN priority_level = 'LOW' THEN 1 END) as low_alerts,
        MAX(alert_timestamp) as latest_alert_time
    FROM {{ ref('data_quality_alerts') }}
    WHERE alert_status = 'NEW'
    GROUP BY table_name
),

health_indicators AS (
    SELECT 
        qm.table_name,
        -- Overall health score (0-100)
        qm.overall_score as health_score,
        -- Risk level
        CASE 
            WHEN COALESCE(as_.critical_alerts, 0) > 0 THEN 'CRITICAL'
            WHEN COALESCE(as_.high_alerts, 0) > 0 THEN 'HIGH'
            WHEN COALESCE(as_.medium_alerts, 0) > 2 THEN 'MEDIUM'
            WHEN qm.stale_data_issue = 1 THEN 'HIGH'
            WHEN qm.warning_freshness_issue = 1 THEN 'MEDIUM'
            WHEN qm.quality_tier IN ('POOR', 'CRITICAL') THEN 'HIGH'
            WHEN qm.quality_tier = 'FAIR' THEN 'MEDIUM'
            ELSE 'LOW'
        END as risk_level,
        -- Action required
        CASE 
            WHEN COALESCE(as_.critical_alerts, 0) > 0 THEN 'IMMEDIATE'
            WHEN COALESCE(as_.high_alerts, 0) > 0 OR qm.stale_data_issue = 1 THEN 'URGENT'
            WHEN COALESCE(as_.medium_alerts, 0) > 2 OR qm.warning_freshness_issue = 1 THEN 'SOON'
            WHEN qm.quality_tier IN ('POOR', 'CRITICAL') THEN 'SOON'
            ELSE 'MONITOR'
        END as action_priority,
        -- Status indicators
        CASE 
            WHEN qm.has_issues = 1 THEN 'ISSUES_DETECTED'
            WHEN qm.overall_score >= 80 THEN 'HEALTHY'
            WHEN qm.overall_score >= 60 THEN 'NEEDS_ATTENTION'
            ELSE 'CRITICAL'
        END as overall_status
    FROM quality_metrics qm
    LEFT JOIN alert_summary as_ ON qm.table_name = as_.table_name
)

SELECT 
    -- Table information
    qm.table_name,
    qm.total_rows as current_row_count,
    qm.calculated_at as last_checked,
    
    -- Quality scores
    qm.overall_score,
    qm.quality_tier,
    qm.completeness_score,
    qm.uniqueness_score,
    qm.freshness_score,
    qm.volume_score,
    
    -- Health indicators
    hi.health_score,
    hi.risk_level,
    hi.action_priority,
    hi.overall_status,
    
    -- Alert summary
    COALESCE(as_.total_alerts, 0) as total_alerts,
    COALESCE(as_.critical_alerts, 0) as critical_alerts,
    COALESCE(as_.high_alerts, 0) as high_alerts,
    COALESCE(as_.medium_alerts, 0) as medium_alerts,
    COALESCE(as_.low_alerts, 0) as low_alerts,
    as_.latest_alert_time,
    
    -- Data issues
    qm.overall_null_pct,
    qm.duplicate_primary_key_pct,
    qm.days_since_latest,
    qm.high_null_issue,
    qm.medium_null_issue,
    qm.duplicate_issue,
    qm.stale_data_issue,
    qm.warning_freshness_issue,
    qm.low_volume_issue,
    qm.has_issues,
    
    -- Timestamps
    CURRENT_TIMESTAMP() as dashboard_refresh_time
    
FROM quality_metrics qm
LEFT JOIN alert_summary as_ ON qm.table_name = as_.table_name
LEFT JOIN health_indicators hi ON qm.table_name = hi.table_name
ORDER BY 
    CASE hi.risk_level 
        WHEN 'CRITICAL' THEN 1
        WHEN 'HIGH' THEN 2
        WHEN 'MEDIUM' THEN 3
        WHEN 'LOW' THEN 4
    END,
    hi.health_score DESC,
    qm.table_name;
