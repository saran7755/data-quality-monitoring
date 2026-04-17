#!/usr/bin/env python3
"""
Data Quality Monitoring System - Environment Setup Script
Sets up the complete environment for the data quality monitoring system.
"""

import os
import sys
import subprocess
import yaml
import logging
from pathlib import Path
from typing import Dict, List, Optional

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)


class EnvironmentSetup:
    """Handles environment setup for the Data Quality Monitoring System."""
    
    def __init__(self, project_root: str):
        self.project_root = Path(project_root)
        self.dbt_project_path = self.project_root / "dbt_project"
        self.airflow_path = self.project_root / "airflow"
        self.gx_path = self.project_root / "great_expectations"
        
    def check_prerequisites(self) -> bool:
        """Check if all prerequisites are met."""
        logger.info("Checking prerequisites...")
        
        # Check Python version
        python_version = sys.version_info
        if python_version < (3, 8):
            logger.error(f"Python 3.8+ required, found {python_version.major}.{python_version.minor}")
            return False
        
        # Check required commands
        required_commands = ["pip", "git", "dbt"]
        for cmd in required_commands:
            try:
                subprocess.run([cmd, "--version"], capture_output=True, check=True)
                logger.info(f"Found {cmd}")
            except (subprocess.CalledProcessError, FileNotFoundError):
                logger.error(f"Required command not found: {cmd}")
                return False
        
        logger.info("All prerequisites met")
        return True
    
    def install_python_dependencies(self) -> bool:
        """Install Python dependencies."""
        logger.info("Installing Python dependencies...")
        
        requirements_file = self.project_root / "requirements.txt"
        if not requirements_file.exists():
            logger.error(f"Requirements file not found: {requirements_file}")
            return False
        
        try:
            subprocess.run([
                sys.executable, "-m", "pip", "install", "-r", str(requirements_file)
            ], check=True)
            logger.info("Python dependencies installed successfully")
            return True
        except subprocess.CalledProcessError as e:
            logger.error(f"Failed to install dependencies: {e}")
            return False
    
    def setup_dbt_project(self) -> bool:
        """Set up dbt project."""
        logger.info("Setting up dbt project...")
        
        if not self.dbt_project_path.exists():
            logger.error(f"dbt project directory not found: {self.dbt_project_path}")
            return False
        
        try:
            # Change to dbt project directory
            os.chdir(self.dbt_project_path)
            
            # Install dbt packages
            logger.info("Installing dbt packages...")
            subprocess.run(["dbt", "deps"], check=True)
            
            # Test dbt connection
            logger.info("Testing dbt connection...")
            result = subprocess.run(["dbt", "debug"], capture_output=True, text=True)
            if result.returncode != 0:
                logger.warning(f"dbt debug failed: {result.stderr}")
                logger.info("Please check your profiles.yml configuration")
            
            logger.info("dbt project setup completed")
            return True
            
        except subprocess.CalledProcessError as e:
            logger.error(f"dbt setup failed: {e}")
            return False
    
    def setup_great_expectations(self) -> bool:
        """Set up Great Expectations."""
        logger.info("Setting up Great Expectations...")
        
        if not self.gx_path.exists():
            logger.error(f"Great Expectations directory not found: {self.gx_path}")
            return False
        
        try:
            # Change to Great Expectations directory
            os.chdir(self.gx_path)
            
            # Initialize Great Expectations if not already done
            if not (self.gx_path / "great_expectations.yml").exists():
                logger.info("Initializing Great Expectations...")
                subprocess.run(["gx", "init"], check=True)
            
            logger.info("Great Expectations setup completed")
            return True
            
        except subprocess.CalledProcessError as e:
            logger.error(f"Great Expectations setup failed: {e}")
            return False
    
    def create_environment_file(self) -> bool:
        """Create .env file from template."""
        logger.info("Creating environment file...")
        
        env_template = """# Snowflake Configuration
SNOWFLAKE_ACCOUNT=your_account.snowflakecomputing.com
SNOWFLAKE_USER=your_user
SNOWFLAKE_PASSWORD=your_password
SNOWFLAKE_ROLE=DATA_QUALITY_ROLE
SNOWFLAKE_DATABASE=DATA_QUALITY_DB
SNOWFLAKE_WAREHOUSE=DATA_QUALITY_WH

# Alert Configuration
ALERT_EMAIL_SMTP_HOST=smtp.company.com
ALERT_EMAIL_PORT=587
ALERT_EMAIL_USER=alerts@company.com
ALERT_EMAIL_PASSWORD=your_email_password
SLACK_WEBHOOK_URL=https://hooks.slack.com/services/your/webhook/url

# Great Expectations
GX_DATA_CONTEXT_DIR={}/great_expectations

# Airflow
AIRFLOW_HOME={}/airflow
AIRFLOW__CORE__EXECUTOR=LocalExecutor
AIRFLOW__CORE__SQL_ALCHEMY_CONN=sqlite:///airflow/airflow.db
AIRFLOW__CORE__FERNET_KEY=your_fernet_key_here
AIRFLOW__CORE__DAGS_FOLDER={}/airflow/dags
AIRFLOW__CORE__PLUGINS_FOLDER={}/airflow/plugins
""".format(
            self.project_root,
            self.project_root,
            self.project_root,
            self.project_root
        )
        
        env_file = self.project_root / ".env"
        try:
            with open(env_file, 'w') as f:
                f.write(env_template)
            logger.info(f"Environment file created: {env_file}")
            logger.info("Please update the .env file with your actual configuration values")
            return True
        except IOError as e:
            logger.error(f"Failed to create environment file: {e}")
            return False
    
    def setup_airflow(self) -> bool:
        """Set up Airflow."""
        logger.info("Setting up Airflow...")
        
        if not self.airflow_path.exists():
            logger.error(f"Airflow directory not found: {self.airflow_path}")
            return False
        
        try:
            # Create Airflow directories
            (self.airflow_path / "logs").mkdir(exist_ok=True)
            (self.airflow_path / "plugins").mkdir(exist_ok=True)
            
            logger.info("Airflow setup completed")
            return True
            
        except Exception as e:
            logger.error(f"Airflow setup failed: {e}")
            return False
    
    def run_initial_dbt_models(self) -> bool:
        """Run initial dbt models to populate the database."""
        logger.info("Running initial dbt models...")
        
        try:
            os.chdir(self.dbt_project_path)
            
            # Run seeds first
            logger.info("Running seeds...")
            subprocess.run(["dbt", "seed"], check=True)
            
            # Run models
            logger.info("Running models...")
            subprocess.run(["dbt", "run", "--select", "+data_quality"], check=True)
            
            # Run tests
            logger.info("Running tests...")
            subprocess.run(["dbt", "test", "--select", "data_quality"], check=True)
            
            logger.info("Initial dbt models completed successfully")
            return True
            
        except subprocess.CalledProcessError as e:
            logger.error(f"Failed to run dbt models: {e}")
            return False
    
    def create_startup_script(self) -> bool:
        """Create startup script for the system."""
        logger.info("Creating startup script...")
        
        startup_script = """#!/bin/bash
# Data Quality Monitoring System Startup Script

set -e

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$PROJECT_ROOT"

echo "Starting Data Quality Monitoring System..."

# Load environment variables
if [ -f .env ]; then
    export $(cat .env | grep -v '^#' | xargs)
fi

# Start Airflow (if configured)
if [ "$1" = "airflow" ]; then
    echo "Starting Airflow..."
    cd airflow
    airflow db init
    airflow users create \
        --username admin \
        --firstname Admin \
        --lastname User \
        --role Admin \
        --email admin@example.com
    airflow webserver -p 8080 &
    airflow scheduler &
    echo "Airflow started on http://localhost:8080"
fi

# Run dbt models
if [ "$1" = "dbt" ] || [ -z "$1" ]; then
    echo "Running dbt models..."
    cd dbt_project
    dbt run --select +data_quality
    echo "dbt models completed"
fi

# Generate documentation
if [ "$1" = "docs" ] || [ -z "$1" ]; then
    echo "Generating documentation..."
    cd dbt_project
    dbt docs generate
    echo "Documentation available at: dbt docs serve"
fi

echo "Data Quality Monitoring System startup completed"
"""
        
        startup_file = self.project_root / "start.sh"
        try:
            with open(startup_file, 'w') as f:
                f.write(startup_script)
            
            # Make script executable
            os.chmod(startup_file, 0o755)
            logger.info(f"Startup script created: {startup_file}")
            return True
        except IOError as e:
            logger.error(f"Failed to create startup script: {e}")
            return False
    
    def run_setup(self) -> bool:
        """Run the complete setup process."""
        logger.info("Starting Data Quality Monitoring System setup...")
        
        steps = [
            ("Checking prerequisites", self.check_prerequisites),
            ("Installing Python dependencies", self.install_python_dependencies),
            ("Creating environment file", self.create_environment_file),
            ("Setting up dbt project", self.setup_dbt_project),
            ("Setting up Great Expectations", self.setup_great_expectations),
            ("Setting up Airflow", self.setup_airflow),
            ("Running initial dbt models", self.run_initial_dbt_models),
            ("Creating startup script", self.create_startup_script),
        ]
        
        for step_name, step_func in steps:
            logger.info(f"Step: {step_name}")
            if not step_func():
                logger.error(f"Setup failed at step: {step_name}")
                return False
            logger.info(f"Completed: {step_name}")
        
        logger.info("Data Quality Monitoring System setup completed successfully!")
        logger.info("Next steps:")
        logger.info("1. Update the .env file with your configuration")
        logger.info("2. Test the system with: ./start.sh dbt")
        logger.info("3. Start Airflow with: ./start.sh airflow")
        logger.info("4. Access the dashboard and configure alerts")
        
        return True


def main():
    """Main entry point."""
    if len(sys.argv) > 1:
        project_root = sys.argv[1]
    else:
        project_root = os.getcwd()
    
    setup = EnvironmentSetup(project_root)
    success = setup.run_setup()
    
    sys.exit(0 if success else 1)


if __name__ == "__main__":
    main()
