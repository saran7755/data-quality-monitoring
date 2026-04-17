-- Data Quality Summary Monitoring Model
-- High-level summary for executive monitoring

WITH quality_dashboard AS (
    SELECT * FROM {{ ref('core_data_quality_dashboard') }}
),

alerts_summary AS (
    SELECT 
        COUNT(*) as total_alerts,
        COUNT(CASE WHEN priority_level = 'CRITICAL' THEN 1 END) as critical_alerts,
        COUNT(CASE WHEN priority_level = 'HIGH' THEN 1 END) as high_alerts,
        COUNT(CASE WHEN priority_level = 'MEDIUM' THEN 1 END) as medium_alerts,
        COUNT(CASE WHEN priority_level = 'LOW' THEN 1 END) as low_alerts,
        COUNT(CASE WHEN alert_status = 'NEW' THEN 1 END) as new_alerts,
        COUNT(CASE WHEN alert_status = 'ACKNOWLEDGED' THEN 1 END) as acknowledged_alerts,
        COUNT(CASE WHEN alert_status = 'RESOLVED' THEN 1 END) as resolved_alerts
    FROM {{ ref('data_quality_alerts') }}
),

overall_metrics AS (
    SELECT 
        COUNT(*) as total_tables_monitored,
        COUNT(CASE WHEN overall_score >= 80 THEN 1 END) as healthy_tables,
        COUNT(CASE WHEN overall_score >= 60 AND overall_score < 80 THEN 1 END) as tables_needing_attention,
        COUNT(CASE WHEN overall_score < 60 THEN 1 END) as critical_tables,
        ROUND(AVG(overall_score), 2) as average_quality_score,
        MAX(overall_score) as best_score,
        MIN(overall_score) as worst_score,
        COUNT(CASE WHEN has_issues = 1 THEN 1 END) as tables_with_issues,
        ROUND(AVG(days_since_latest), 2) as average_data_freshness_days,
        ROUND(AVG(overall_null_pct), 2) as average_null_percentage
    FROM quality_dashboard
),

risk_distribution AS (
    SELECT 
        risk_level,
        COUNT(*) as table_count,
        ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM quality_dashboard), 2) as percentage
    FROM quality_dashboard
    GROUP BY risk_level
),

quality_tier_distribution AS (
    SELECT 
        quality_tier,
        COUNT(*) as table_count,
        ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM quality_dashboard), 2) as percentage
    FROM quality_dashboard
    GROUP BY quality_tier
),

action_priority_summary AS (
    SELECT 
        action_priority,
        COUNT(*) as table_count,
        ROUND(COUNT(*) * 100.0 / (SELECT COUNT(*) FROM quality_dashboard), 2) as percentage
    FROM quality_dashboard
    GROUP BY action_priority
)

SELECT 
    -- Overall metrics
    om.total_tables_monitored,
    om.healthy_tables,
    om.tables_needing_attention,
    om.critical_tables,
    om.average_quality_score,
    om.best_score,
    om.worst_score,
    om.tables_with_issues,
    om.average_data_freshness_days,
    om.average_null_percentage,
    
    -- Alert summary
    als.total_alerts,
    als.critical_alerts,
    als.high_alerts,
    als.medium_alerts,
    als.low_alerts,
    als.new_alerts,
    als.acknowledged_alerts,
    als.resolved_alerts,
    
    -- Health indicators
    CASE 
        WHEN om.critical_alerts > 0 OR om.critical_tables > 0 THEN 'CRITICAL'
        WHEN om.high_alerts > 2 OR om.tables_needing_attention > om.healthy_tables THEN 'WARNING'
        WHEN om.average_quality_score >= 80 AND om.new_alerts <= 2 THEN 'HEALTHY'
        ELSE 'NEEDS_ATTENTION'
    END as overall_system_health,
    
    -- Risk distribution
    (SELECT table_count FROM risk_distribution WHERE risk_level = 'CRITICAL') as critical_risk_tables,
    (SELECT table_count FROM risk_distribution WHERE risk_level = 'HIGH') as high_risk_tables,
    (SELECT table_count FROM risk_distribution WHERE risk_level = 'MEDIUM') as medium_risk_tables,
    (SELECT table_count FROM risk_distribution WHERE risk_level = 'LOW') as low_risk_tables,
    
    -- Quality tier distribution
    (SELECT table_count FROM quality_tier_distribution WHERE quality_tier = 'EXCELLENT') as excellent_tables,
    (SELECT table_count FROM quality_tier_distribution WHERE quality_tier = 'GOOD') as good_tables,
    (SELECT table_count FROM quality_tier_distribution WHERE quality_tier = 'FAIR') as fair_tables,
    (SELECT table_count FROM quality_tier_distribution WHERE quality_tier = 'POOR') as poor_tables,
    (SELECT table_count FROM quality_tier_distribution WHERE quality_tier = 'CRITICAL') as critical_quality_tables,
    
    -- Action priorities
    (SELECT table_count FROM action_priority_summary WHERE action_priority = 'IMMEDIATE') as immediate_action_tables,
    (SELECT table_count FROM action_priority_summary WHERE action_priority = 'URGENT') as urgent_action_tables,
    (SELECT table_count FROM action_priority_summary WHERE action_priority = 'SOON') as soon_action_tables,
    (SELECT table_count FROM action_priority_summary WHERE action_priority = 'MONITOR') as monitor_tables,
    
    -- Timestamps
    CURRENT_TIMESTAMP() as summary_generated_at,
    (SELECT MAX(dashboard_refresh_time) FROM quality_dashboard) as latest_data_refresh
    
FROM overall_metrics om, alerts_summary als;
