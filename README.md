# Data Quality Monitoring System

## Overview

A comprehensive automated data quality monitoring and alerting system built with dbt, Snowflake, Airflow, and Great Expectations. This system provides real-time monitoring of data quality metrics, automated alerting for issues, and executive dashboards for data governance.

## Tech Stack

- **dbt** - Data transformation and testing framework
- **Snowflake** - Data warehouse and query engine
- **Airflow** - Workflow orchestration and scheduling
- **Great Expectations** - Data validation and expectations
- **Python** - Custom scripts and automation

## Features

### Monitoring Capabilities
- **Completeness**: Null value detection and percentage calculation
- **Uniqueness**: Duplicate record identification and quantification
- **Freshness**: Data staleness detection and age tracking
- **Volume**: Row count monitoring and anomaly detection
- **Validity**: Data format and range validation
- **Integrity**: Referential integrity checks

### Alerting System
- **Priority Levels**: CRITICAL, HIGH, MEDIUM, LOW
- **Alert Types**: High null rate, duplicate records, stale data, row count anomalies
- **Status Tracking**: NEW, ACKNOWLEDGED, RESOLVED
- **Automated Notifications**: Email/Slack integration

### Quality Scoring
- **Overall Quality Score** (0-100): Weighted composite score
- **Component Scores**: Completeness (35%), Uniqueness (35%), Freshness (20%), Volume (10%)
- **Quality Tiers**: EXCELLENT, GOOD, FAIR, POOR, CRITICAL

## Project Structure

```
secprojet/
|-- README.md
|-- setup.py
|-- requirements.txt
|-- dbt_project/
|   |-- dbt_project.yml
|   |-- packages.yml
|   |-- profiles.yml
|   |-- models/
|   |   |-- staging/
|   |   |-- intermediate/
|   |   |-- marts/
|   |   |   |-- core/
|   |   |   |-- monitoring/
|   |   |   |-- alerts/
|   |   |   |-- metrics/
|   |   |-- tests/
|   |-- macros/
|   |-- seeds/
|   |-- snapshots/
|   |-- analyses/
|-- airflow/
|   |-- dags/
|   |   |-- data_quality_dag.py
|   |   |-- alerting_dag.py
|   |-- plugins/
|   |-- requirements.txt
|-- great_expectations/
|   |-- great_expectations.yml
|   |-- expectations/
|   |-- checkpoints/
|-- scripts/
|   |-- setup_environment.py
|   |-- run_quality_checks.py
|   |-- alert_notifications.py
|-- docs/
|   |-- implementation_guide.md
|   -- user_guide.md
|-- config/
|   |-- quality_config.yml
|   |-- alert_config.yml
```

## Quick Start

### Prerequisites
- Python 3.8+
- dbt Core
- Snowflake account
- Airflow instance
- Great Expectations

### Installation

1. **Clone the project**
   ```bash
   git clone <repository-url>
   cd secprojet
   ```

2. **Install dependencies**
   ```bash
   pip install -r requirements.txt
   cd dbt_project && dbt deps
   ```

3. **Configure connections**
   - Update `profiles.yml` with Snowflake credentials
   - Configure Airflow connections
   - Set up Great Expectations data context

4. **Run the system**
   ```bash
   # Run dbt models
   dbt run --select +data_quality
   
   # Run tests
   dbt test --select data_quality
   
   # Start Airflow DAGs
   airflow dags trigger data_quality_monitoring
   ```

## Usage

### Monitoring Dashboard
```sql
-- View overall data quality status
SELECT * FROM marts.monitoring.data_quality_dashboard
ORDER BY risk_level, health_score DESC;
```

### Active Alerts
```sql
-- Check for new alerts
SELECT * FROM marts.alerts.data_quality_alerts
WHERE alert_status = 'NEW'
ORDER BY priority_level, alert_timestamp DESC;
```

### Quality Trends
```sql
-- Analyze historical trends
SELECT * FROM marts.metrics.data_quality_trends
WHERE week_start >= DATEADD(week, -4, CURRENT_DATE())
ORDER BY week_start DESC, table_name;
```

## Configuration

### Quality Thresholds
Edit `config/quality_config.yml` to customize:
- Null percentage thresholds
- Duplicate rate limits
- Freshness requirements
- Row count expectations

### Alert Settings
Edit `config/alert_config.yml` to configure:
- Notification channels
- Alert escalation rules
- Quiet hours
- Custom message templates

## Architecture

### Data Flow
1. **Source Data** -> **Staging Models** -> **Quality Checks**
2. **Quality Metrics** -> **Scoring Engine** -> **Alert Generation**
3. **Dashboard Views** -> **Monitoring Interface** -> **Actionable Insights**

### Components
- **Staging Layer**: Raw data validation and cleansing
- **Intermediate Layer**: Quality metric calculations
- **Mart Layer**: Business-ready quality dashboards
- **Alert Layer**: Automated issue detection and notification

## Development

### Adding New Quality Rules
1. Create test in `models/tests/`
2. Add validation logic in `macros/`
3. Update configuration files
4. Add to monitoring dashboard

### Custom Alerts
1. Define alert type in `models/alerts/`
2. Set up notification logic
3. Configure escalation rules
4. Test alert generation

## Deployment

### Production Setup
1. Configure production connections
2. Set up scheduled Airflow DAGs
3. Configure monitoring and logging
4. Set up alert notifications

### Monitoring
- System health checks
- Performance metrics
- Alert delivery tracking
- User activity monitoring

## Support

For issues and questions:
1. Check documentation in `docs/`
2. Review configuration examples
3. Check system logs
4. Contact data engineering team

## License

MIT License - see LICENSE file for details.
