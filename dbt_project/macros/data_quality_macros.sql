-- Data Quality Macros for dbt
-- Reusable macros for data quality checks and monitoring

{% macro log_quality_metrics() %}
    {% set log_query %}
        INSERT INTO data_quality_logs (run_id, table_name, metric_type, metric_value, timestamp)
        SELECT 
            '{{ run_id }}' as run_id,
            table_name,
            'overall_score' as metric_type,
            overall_score as metric_value,
            CURRENT_TIMESTAMP() as timestamp
        FROM {{ ref('int_quality_metrics') }}
    {% endset %}
    
    {% do log('Logging quality metrics for run: ' + run_id, info=True) %}
    {% do run_query(log_query) %}
{% endmacro %}

{% macro send_alerts_if_needed() %}
    {% set alert_check_query %}
        SELECT COUNT(*) as alert_count
        FROM {{ ref('data_quality_alerts') }}
        WHERE alert_status = 'NEW' AND priority_level IN ('CRITICAL', 'HIGH')
    {% endset %}
    
    {% set results = run_query(alert_check_query) %}
    {% set alert_count = results.columns[0].values()[0] %}
    
    {% if alert_count > 0 %}
        {% do log('Found ' + alert_count|string + ' critical/high alerts requiring attention', info=True) %}
        {% do send_notification(alert_count) %}
    {% endif %}
{% endmacro %}

{% macro set_schema_var() %}
    {% set schema_name %}
        SELECT CURRENT_SCHEMA()
    {% endset %}
    
    {% set results = run_query(schema_name) %}
    {% set current_schema = results.columns[0].values()[0] %}
    
    {% do set('current_schema', current_schema) %}
{% endmacro %}

{% macro check_data_freshness(table_name, timestamp_column, max_age_days=7) %}
    {% set freshness_query %}
        SELECT 
            '{{ table_name }}' as table_name,
            '{{ timestamp_column }}' as timestamp_column,
            MAX({{ timestamp_column }}) as latest_timestamp,
            CURRENT_TIMESTAMP() as checked_at,
            DATEDIFF(day, MAX({{ timestamp_column }}), CURRENT_TIMESTAMP()) as days_since_latest,
            CASE 
                WHEN DATEDIFF(day, MAX({{ timestamp_column }}), CURRENT_TIMESTAMP()) > {{ max_age_days }} THEN 'STALE'
                WHEN DATEDIFF(day, MAX({{ timestamp_column }}), CURRENT_TIMESTAMP()) > 3 THEN 'WARNING'
                ELSE 'FRESH'
            END as freshness_status
        FROM {{ table_name }}
    {% endset %}
    
    {% do run_query(freshness_query) %}
    {% return execute(freshness_query) %}
{% endmacro %}

{% macro check_null_percentages(table_name, columns) %}
    {% set null_checks %}
        SELECT 
            '{{ table_name }}' as table_name,
            column_name,
            COUNT(*) as total_rows,
            COUNT(CASE WHEN {{ column_name }} IS NULL THEN 1 END) as null_count,
            ROUND(COUNT(CASE WHEN {{ column_name }} IS NULL THEN 1 END) * 100.0 / COUNT(*), 2) as null_percentage
        FROM {{ table_name }}
        CROSS JOIN (VALUES {% for col in columns %} ('{{ col }}'){% if not loop.last %},{% endif %}{% endfor %}) as t(column_name)
        WHERE column_name = '{{ col }}'
        GROUP BY column_name
    {% endset %}
    
    {% do run_query(null_checks) %}
    {% return execute(null_checks) %}
{% endmacro %}

{% macro check_duplicate_records(table_name, key_columns) %}
    {% set duplicate_checks %}
        SELECT 
            '{{ table_name }}' as table_name,
            '{{ key_columns | join(", ") }}' as key_columns,
            COUNT(*) as total_rows,
            COUNT(DISTINCT {% for col in key_columns %}{{ col }}{% if not loop.last %}, {% endif %}{% endfor %}) as unique_count,
            COUNT(*) - COUNT(DISTINCT {% for col in key_columns %}{{ col }}{% if not loop.last %}, {% endif %}{% endfor %}) as duplicate_count,
            ROUND((COUNT(*) - COUNT(DISTINCT {% for col in key_columns %}{{ col }}{% if not loop.last %}, {% endif %}{% endfor %})) * 100.0 / COUNT(*), 2) as duplicate_percentage
        FROM {{ table_name }}
    {% endset %}
    
    {% do run_query(duplicate_checks) %}
    {% return execute(duplicate_checks) %}
{% endmacro %}

{% macro generate_quality_score(null_percentage, duplicate_percentage, freshness_days, expected_rows, actual_rows) %}
    {% set completeness_score = 100 - null_percentage %}
    {% set uniqueness_score = 100 - duplicate_percentage %}
    
    {% set freshness_score %}
        CASE 
            WHEN {{ freshness_days }} <= 1 THEN 100
            WHEN {{ freshness_days }} <= 3 THEN 80
            WHEN {{ freshness_days }} <= 7 THEN 60
            WHEN {{ freshness_days }} <= 14 THEN 40
            ELSE 20
        END
    {% endset %}
    
    {% set volume_score %}
        CASE 
            WHEN {{ actual_rows }} >= {{ expected_rows }} THEN 100
            WHEN {{ actual_rows }} >= {{ expected_rows * 0.8 }} THEN 80
            WHEN {{ actual_rows }} >= {{ expected_rows * 0.6 }} THEN 60
            WHEN {{ actual_rows }} >= {{ expected_rows * 0.4 }} THEN 40
            ELSE 20
        END
    {% endset %}
    
    {% set overall_score %}
        ({{ completeness_score }} * 0.35 + {{ uniqueness_score }} * 0.35 + {{ freshness_score }} * 0.20 + {{ volume_score }} * 0.10)
    {% endset %}
    
    {% return overall_score %}
{% endmacro %}

{% macro create_data_quality_alert(table_name, alert_type, severity, message, priority) %}
    {% set alert_insert %}
        INSERT INTO data_quality_alerts (
            alert_type,
            table_name,
            severity_score,
            alert_message,
            priority_level,
            alert_timestamp,
            alert_status,
            recommended_action
        ) VALUES (
            '{{ alert_type }}',
            '{{ table_name }}',
            {{ severity }},
            '{{ message }}',
            '{{ priority }}',
            CURRENT_TIMESTAMP(),
            'NEW',
            'Investigate further'
        )
    {% endset %}
    
    {% do run_query(alert_insert) %}
{% endmacro %}

{% macro check_referential_integrity(child_table, child_column, parent_table, parent_column) %}
    {% set ref_integrity_query %}
        SELECT 
            '{{ child_table }}' as child_table,
            '{{ child_column }}' as child_column,
            '{{ parent_table }}' as parent_table,
            '{{ parent_column }}' as parent_column,
            COUNT(*) as total_child_records,
            COUNT(CASE WHEN {{ child_column }} IS NULL THEN 1 END) as null_child_records,
            COUNT(CASE WHEN {{ child_column }} IS NOT NULL AND {{ child_column }} NOT IN (
                SELECT {{ parent_column }} FROM {{ parent_table }}
            ) THEN 1 END) as orphan_records,
            ROUND(COUNT(CASE WHEN {{ child_column }} IS NOT NULL AND {{ child_column }} NOT IN (
                SELECT {{ parent_column }} FROM {{ parent_table }}
            ) THEN 1 END) * 100.0 / COUNT(*), 2) as orphan_percentage
        FROM {{ child_table }}
    {% endset %}
    
    {% do run_query(ref_integrity_query) %}
    {% return execute(ref_integrity_query) %}
{% endmacro %}

{% macro validate_data_ranges(table_name, validations) %}
    {% set range_checks %}
        SELECT 
            '{{ table_name }}' as table_name,
            column_name,
            validation_type,
            validation_rule,
            COUNT(*) as total_rows,
            COUNT(CASE WHEN NOT ({{ validation_rule }}) THEN 1 END) as failed_validations,
            ROUND(COUNT(CASE WHEN NOT ({{ validation_rule }}) THEN 1 END) * 100.0 / COUNT(*), 2) as failure_percentage
        FROM {{ table_name }}
        CROSS JOIN (VALUES 
            {% for validation in validations %}
            ('{{ validation.column }}', '{{ validation.type }}', '{{ validation.rule }}')
            {% if not loop.last %},{% endif %}
            {% endfor %}
        ) as v(column_name, validation_type, validation_rule)
        WHERE column_name = column_name
        GROUP BY column_name, validation_type, validation_rule
    {% endset %}
    
    {% do run_query(range_checks) %}
    {% return execute(range_checks) %}
{% endmacro %}

{% macro send_notification(alert_count) %}
    -- This macro would integrate with your notification system
    -- Email, Slack, Teams, etc.
    {% do log('Sending notification for ' + alert_count|string + ' alerts', info=True) %}
    
    {% set notification_query %}
        INSERT INTO notification_queue (
            message_type,
            recipient,
            subject,
            message_body,
            priority,
            created_at
        ) VALUES (
            'data_quality_alert',
            'data-team@company.com',
            'Data Quality Alert - ' + {{ alert_count }} + ' issues detected',
            'Critical data quality issues require immediate attention. Please review the data quality dashboard.',
            'HIGH',
            CURRENT_TIMESTAMP()
        )
    {% endset %}
    
    {% do run_query(notification_query) %}
{% endmacro %}

{% macro generate_quality_dashboard() %}
    {% set dashboard_query %}
        WITH quality_summary AS (
            SELECT 
                table_name,
                overall_quality_score,
                freshness_status,
                high_null_columns,
                duplicate_issues,
                days_since_latest_data,
                monitoring_timestamp
            FROM {{ ref('data_quality_monitoring') }}
        ),
        alert_summary AS (
            SELECT 
                table_name,
                COUNT(*) as total_alerts,
                COUNT(CASE WHEN priority_level = 'CRITICAL' THEN 1 END) as critical_alerts,
                COUNT(CASE WHEN priority_level = 'HIGH' THEN 1 END) as high_alerts,
                COUNT(CASE WHEN priority_level = 'MEDIUM' THEN 1 END) as medium_alerts,
                COUNT(CASE WHEN priority_level = 'LOW' THEN 1 END) as low_alerts
            FROM {{ ref('data_quality_alerts') }}
            WHERE alert_status = 'NEW'
            GROUP BY table_name
        )
        SELECT 
            qs.table_name,
            qs.overall_quality_score,
            qs.freshness_status,
            qs.high_null_columns,
            qs.duplicate_issues,
            qs.days_since_latest_data,
            COALESCE(as_.total_alerts, 0) as total_alerts,
            COALESCE(as_.critical_alerts, 0) as critical_alerts,
            COALESCE(as_.high_alerts, 0) as high_alerts,
            COALESCE(as_.medium_alerts, 0) as medium_alerts,
            COALESCE(as_.low_alerts, 0) as low_alerts,
            qs.monitoring_timestamp
        FROM quality_summary qs
        LEFT JOIN alert_summary as_ ON qs.table_name = as_.table_name
        ORDER BY 
            CASE qs.overall_quality_score 
                WHEN 'POOR' THEN 1
                WHEN 'FAIR' THEN 2
                WHEN 'GOOD' THEN 3
            END,
            as_.critical_alerts DESC,
            as_.high_alerts DESC
    {% endset %}
    
    {% do run_query(dashboard_query) %}
    {% return execute(dashboard_query) %}
{% endmacro %}

{% macro quality_check_custom(table_name, check_type, check_config) %}
    -- Custom quality check macro for user-defined validations
    {% set custom_check_query %}
        SELECT 
            '{{ table_name }}' as table_name,
            '{{ check_type }}' as check_type,
            COUNT(*) as total_records,
            COUNT(CASE WHEN NOT ({{ check_config.validation_expression }}) THEN 1 END) as failed_records,
            ROUND(COUNT(CASE WHEN NOT ({{ check_config.validation_expression }}) THEN 1 END) * 100.0 / COUNT(*), 2) as failure_percentage,
            CURRENT_TIMESTAMP() as check_timestamp
        FROM {{ table_name }}
    {% endset %}
    
    {% do run_query(custom_check_query) %}
    {% return execute(custom_check_query) %}
{% endmacro %}
