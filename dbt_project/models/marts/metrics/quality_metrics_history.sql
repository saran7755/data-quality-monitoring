-- Quality Metrics History Model
-- Tracks historical quality metrics for trend analysis

WITH daily_snapshots AS (
    SELECT 
        CURRENT_DATE() as snapshot_date,
        table_name,
        total_rows,
        overall_null_pct,
        duplicate_primary_key_pct,
        days_since_latest,
        completeness_score,
        uniqueness_score,
        freshness_score,
        volume_score,
        overall_score,
        quality_tier,
        high_null_issue,
        medium_null_issue,
        duplicate_issue,
        stale_data_issue,
        warning_freshness_issue,
        low_volume_issue,
        has_issues
    FROM {{ ref('int_quality_metrics') }}
),

weekly_aggregates AS (
    SELECT 
        DATE_TRUNC('week', snapshot_date) as week_start,
        table_name,
        AVG(total_rows) as avg_total_rows,
        AVG(overall_null_pct) as avg_null_pct,
        AVG(duplicate_primary_key_pct) as avg_duplicate_pct,
        AVG(days_since_latest) as avg_days_since_latest,
        AVG(completeness_score) as avg_completeness_score,
        AVG(uniqueness_score) as avg_uniqueness_score,
        AVG(freshness_score) as avg_freshness_score,
        AVG(volume_score) as avg_volume_score,
        AVG(overall_score) as avg_overall_score,
        -- Count days with issues
        COUNT(*) as total_days_in_week,
        SUM(CASE WHEN has_issues = 1 THEN 1 ELSE 0 END) as days_with_issues,
        -- Quality tier distribution
        SUM(CASE WHEN quality_tier = 'EXCELLENT' THEN 1 ELSE 0 END) as excellent_days,
        SUM(CASE WHEN quality_tier = 'GOOD' THEN 1 ELSE 0 END) as good_days,
        SUM(CASE WHEN quality_tier = 'FAIR' THEN 1 ELSE 0 END) as fair_days,
        SUM(CASE WHEN quality_tier = 'POOR' THEN 1 ELSE 0 END) as poor_days,
        SUM(CASE WHEN quality_tier = 'CRITICAL' THEN 1 ELSE 0 END) as critical_days
    FROM daily_snapshots
    GROUP BY DATE_TRUNC('week', snapshot_date), table_name
),

trend_calculations AS (
    SELECT 
        week_start,
        table_name,
        avg_total_rows,
        avg_null_pct,
        avg_duplicate_pct,
        avg_days_since_latest,
        avg_completeness_score,
        avg_uniqueness_score,
        avg_freshness_score,
        avg_volume_score,
        avg_overall_score,
        total_days_in_week,
        days_with_issues,
        excellent_days,
        good_days,
        fair_days,
        poor_days,
        critical_days,
        -- Week-over-week changes
        LAG(avg_overall_score) OVER (PARTITION BY table_name ORDER BY week_start) as prev_week_score,
        avg_overall_score - LAG(avg_overall_score) OVER (PARTITION BY table_name ORDER BY week_start) as score_change,
        -- Trend direction
        CASE 
            WHEN avg_overall_score - LAG(avg_overall_score) OVER (PARTITION BY table_name ORDER BY week_start) > 2 THEN 'IMPROVING'
            WHEN avg_overall_score - LAG(avg_overall_score) OVER (PARTITION BY table_name ORDER BY week_start) < -2 THEN 'DECLINING'
            ELSE 'STABLE'
        END as trend_direction,
        -- 4-week moving average
        AVG(avg_overall_score) OVER (
            PARTITION BY table_name 
            ORDER BY week_start 
            ROWS BETWEEN 3 PRECEDING AND CURRENT ROW
        ) as moving_avg_4w,
        -- Volatility (standard deviation of scores)
        STDDEV(avg_overall_score) OVER (
            PARTITION BY table_name 
            ORDER BY week_start 
            ROWS BETWEEN 3 PRECEDING AND CURRENT ROW
        ) as score_volatility
    FROM weekly_aggregates
)

SELECT 
    week_start,
    table_name,
    avg_total_rows,
    avg_null_pct,
    avg_duplicate_pct,
    avg_days_since_latest,
    avg_completeness_score,
    avg_uniqueness_score,
    avg_freshness_score,
    avg_volume_score,
    avg_overall_score,
    score_change,
    trend_direction,
    moving_avg_4w,
    score_volatility,
    total_days_in_week,
    days_with_issues,
    excellent_days,
    good_days,
    fair_days,
    poor_days,
    critical_days,
    -- Performance indicators
    CASE 
        WHEN avg_overall_score >= 90 THEN 'EXCELLENT'
        WHEN avg_overall_score >= 80 THEN 'GOOD'
        WHEN avg_overall_score >= 70 THEN 'FAIR'
        WHEN avg_overall_score >= 60 THEN 'POOR'
        ELSE 'CRITICAL'
    END as performance_grade,
    -- Issue frequency
    ROUND(days_with_issues * 100.0 / total_days_in_week, 2) as issue_frequency_pct,
    -- Consistency score (inverse of volatility)
    CASE 
        WHEN score_volatility IS NULL THEN 100
        ELSE GREATEST(0, 100 - (score_volatility * 10))
    END as consistency_score,
    -- Overall assessment
    CASE 
        WHEN avg_overall_score >= 80 AND trend_direction = 'IMPROVING' AND days_with_issues = 0 THEN 'OPTIMAL'
        WHEN avg_overall_score >= 70 AND trend_direction IN ('IMPROVING', 'STABLE') THEN 'HEALTHY'
        WHEN avg_overall_score >= 60 AND trend_direction = 'DECLINING' THEN 'AT_RISK'
        WHEN avg_overall_score < 60 OR trend_direction = 'DECLINING' THEN 'CRITICAL'
        ELSE 'NEEDS_ATTENTION'
    END as overall_assessment,
    CURRENT_TIMESTAMP() as analysis_timestamp
FROM trend_calculations
WHERE prev_week_score IS NOT NULL  -- Only show weeks with previous data to compare
ORDER BY week_start DESC, table_name;
