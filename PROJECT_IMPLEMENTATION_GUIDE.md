# Data Quality Monitoring System - Implementation Guide

## Table of Contents
1. [System Overview](#system-overview)
2. [Architecture](#architecture)
3. [How It Works](#how-it-works)
4. [Prerequisites](#prerequisites)
5. [Step-by-Step Implementation](#step-by-step-implementation)
6. [Running the Project](#running-the-project)
7. [Testing and Validation](#testing-and-validation)
8. [Troubleshooting](#troubleshooting)
9. [Customization](#customization)

## System Overview

The Data Quality Monitoring System is a comprehensive solution that automatically monitors data quality across your data warehouse, generates alerts for issues, and provides dashboards for visibility into data health.

### Key Components
- **Data Collection**: Gathers statistics from source tables
- **Quality Scoring**: Calculates quality metrics using weighted algorithms
- **Alert Generation**: Creates priority-based notifications
- **Dashboard Views**: Provides real-time monitoring and historical analysis
- **Automation**: Orchestrates the entire process with Airflow

## Architecture

```
Source Data (Snowflake)
    |
    v
Staging Layer (dbt models)
    - stg_data_quality_config
    - stg_source_data_stats
    |
    v
Intermediate Layer (dbt models)
    - int_quality_metrics
    |
    v
Mart Layer (dbt models)
    - core_data_quality_dashboard
    - data_quality_alerts
    - quality_metrics_history
    - data_quality_summary
    |
    v
Airflow Orchestration
    - data_quality_dag.py
    - alerting_dag.py
    |
    v
Notifications
    - Email alerts
    - Slack notifications
```

## How It Works

### 1. Data Collection Process
```
1. Staging models collect raw statistics from source tables:
   - Row counts
   - Null value percentages
   - Duplicate record counts
   - Data freshness (last update timestamps)

2. Configuration parameters define quality thresholds:
   - Maximum acceptable null percentages
   - Duplicate rate limits
   - Freshness requirements
   - Expected row count ranges
```

### 2. Quality Scoring Algorithm
```
The system calculates a weighted quality score:

Completeness Score (35% weight):
- Measures null value presence in critical columns
- Penalty based on null percentage
- Score = 100 - (null_percentage * 2)

Uniqueness Score (35% weight):
- Checks for duplicate primary keys
- Penalty based on duplicate percentage
- Score = 100 - (duplicate_percentage * 5)

Freshness Score (20% weight):
- Data staleness and recency
- Score based on days since latest data:
  * <= 1 day: 100 points
  * <= 3 days: 80 points
  * <= 7 days: 60 points
  * <= 14 days: 40 points
  * > 14 days: 20 points

Volume Score (10% weight):
- Row count expectations
- Score based on actual vs expected rows:
  * >= expected: 100 points
  * >= 80% of expected: 80 points
  * >= 60% of expected: 60 points
  * >= 40% of expected: 40 points
  * < 40% of expected: 20 points

Overall Score = (Completeness * 0.35) + (Uniqueness * 0.35) + (Freshness * 0.20) + (Volume * 0.10)
```

### 3. Alert Generation
```
The system generates alerts based on threshold violations:

Alert Types:
- HIGH_NULL_RATE: Null percentage exceeds thresholds
- DUPLICATE_RECORDS: Duplicate rate exceeds limits
- STALE_DATA: Data is older than freshness threshold
- LOW_VOLUME: Row count below expected minimum
- POOR_QUALITY_SCORE: Overall score below acceptable level

Priority Levels:
- CRITICAL: Immediate attention required (escalation in 4 hours)
- HIGH: Urgent attention needed (escalation in 24 hours)
- MEDIUM: Attention recommended (escalation in 72 hours)
- LOW: Monitor for trends (escalation in 1 week)
```

### 4. Dashboard and Monitoring
```
Executive Dashboard provides:
- Overall system health status
- Table-level quality scores
- Risk level indicators
- Active alerts summary
- Historical trend analysis

Key Metrics:
- Total tables monitored
- Average quality score
- Critical alerts count
- Data freshness days
- Issue frequency percentage
```

## Prerequisites

### Required Software
```bash
# Python 3.8+
python --version

# dbt Core
pip install dbt-core

# Snowflake connector
pip install snowflake-connector-python

# Airflow (optional for orchestration)
pip install apache-airflow

# Great Expectations (optional for advanced validation)
pip install great-expectations
```

### Cloud Services
```bash
# Snowflake Account
- Account URL
- Username/Password or Key Pair authentication
- Appropriate roles and permissions
- Warehouse for processing

# Optional: Notification Services
- Email SMTP server
- Slack webhook URL
```

### Environment Setup
```bash
# Create project directory
mkdir data-quality-monitoring
cd data-quality-monitoring

# Create virtual environment
python -m venv venv
source venv/bin/activate  # On Windows: venv\Scripts\activate
```

## Step-by-Step Implementation

### Step 1: Project Structure Setup
```bash
# Create directory structure
mkdir -p dbt_project/{models/{staging,intermediate,marts/{core,alerts,metrics,monitoring}},macros,seeds,tests}
mkdir -p airflow/dags
mkdir -p scripts
mkdir -p docs
mkdir -p config
```

### Step 2: dbt Project Configuration
```yaml
# dbt_project/dbt_project.yml
name: 'data_quality_monitoring'
version: '1.0.0'
config-version: 2

profile: 'data_quality_monitoring'

model-paths: ["models"]
analysis-paths: ["analyses"]
test-paths: ["tests"]
seed-paths: ["seeds"]
macro-paths: ["macros"]
snapshot-paths: ["snapshots"]
target-path: "target"

models:
  data_quality_monitoring:
    staging:
      +materialized: table
    intermediate:
      +materialized: table
    marts:
      +materialized: table
```

### Step 3: Snowflake Connection Setup
```yaml
# dbt_project/profiles.yml
data_quality_monitoring:
  target: dev
  outputs:
    dev:
      type: snowflake
      account: your_account.snowflakecomputing.com
      user: your_user
      password: your_password
      role: your_role
      database: your_database
      warehouse: your_warehouse
      schema: your_schema
      threads: 4
```

### Step 4: Source Data Configuration
```yaml
# dbt_project/models/sources.yml
version: 2

sources:
  - name: raw_data
    database: your_source_database
    schema: raw
    tables:
      - name: customers
        description: "Customer data source"
      - name: products
        description: "Product data source"
      - name: orders
        description: "Order data source"
      - name: order_items
        description: "Order line items"
```

### Step 5: Create Staging Models

#### Quality Configuration Model
```sql
-- dbt_project/models/staging/stg_data_quality_config.sql
WITH quality_config AS (
    SELECT 
        'RAW.CUSTOMERS' as table_name,
        1000 as expected_min_rows,
        1000000 as expected_max_rows,
        5.0 as max_null_percentage,
        1.0 as max_duplicate_percentage,
        7 as max_freshness_days,
        'customer_id' as primary_key
    UNION ALL
    SELECT 
        'RAW.PRODUCTS' as table_name,
        10 as expected_min_rows,
        10000 as expected_max_rows,
        5.0 as max_null_percentage,
        1.0 as max_duplicate_percentage,
        30 as max_freshness_days,
        'product_id' as primary_key
    -- Add more tables as needed
)

SELECT 
    table_name,
    expected_min_rows,
    expected_max_rows,
    max_null_percentage,
    max_duplicate_percentage,
    max_freshness_days,
    primary_key,
    CURRENT_TIMESTAMP() as config_updated_at
FROM quality_config
```

#### Source Data Statistics Model
```sql
-- dbt_project/models/staging/stg_source_data_stats.sql
WITH source_table_stats AS (
    -- Customer table statistics
    SELECT 
        'RAW.CUSTOMERS' as table_name,
        'customer_id' as primary_key,
        COUNT(*) as total_rows,
        COUNT(CASE WHEN customer_id IS NULL THEN 1 END) as null_primary_key,
        COUNT(CASE WHEN email IS NULL THEN 1 END) as null_email,
        COUNT(DISTINCT customer_id) as unique_primary_key,
        MAX(created_at) as latest_timestamp,
        CURRENT_TIMESTAMP() as checked_at
    FROM {{ source('raw_data', 'customers') }}
    
    UNION ALL
    
    -- Product table statistics
    SELECT 
        'RAW.PRODUCTS' as table_name,
        'product_id' as primary_key,
        COUNT(*) as total_rows,
        COUNT(CASE WHEN product_id IS NULL THEN 1 END) as null_primary_key,
        COUNT(CASE WHEN product_name IS NULL THEN 1 END) as null_product_name,
        COUNT(DISTINCT product_id) as unique_primary_key,
        MAX(created_at) as latest_timestamp,
        CURRENT_TIMESTAMP() as checked_at
    FROM {{ source('raw_data', 'products') }}
    
    -- Add more tables as needed
)

SELECT 
    table_name,
    primary_key,
    total_rows,
    null_primary_key,
    unique_primary_key,
    latest_timestamp,
    checked_at,
    -- Calculate percentages
    ROUND(null_primary_key * 100.0 / total_rows, 2) as null_primary_key_pct,
    ROUND((total_rows - unique_primary_key) * 100.0 / total_rows, 2) as duplicate_primary_key_pct,
    DATEDIFF(day, latest_timestamp, checked_at) as days_since_latest
FROM source_table_stats
```

### Step 6: Create Intermediate Quality Metrics Model
```sql
-- dbt_project/models/intermediate/int_quality_metrics.sql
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
        ss.null_primary_key_pct,
        ss.duplicate_primary_key_pct,
        ss.days_since_latest,
        qc.expected_min_rows,
        qc.expected_max_rows,
        qc.max_null_percentage,
        qc.max_duplicate_percentage,
        qc.max_freshness_days,
        -- Calculate component scores
        CASE 
            WHEN ss.null_primary_key_pct > qc.max_null_percentage THEN 0
            ELSE 100 - (ss.null_primary_key_pct * 2)
        END as completeness_score,
        CASE 
            WHEN ss.duplicate_primary_key_pct > qc.max_duplicate_percentage THEN 0
            ELSE 100 - (ss.duplicate_primary_key_pct * 5)
        END as uniqueness_score,
        CASE 
            WHEN ss.days_since_latest > qc.max_freshness_days THEN 0
            WHEN ss.days_since_latest <= 1 THEN 100
            WHEN ss.days_since_latest <= 3 THEN 80
            WHEN ss.days_since_latest <= 7 THEN 60
            WHEN ss.days_since_latest <= 14 THEN 40
            ELSE 20
        END as freshness_score,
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
)

SELECT 
    table_name,
    total_rows,
    null_primary_key_pct,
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
    END as quality_tier,
    -- Issue flags
    CASE WHEN null_primary_key_pct > 10 THEN 1 ELSE 0 END as high_null_issue,
    CASE WHEN duplicate_primary_key_pct > 5 THEN 1 ELSE 0 END as duplicate_issue,
    CASE WHEN days_since_latest > 7 THEN 1 ELSE 0 END as stale_data_issue,
    CASE WHEN total_rows < expected_min_rows THEN 1 ELSE 0 END as low_volume_issue,
    CURRENT_TIMESTAMP() as calculated_at
FROM quality_scores
```

### Step 7: Create Dashboard Models
```sql
-- dbt_project/models/marts/core/core_data_quality_dashboard.sql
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
        COUNT(CASE WHEN priority_level = 'LOW' THEN 1 END) as low_alerts
    FROM {{ ref('data_quality_alerts') }}
    WHERE alert_status = 'NEW'
    GROUP BY table_name
)

SELECT 
    qm.table_name,
    qm.total_rows as current_row_count,
    qm.overall_score,
    qm.quality_tier,
    qm.completeness_score,
    qm.uniqueness_score,
    qm.freshness_score,
    qm.volume_score,
    -- Health indicators
    CASE 
        WHEN COALESCE(as_.critical_alerts, 0) > 0 THEN 'CRITICAL'
        WHEN COALESCE(as_.high_alerts, 0) > 0 THEN 'HIGH'
        WHEN qm.stale_data_issue = 1 THEN 'HIGH'
        WHEN qm.quality_tier IN ('POOR', 'CRITICAL') THEN 'HIGH'
        ELSE 'LOW'
    END as risk_level,
    -- Alert summary
    COALESCE(as_.total_alerts, 0) as total_alerts,
    COALESCE(as_.critical_alerts, 0) as critical_alerts,
    COALESCE(as_.high_alerts, 0) as high_alerts,
    -- Data issues
    qm.null_primary_key_pct,
    qm.duplicate_primary_key_pct,
    qm.days_since_latest,
    qm.high_null_issue,
    qm.duplicate_issue,
    qm.stale_data_issue,
    qm.low_volume_issue,
    CURRENT_TIMESTAMP() as dashboard_refresh_time
FROM quality_metrics qm
LEFT JOIN alert_summary as_ ON qm.table_name = as_.table_name
ORDER BY qm.overall_score DESC
```

### Step 8: Create Alert Generation Model
```sql
-- dbt_project/models/marts/alerts/data_quality_alerts.sql
WITH quality_metrics AS (
    SELECT * FROM {{ ref('int_quality_metrics') }}
),

null_rate_alerts AS (
    SELECT 
        'HIGH_NULL_RATE' as alert_type,
        qm.table_name,
        'primary_key' as column_name,
        qm.null_primary_key_pct as severity_score,
        CONCAT('High null rate (', qm.null_primary_key_pct, '%) in primary key of ', qm.table_name) as alert_message,
        CASE 
            WHEN qm.null_primary_key_pct > 20 THEN 'CRITICAL'
            WHEN qm.null_primary_key_pct > 10 THEN 'HIGH'
            WHEN qm.null_primary_key_pct > 5 THEN 'MEDIUM'
            ELSE 'LOW'
        END as priority_level,
        CURRENT_TIMESTAMP() as alert_timestamp,
        'NEW' as alert_status,
        'Investigate data source and ETL process' as recommended_action
    FROM quality_metrics qm
    WHERE qm.null_primary_key_pct > 5
),

duplicate_alerts AS (
    SELECT 
        'DUPLICATE_RECORDS' as alert_type,
        qm.table_name,
        'primary_key' as column_name,
        qm.duplicate_primary_key_pct as severity_score,
        CONCAT('High duplicate rate (', qm.duplicate_primary_key_pct, '%) in primary key of ', qm.table_name) as alert_message,
        CASE 
            WHEN qm.duplicate_primary_key_pct > 10 THEN 'CRITICAL'
            WHEN qm.duplicate_primary_key_pct > 5 THEN 'HIGH'
            WHEN qm.duplicate_primary_key_pct > 1 THEN 'MEDIUM'
            ELSE 'LOW'
        END as priority_level,
        CURRENT_TIMESTAMP() as alert_timestamp,
        'NEW' as alert_status,
        'Review data deduplication logic' as recommended_action
    FROM quality_metrics qm
    WHERE qm.duplicate_primary_key_pct > 1
),

freshness_alerts AS (
    SELECT 
        'STALE_DATA' as alert_type,
        qm.table_name,
        'timestamp_column' as column_name,
        qm.days_since_latest as severity_score,
        CONCAT('Data is stale (', qm.days_since_latest, ' days old) in ', qm.table_name) as alert_message,
        CASE 
            WHEN qm.days_since_latest > 14 THEN 'CRITICAL'
            WHEN qm.days_since_latest > 7 THEN 'HIGH'
            WHEN qm.days_since_latest > 3 THEN 'MEDIUM'
            ELSE 'LOW'
        END as priority_level,
        CURRENT_TIMESTAMP() as alert_timestamp,
        'NEW' as alert_status,
        'Check data pipeline and source system' as recommended_action
    FROM quality_metrics qm
    WHERE qm.days_since_latest > 3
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
    -- Generate unique alert ID
    CONCAT(
        alert_type, '_',
        REPLACE(table_name, '.', '_'), '_',
        TO_VARCHAR(alert_timestamp, 'YYYYMMDDHH24MISS')
    ) as alert_id
FROM (
    SELECT * FROM null_rate_alerts
    UNION ALL
    SELECT * FROM duplicate_alerts
    UNION ALL
    SELECT * FROM freshness_alerts
)
ORDER BY 
    CASE priority_level 
        WHEN 'CRITICAL' THEN 1
        WHEN 'HIGH' THEN 2
        WHEN 'MEDIUM' THEN 3
        WHEN 'LOW' THEN 4
    END,
    alert_timestamp DESC
```

## Running the Project

### Method 1: Using Setup Script
```bash
# Navigate to project directory
cd d:\secprojet

# Run the setup script
python scripts/setup_environment.py

# This will:
# - Install dependencies
# - Set up dbt project
# - Configure environment
# - Run initial models
```

### Method 2: Manual Setup
```bash
# 1. Install dependencies
pip install -r requirements.txt

# 2. Set up dbt
cd dbt_project
dbt deps

# 3. Test connection
dbt debug

# 4. Run seeds (configuration data)
dbt seed

# 5. Run models
dbt run --select +data_quality

# 6. Run tests
dbt test --select data_quality

# 7. Generate documentation
dbt docs generate
dbt docs serve
```

### Method 3: Using Quality Check Runner
```bash
# Navigate to project directory
cd d:\secprojet

# Run single quality check
python scripts/run_quality_checks.py --mode single

# Run continuous monitoring
python scripts/run_quality_checks.py --mode continuous --interval 30

# Check specific target
python scripts/run_quality_checks.py --target prod
```

### Method 4: Using Airflow (Advanced)
```bash
# 1. Install Airflow
pip install apache-airflow apache-airflow-providers-snowflake

# 2. Set up Airflow home
export AIRFLOW_HOME=/path/to/airflow
airflow db init

# 3. Copy DAGs
cp airflow/dags/*.py $AIRFLOW_HOME/dags/

# 4. Start Airflow
airflow webserver -p 8080 &
airflow scheduler &

# 5. Trigger DAGs
airflow dags trigger data_quality_monitoring
airflow dags trigger data_quality_alerting
```

## Testing and Validation

### 1. Unit Tests
```bash
# Run Python tests
pytest tests/ -v

# Run with coverage
pytest --cov=scripts --cov-report=html
```

### 2. dbt Tests
```bash
# Run all dbt tests
cd dbt_project
dbt test

# Run specific tests
dbt test --select data_quality

# Run tests with specific tag
dbt test --select tag:data-quality
```

### 3. Manual Validation
```sql
-- Check dashboard results
SELECT * FROM data_quality_db.marts.core.core_data_quality_dashboard;

-- Check for alerts
SELECT * FROM data_quality_db.marts.alerts.data_quality_alerts
WHERE alert_status = 'NEW';

-- Verify quality metrics
SELECT * FROM data_quality_db.intermediate.int_quality_metrics;
```

### 4. Performance Testing
```bash
# Monitor query performance
dbt run --select +data_quality --profile test

# Check execution times
dbt run-operation show_query_times
```

## Troubleshooting

### Common Issues

#### 1. Connection Errors
```bash
# Check dbt profile
dbt debug

# Verify Snowflake credentials
# Check network connectivity
# Validate warehouse permissions
```

#### 2. Model Failures
```bash
# Check dbt logs
cat target/logs/run.dbt.log

# Run specific model
dbt run --select stg_source_data_stats

# Check SQL syntax
dbt compile --select stg_source_data_stats
```

#### 3. Performance Issues
```bash
# Use appropriate warehouse size
# Optimize queries with clustering keys
# Implement incremental processing
# Monitor resource usage
```

#### 4. Alert Not Working
```bash
# Check notification configuration
# Verify SMTP/Slack settings
# Test alert generation logic
# Check alert status updates
```

### Debugging Steps
```bash
# 1. Enable debug mode
export DBT_DEBUG=1

# 2. Run with verbose output
dbt run --select +data_quality --debug

# 3. Check specific errors
dbt run-operation show_error_details

# 4. Validate data sources
dbt run-operation validate_sources
```

## Customization

### 1. Add New Tables
```sql
-- Update stg_data_quality_config.sql
SELECT 
    'RAW.NEW_TABLE' as table_name,
    100 as expected_min_rows,
    10000 as expected_max_rows,
    5.0 as max_null_percentage,
    1.0 as max_duplicate_percentage,
    7 as max_freshness_days,
    'id' as primary_key
UNION ALL
-- Add to existing config
```

### 2. Custom Quality Rules
```sql
-- Add custom validation in stg_source_data_stats.sql
COUNT(CASE WHEN custom_column IS NULL THEN 1 END) as null_custom_column,
-- Add custom business logic
```

### 3. Modify Scoring Weights
```sql
-- Update int_quality_metrics.sql
-- Adjust weights in the overall_score calculation
(completeness_score * 0.40 + uniqueness_score * 0.30 + freshness_score * 0.20 + volume_score * 0.10)
```

### 4. Custom Alert Types
```sql
-- Add new alert type in data_quality_alerts.sql
business_rule_alerts AS (
    SELECT 
        'BUSINESS_RULE_VIOLATION' as alert_type,
        qm.table_name,
        'business_rule' as column_name,
        qm.custom_metric as severity_score,
        CONCAT('Business rule violation in ', qm.table_name) as alert_message,
        'HIGH' as priority_level,
        CURRENT_TIMESTAMP() as alert_timestamp,
        'NEW' as alert_status,
        'Review business rules and data validation' as recommended_action
    FROM quality_metrics qm
    WHERE qm.custom_metric > threshold
)
```

### 5. Environment-Specific Configuration
```yaml
# profiles.yml - add production target
prod:
  type: snowflake
  account: prod_account.snowflakecomputing.com
  user: prod_user
  password: prod_password
  role: prod_role
  database: prod_database
  warehouse: prod_warehouse
  schema: prod_schema
  threads: 8
```

This comprehensive guide provides everything you need to understand, implement, and run the Data Quality Monitoring System. The system is designed to be modular and customizable, allowing you to adapt it to your specific data quality requirements.
