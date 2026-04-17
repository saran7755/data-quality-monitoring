# Data Quality Monitoring System

[![Python Version](https://img.shields.io/badge/python-3.8+-blue.svg)](https://python.org)
[![dbt Version](https://img.shields.io/badge/dbt-1.7+-orange.svg)](https://docs.getdbt.com/)
[![Snowflake](https://img.shields.io/badge/snowflake-29A5E6.svg)](https://snowflake.com/)
[![Airflow](https://img.shields.io/badge/airflow-2.7+-0052CC.svg)](https://airflow.apache.org/)
[![License](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)

A comprehensive automated data quality monitoring and alerting system built with dbt, Snowflake, Airflow, and Great Expectations. This system provides real-time monitoring of data quality metrics, automated alerting for issues, and executive dashboards for data governance.

## Features

- **Real-time Monitoring**: Continuous monitoring of data quality across all tables
- **Automated Alerting**: Priority-based notifications via email and Slack
- **Quality Scoring**: Weighted scoring algorithm for comprehensive quality assessment
- **Executive Dashboards**: Real-time visibility into data health and trends
- **Historical Analysis**: Trend analysis and performance metrics over time
- **Customizable Rules**: Flexible configuration for quality thresholds and alerts

## Architecture

```mermaid
graph TB
    A[Source Data] --> B[Staging Models]
    B --> C[Quality Metrics]
    C --> D[Scoring Engine]
    D --> E[Alert Generation]
    D --> F[Dashboard Views]
    E --> G[Notifications]
    F --> H[Executive Dashboard]
    G --> I[Email/Slack]
    
    J[Airflow DAGs] --> B
    J --> C
    J --> E
    
    K[Great Expectations] --> C
```

## Tech Stack

- **Data Processing**: dbt (SQL models), Snowflake (data warehouse)
- **Orchestration**: Airflow (workflow scheduling), Python (automation)
- **Validation**: Great Expectations (data testing), Custom dbt tests
- **Monitoring**: Real-time dashboards, Alert notification system
- **Infrastructure**: Docker, GitHub Actions

## Quick Start

### Prerequisites

- Python 3.8+
- dbt Core
- Snowflake account
- Airflow instance
- Great Expectations

### Installation

1. **Clone the repository**
   ```bash
   git clone https://github.com/yourusername/data-quality-monitoring.git
   cd data-quality-monitoring
   ```

2. **Install dependencies**
   ```bash
   pip install -r requirements.txt
   cd dbt_project && dbt deps
   ```

3. **Configure environment**
   ```bash
   cp .env.example .env
   # Update .env with your credentials
   ```

4. **Run setup script**
   ```bash
   python scripts/setup_environment.py
   ```

5. **Start the system**
   ```bash
   ./start.sh dbt
   ./start.sh airflow
   ```

## Usage

### Monitoring Dashboard

Access the main dashboard to view:
- Overall system health
- Table-level quality metrics
- Active alerts and issues
- Historical trends

```sql
-- View quality dashboard
SELECT * FROM data_quality_db.marts.core.core_data_quality_dashboard;
```

### Alert Management

Check for new alerts requiring attention:

```sql
-- View active alerts
SELECT * FROM data_quality_db.marts.alerts.data_quality_alerts
WHERE alert_status = 'NEW'
ORDER BY priority_level, alert_timestamp DESC;
```

### Quality Metrics

Analyze detailed quality metrics:

```sql
-- View quality trends
SELECT * FROM data_quality_db.marts.metrics.quality_metrics_history
WHERE week_start >= DATEADD(week, -4, CURRENT_DATE());
```

## Configuration

### Quality Thresholds

Customize quality thresholds in `config/quality_config.yml`:

```yaml
quality_thresholds:
  global:
    null_percentage:
      medium: 5.0
      high: 10.0
      critical: 20.0
    duplicate_percentage:
      medium: 1.0
      high: 5.0
      critical: 10.0
```

### Alert Configuration

Configure notifications in `config/quality_config.yml`:

```yaml
notifications:
  email:
    enabled: true
    recipients:
      critical: ["data-team@company.com"]
  slack:
    enabled: true
    webhook_url: "${SLACK_WEBHOOK_URL}"
```

## Development

### Adding New Quality Rules

1. Create test in `dbt_project/models/tests/`
2. Add validation logic in `dbt_project/macros/`
3. Update configuration files
4. Add to monitoring dashboard

### Running Tests

```bash
# Run dbt tests
cd dbt_project
dbt test --select data_quality

# Run Python tests
pytest tests/
```

### Code Quality

```bash
# Format code
black .

# Lint code
flake8 .

# Type checking
mypy .
```

## Deployment

### Production Setup

1. **Configure production environment**
   ```bash
   cp .env.example .env.prod
   # Update with production credentials
   ```

2. **Deploy to production**
   ```bash
   dbt run --target prod
   airflow dags trigger data_quality_monitoring
   ```

3. **Monitor deployment**
   ```bash
   python scripts/run_quality_checks.py --mode continuous
   ```

### Docker Deployment

```bash
# Build and run with Docker Compose
docker-compose up -d

# Scale services
docker-compose up -d --scale airflow-worker=3
```

## Monitoring

### System Health

Monitor system performance and health:

```bash
# Check system status
python scripts/health_check.py

# View logs
tail -f logs/data_quality.log
```

### Performance Metrics

Key performance indicators:
- Query execution time
- Alert processing time
- System resource usage
- Data quality score trends

## API Reference

### Quality Check API

```python
from scripts.run_quality_checks import QualityCheckRunner

runner = QualityCheckRunner("/path/to/project")
results = runner.run_full_check()
```

### Alert API

```python
alerts = runner.check_alerts()
runner.send_notifications(alerts)
```

## Contributing

We welcome contributions! Please see our [Contributing Guide](CONTRIBUTING.md) for details.

### Development Workflow

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests
5. Submit a pull request

## Documentation

- [Implementation Guide](docs/implementation_guide.md) - Technical setup and deployment
- [User Guide](docs/user_guide.md) - How to use the system
- [API Documentation](docs/api_reference.md) - API reference
- [Troubleshooting](docs/troubleshooting.md) - Common issues and solutions

## Roadmap

- [ ] Real-time anomaly detection with ML
- [ ] Multi-cloud support (AWS, GCP, Azure)
- [ ] Advanced visualization with Grafana
- [ ] Mobile app for alert management
- [ ] Integration with data catalog tools

## Community

- [Discussions](https://github.com/yourusername/data-quality-monitoring/discussions) - Ask questions and share ideas
- [Issues](https://github.com/yourusername/data-quality-monitoring/issues) - Report bugs and request features
- [Wiki](https://github.com/yourusername/data-quality-monitoring/wiki) - Community documentation

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.

## Acknowledgments

- [dbt Labs](https://github.com/dbt-labs) for the amazing dbt framework
- [Great Expectations](https://github.com/great-expectations) for data validation
- [Apache Airflow](https://github.com/apache/airflow) for workflow orchestration
- [Snowflake](https://github.com/snowflakedb) for the powerful data warehouse

## Star History

[![Star History Chart](https://api.star-history.com/svg?repos=yourusername/data-quality-monitoring&type=Date)](https://star-history.com/#yourusername/data-quality-monitoring&Date)

---

**Built with passion for data quality and governance** :heart:
