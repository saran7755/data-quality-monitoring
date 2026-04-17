-- Intermediate Quality Metrics Model
-- Calculates detailed quality metrics for each table

WITH source_stats AS (
    SELECT * FROM {{ ref('stg_source_data_stats') }}
),

config AS (
    SELECT * FROM {{ ref('stg_data_quality_config') }}
),

quality_scores AS (
    SELECT 
        ss.table_name,
        ss.total_rows,
        ss.overall_null_pct,
        ss.duplicate_primary_key_pct,
        ss.days_since_latest,
        qc.expected_min_rows,
        qc.expected_max_rows,
        qc.max_null_percentage,
        qc.max_duplicate_percentage,
        qc.max_freshness_days,
        -- Completeness score (0-100)
        CASE 
            WHEN ss.overall_null_pct > qc.max_null_percentage THEN 0
            ELSE 100 - (ss.overall_null_pct * 2)  -- Penalty for nulls
        END as completeness_score,
        -- Uniqueness score (0-100)
        CASE 
            WHEN ss.duplicate_primary_key_pct > qc.max_duplicate_percentage THEN 0
            ELSE 100 - (ss.duplicate_primary_key_pct * 5)  -- Penalty for duplicates
        END as uniqueness_score,
        -- Freshness score (0-100)
        CASE 
            WHEN ss.days_since_latest > qc.max_freshness_days THEN 0
            WHEN ss.days_since_latest <= 1 THEN 100
            WHEN ss.days_since_latest <= 3 THEN 80
            WHEN ss.days_since_latest <= 7 THEN 60
            WHEN ss.days_since_latest <= 14 THEN 40
            ELSE 20
        END as freshness_score,
        -- Volume score (0-100)
        CASE 
            WHEN ss.total_rows < qc.expected_min_rows THEN 0
            WHEN ss.total_rows > qc.expected_max_rows THEN 80
            WHEN ss.total_rows >= qc.expected_min_rows * 0.9 THEN 100
            WHEN ss.total_rows >= qc.expected_min_rows * 0.7 THEN 80
            WHEN ss.total_rows >= qc.expected_min_rows * 0.5 THEN 60
            WHEN ss.total_rows >= qc.expected_min_rows * 0.3 THEN 40
            ELSE 20
        END as volume_score
    FROM source_stats ss
    JOIN config qc ON ss.table_name = qc.table_name
    WHERE qc.alert_level = 'MEDIUM'  -- Use medium thresholds for scoring
),

weighted_scores AS (
    SELECT 
        table_name,
        total_rows,
        overall_null_pct,
        duplicate_primary_key_pct,
        days_since_latest,
        completeness_score,
        uniqueness_score,
        freshness_score,
        volume_score,
        -- Calculate weighted overall score
        (completeness_score * 0.35 + uniqueness_score * 0.35 + freshness_score * 0.20 + volume_score * 0.10) as overall_score,
        -- Quality tier classification
        CASE 
            WHEN (completeness_score * 0.35 + uniqueness_score * 0.35 + freshness_score * 0.20 + volume_score * 0.10) >= 90 THEN 'EXCELLENT'
            WHEN (completeness_score * 0.35 + uniqueness_score * 0.35 + freshness_score * 0.20 + volume_score * 0.10) >= 80 THEN 'GOOD'
            WHEN (completeness_score * 0.35 + uniqueness_score * 0.35 + freshness_score * 0.20 + volume_score * 0.10) >= 70 THEN 'FAIR'
            WHEN (completeness_score * 0.35 + uniqueness_score * 0.35 + freshness_score * 0.20 + volume_score * 0.10) >= 60 THEN 'POOR'
            ELSE 'CRITICAL'
        END as quality_tier
    FROM quality_scores
),

issue_flags AS (
    SELECT 
        ws.*,
        -- Flag issues based on thresholds
        CASE WHEN ws.overall_null_pct > 10 THEN 1 ELSE 0 END as high_null_issue,
        CASE WHEN ws.overall_null_pct > 5 AND ws.overall_null_pct <= 10 THEN 1 ELSE 0 END as medium_null_issue,
        CASE WHEN ws.duplicate_primary_key_pct > 5 THEN 1 ELSE 0 END as duplicate_issue,
        CASE WHEN ws.days_since_latest > 7 THEN 1 ELSE 0 END as stale_data_issue,
        CASE WHEN ws.days_since_latest > 3 AND ws.days_since_latest <= 7 THEN 1 ELSE 0 END as warning_freshness_issue,
        CASE WHEN ws.total_rows < (SELECT expected_min_rows FROM config WHERE table_name = ws.table_name AND alert_level = 'MEDIUM') THEN 1 ELSE 0 END as low_volume_issue,
        -- Overall issue flag
        CASE 
            WHEN ws.overall_score < 60 THEN 1
            WHEN ws.overall_null_pct > 10 OR ws.duplicate_primary_key_pct > 5 OR ws.days_since_latest > 7 THEN 1
            ELSE 0
        END as has_issues
    FROM weighted_scores ws
)

SELECT 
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
    has_issues,
    CURRENT_TIMESTAMP() as calculated_at
FROM issue_flags
ORDER BY overall_score DESC, table_name;
