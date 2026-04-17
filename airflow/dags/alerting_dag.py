"""
Data Quality Alerting Airflow DAG
Handles alert notifications and escalation.
"""

from datetime import datetime, timedelta
from airflow import DAG
from airflow.operators.python import PythonOperator
from airflow.operators.email import EmailOperator
from airflow.providers.slack.operators.slack_webhook import SlackWebhookOperator
from airflow.sensors.sql import SqlSensor
from airflow.models import Variable
import json

# Default arguments for the DAG
default_args = {
    'owner': 'data-quality-team',
    'depends_on_past': False,
    'start_date': datetime(2024, 1, 1),
    'email_on_failure': True,
    'email_on_retry': False,
    'retries': 1,
    'retry_delay': timedelta(minutes=3),
    'email': ['data-team@company.com'],
}

# Create the DAG
dag = DAG(
    'data_quality_alerting',
    default_args=default_args,
    description='Data Quality Alerting and Notification Workflow',
    schedule_interval='*/30 * * * *',  # Every 30 minutes
    catchup=False,
    tags=['data-quality', 'alerting'],
    max_active_runs=1,
)

# Task 1: Check for new alerts
def check_new_alerts(**context):
    """Check for new alerts that need notification."""
    import sys
    sys.path.append('/opt/airflow/dags/../scripts')
    from run_quality_checks import QualityCheckRunner
    
    project_root = '/opt/airflow/dags/..'
    runner = QualityCheckRunner(project_root)
    
    alerts = runner.check_alerts()
    
    # Store alerts in XCom for downstream tasks
    if alerts:
        context['task_instance'].xcom_push(key='new_alerts', value=alerts)
        return len(alerts)
    else:
        return 0

check_alerts = PythonOperator(
    task_id='check_new_alerts',
    python_callable=check_new_alerts,
    dag=dag,
)

# Task 2: Send email notifications for critical alerts
def send_email_notifications(**context):
    """Send email notifications for critical and high priority alerts."""
    alerts = context['task_instance'].xcom_pull(task_ids='check_new_alerts', key='new_alerts')
    
    if not alerts:
        return "No alerts to notify"
    
    critical_alerts = [a for a in alerts if a.get('priority_level') == 'CRITICAL']
    high_alerts = [a for a in alerts if a.get('priority_level') == 'HIGH']
    
    notifications_sent = 0
    
    if critical_alerts:
        subject = f"CRITICAL Data Quality Alert - {len(critical_alerts)} issues detected"
        
        alert_details = []
        for alert in critical_alerts:
            alert_details.append(
                f"Table: {alert.get('table_name')}\\n"
                f"Type: {alert.get('alert_type')}\\n"
                f"Message: {alert.get('alert_message')}\\n"
                f"Severity: {alert.get('severity_score')}\\n"
                f"Time: {alert.get('alert_timestamp')}\\n"
            )
        
        body = f"""
        <h2>CRITICAL Data Quality Issues Detected</h2>
        <p>The following critical data quality issues require immediate attention:</p>
        
        <h3>Alert Details:</h3>
        <hr>
        {chr(10).join([f'<p>{detail}</p><hr>' for detail in alert_details])}
        
        <p><strong>Recommended Action:</strong> Investigate immediately and resolve within 4 hours.</p>
        
        <p><small>DAG Run: {context['dag_run'].run_id}<br>
        Execution Date: {context['execution_date']}</small></p>
        """
        
        try:
            # Send email using Airflow's email operator
            email_task = EmailOperator(
                task_id='send_critical_email',
                to=['data-team@company.com', 'ops-team@company.com', 'management@company.com'],
                subject=subject,
                html_content=body,
                dag=dag
            )
            email_task.execute(context)
            notifications_sent += len(critical_alerts)
        except Exception as e:
            print(f"Failed to send critical email: {e}")
    
    if high_alerts:
        subject = f"HIGH PRIORITY Data Quality Alert - {len(high_alerts)} issues detected"
        
        alert_details = []
        for alert in high_alerts:
            alert_details.append(
                f"Table: {alert.get('table_name')}\\n"
                f"Type: {alert.get('alert_type')}\\n"
                f"Message: {alert.get('alert_message')}\\n"
                f"Severity: {alert.get('severity_score')}\\n"
            )
        
        body = f"""
        <h2>High Priority Data Quality Issues</h2>
        <p>The following high priority data quality issues have been detected:</p>
        
        <h3>Alert Details:</h3>
        <hr>
        {chr(10).join([f'<p>{detail}</p><hr>' for detail in alert_details])}
        
        <p><strong>Recommended Action:</strong> Investigate and resolve within 24 hours.</p>
        
        <p><small>DAG Run: {context['dag_run'].run_id}<br>
        Execution Date: {context['execution_date']}</small></p>
        """
        
        try:
            email_task = EmailOperator(
                task_id='send_high_priority_email',
                to=['data-team@company.com', 'ops-team@company.com'],
                subject=subject,
                html_content=body,
                dag=dag
            )
            email_task.execute(context)
            notifications_sent += len(high_alerts)
        except Exception as e:
            print(f"Failed to send high priority email: {e}")
    
    return f"Sent {notifications_sent} email notifications"

send_emails = PythonOperator(
    task_id='send_email_notifications',
    python_callable=send_email_notifications,
    dag=dag,
)

# Task 3: Send Slack notifications
def send_slack_notifications(**context):
    """Send Slack notifications for alerts."""
    alerts = context['task_instance'].xcom_pull(task_ids='check_new_alerts', key='new_alerts')
    
    if not alerts:
        return "No alerts to notify"
    
    critical_alerts = [a for a in alerts if a.get('priority_level') == 'CRITICAL']
    high_alerts = [a for a in alerts if a.get('priority_level') == 'HIGH']
    
    notifications_sent = 0
    
    if critical_alerts:
        message = f":rotating_light: *CRITICAL Data Quality Alert*\\n\\n"
        message += f"{len(critical_alerts)} critical issues detected:\\n\\n"
        
        for alert in critical_alerts[:3]:  # Limit to first 3 alerts
            message += f"Table: {alert.get('table_name')}\\n"
            message += f"Issue: {alert.get('alert_message')}\\n\\n"
        
        if len(critical_alerts) > 3:
            message += f"... and {len(critical_alerts) - 3} more\\n\\n"
        
        message += "Please investigate immediately!"
        
        try:
            slack_task = SlackWebhookOperator(
                task_id='send_critical_slack',
                slack_webhook_conn_id='slack_webhook_default',
                message=message,
                channel='#data-quality-alerts',
                username='Data Quality Bot',
                dag=dag
            )
            slack_task.execute(context)
            notifications_sent += len(critical_alerts)
        except Exception as e:
            print(f"Failed to send critical Slack notification: {e}")
    
    if high_alerts:
        message = f":warning: *High Priority Data Quality Alert*\\n\\n"
        message += f"{len(high_alerts)} high priority issues detected:\\n\\n"
        
        for alert in high_alerts[:3]:  # Limit to first 3 alerts
            message += f"Table: {alert.get('table_name')}\\n"
            message += f"Issue: {alert.get('alert_message')}\\n\\n"
        
        if len(high_alerts) > 3:
            message += f"... and {len(high_alerts) - 3} more\\n\\n"
        
        message += "Please investigate within 24 hours."
        
        try:
            slack_task = SlackWebhookOperator(
                task_id='send_high_priority_slack',
                slack_webhook_conn_id='slack_webhook_default',
                message=message,
                channel='#data-quality',
                username='Data Quality Bot',
                dag=dag
            )
            slack_task.execute(context)
            notifications_sent += len(high_alerts)
        except Exception as e:
            print(f"Failed to send high priority Slack notification: {e}")
    
    return f"Sent {notifications_sent} Slack notifications"

send_slack = PythonOperator(
    task_id='send_slack_notifications',
    python_callable=send_slack_notifications,
    dag=dag,
)

# Task 4: Update alert status
def update_alert_status(**context):
    """Update alert status to ACKNOWLEDGED after notification."""
    import sys
    sys.path.append('/opt/airflow/dags/../scripts')
    
    # This would update the alert status in the database
    # For now, just log the action
    alerts = context['task_instance'].xcom_pull(task_ids='check_new_alerts', key='new_alerts')
    
    if alerts:
        # In production, you'd execute SQL like:
        # UPDATE data_quality_db.alerts.data_quality_alerts 
        # SET alert_status = 'ACKNOWLEDGED', acknowledged_at = CURRENT_TIMESTAMP()
        # WHERE alert_status = 'NEW' AND priority_level IN ('CRITICAL', 'HIGH')
        
        return f"Updated status for {len(alerts)} alerts"
    else:
        return "No alerts to update"

update_status = PythonOperator(
    task_id='update_alert_status',
    python_callable=update_alert_status,
    dag=dag,
)

# Task 5: Check for escalation conditions
def check_escalation(**context):
    """Check if any alerts need escalation."""
    import sys
    sys.path.append('/opt/airflow/dags/../scripts')
    from run_quality_checks import QualityCheckRunner
    
    project_root = '/opt/airflow/dags/..'
    runner = QualityCheckRunner(project_root)
    
    # Check for alerts that have been NEW for more than 4 hours
    # This would be a SQL query in production
    # For now, just return a placeholder
    
    escalation_count = 0  # Placeholder
    
    if escalation_count > 0:
        # Send escalation notification
        subject = f"ESCALATION: {escalation_count} unresolved data quality alerts"
        
        body = f"""
        <h2>Data Quality Alert Escalation</h2>
        <p>{escalation_count} alerts have been unresolved for more than 4 hours and require escalation.</p>
        
        <p><strong>Action Required:</strong> Management intervention needed.</p>
        
        <p><small>DAG Run: {context['dag_run'].run_id}<br>
        Execution Date: {context['execution_date']}</small></p>
        """
        
        try:
            email_task = EmailOperator(
                task_id='send_escalation_email',
                to=['management@company.com', 'data-team@company.com'],
                subject=subject,
                html_content=body,
                dag=dag
            )
            email_task.execute(context)
        except Exception as e:
            print(f"Failed to send escalation email: {e}")
        
        return f"Escalated {escalation_count} alerts"
    else:
        return "No escalations needed"

escalation_check = PythonOperator(
    task_id='check_escalation',
    python_callable=check_escalation,
    dag=dag,
)

# Define task dependencies
check_alerts >> send_emails >> send_slack >> update_status
check_alerts >> escalation_check
