"""
Data Quality Monitoring Airflow DAG
Orchestrates the data quality monitoring workflow.
"""

from datetime import datetime, timedelta
from airflow import DAG
from airflow.operators.bash import BashOperator
from airflow.operators.python import PythonOperator
from airflow.providers.snowflake.operators.snowflake import SnowflakeOperator
from airflow.sensors.external_task import ExternalTaskSensor
from airflow.utils.email import send_email_smtp

# Default arguments for the DAG
default_args = {
    'owner': 'data-quality-team',
    'depends_on_past': False,
    'start_date': datetime(2024, 1, 1),
    'email_on_failure': True,
    'email_on_retry': False,
    'retries': 2,
    'retry_delay': timedelta(minutes=5),
    'email': ['data-team@company.com'],
}

# Create the DAG
dag = DAG(
    'data_quality_monitoring',
    default_args=default_args,
    description='Data Quality Monitoring Workflow',
    schedule_interval='0 6 * * *',  # Daily at 6 AM
    catchup=False,
    tags=['data-quality', 'monitoring'],
    max_active_runs=1,
)

# Task 1: Run dbt models for data quality
run_dbt_models = BashOperator(
    task_id='run_dbt_quality_models',
    bash_command=(
        'cd /opt/airflow/dags/../dbt_project && '
        'dbt run --select +data_quality --target prod'
    ),
    dag=dag,
)

# Task 2: Run dbt tests
run_dbt_tests = BashOperator(
    task_id='run_dbt_quality_tests',
    bash_command=(
        'cd /opt/airflow/dags/../dbt_project && '
        'dbt test --select data_quality --target prod'
    ),
    dag=dag,
)

# Task 3: Generate quality report
def generate_quality_report(**context):
    """Generate and send quality report."""
    import sys
    sys.path.append('/opt/airflow/dags/../scripts')
    from run_quality_checks import QualityCheckRunner
    
    project_root = '/opt/airflow/dags/..'
    runner = QualityCheckRunner(project_root)
    
    # Get quality results
    results = runner.get_quality_results()
    
    # Check for alerts
    alerts = runner.check_alerts()
    
    # Send notifications if needed
    if alerts:
        runner.send_notifications(alerts)
    
    # Generate report
    report_file = runner.generate_report({
        'quality_results': results,
        'alerts': alerts,
        'dag_run_id': context['dag_run'].run_id
    })
    
    return report_file

generate_report = PythonOperator(
    task_id='generate_quality_report',
    python_callable=generate_quality_report,
    dag=dag,
)

# Task 4: Check for critical alerts and send notifications
def check_critical_alerts(**context):
    """Check for critical alerts and send immediate notifications."""
    import sys
    sys.path.append('/opt/airflow/dags/../scripts')
    from run_quality_checks import QualityCheckRunner
    
    project_root = '/opt/airflow/dags/..'
    runner = QualityCheckRunner(project_root)
    
    alerts = runner.check_alerts()
    critical_alerts = [a for a in alerts if a.get('priority_level') == 'CRITICAL']
    
    if critical_alerts:
        # Send immediate notification
        subject = f"CRITICAL Data Quality Alert - {len(critical_alerts)} issues detected"
        body = f"""
        Critical data quality issues have been detected:
        
        {chr(10).join([f"- {a.get('alert_type')} on {a.get('table_name')}: {a.get('alert_message')}" for a in critical_alerts])}
        
        Please investigate immediately.
        
        DAG Run: {context['dag_run'].run_id}
        Execution Date: {context['execution_date']}
        """
        
        try:
            send_email_smtp(
                to=['data-team@company.com', 'ops-team@company.com'],
                subject=subject,
                html_content=body
            )
        except Exception as e:
            print(f"Failed to send email: {e}")
        
        return len(critical_alerts)
    
    return 0

check_alerts = PythonOperator(
    task_id='check_critical_alerts',
    python_callable=check_critical_alerts,
    dag=dag,
)

# Task 5: Update quality metrics history
update_history = SnowflakeOperator(
    task_id='update_quality_history',
    sql="""
    INSERT INTO data_quality_db.metrics.quality_metrics_history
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
    FROM data_quality_db.intermediate.int_quality_metrics;
    """,
    snowflake_conn_id='snowflake_default',
    dag=dag,
)

# Task 6: Cleanup old alerts (optional)
cleanup_old_alerts = BashOperator(
    task_id='cleanup_old_alerts',
    bash_command=(
        'cd /opt/airflow/dags/../dbt_project && '
        'dbt run-operation cleanup_old_alerts --args \'{"days_to_keep": 30}\''
    ),
    dag=dag,
)

# Define task dependencies
run_dbt_models >> run_dbt_tests >> generate_report >> check_alerts
generate_report >> update_history
check_alerts >> cleanup_old_alerts

# Optional: Add sensor to wait for data pipeline completion
wait_for_data_pipeline = ExternalTaskSensor(
    task_id='wait_for_data_pipeline',
    external_dag_id='data_pipeline',
    external_task_id='load_complete',
    allowed_states=['success'],
    failed_states=['failed', 'skipped'],
    mode='reschedule',
    poke_interval=300,  # Check every 5 minutes
    timeout=3600,  # Timeout after 1 hour
    dag=dag,
)

# Set up sensor as first task if you want to wait for data pipeline
# wait_for_data_pipeline >> run_dbt_models
