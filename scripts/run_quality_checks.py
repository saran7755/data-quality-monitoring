#!/usr/bin/env python3
"""
Data Quality Monitoring System - Quality Check Runner
Runs data quality checks and generates reports.
"""

import os
import sys
import subprocess
import json
import logging
from datetime import datetime, timedelta
from pathlib import Path
from typing import Dict, List, Optional, Any

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)


class QualityCheckRunner:
    """Runs data quality checks and manages results."""
    
    def __init__(self, project_root: str):
        self.project_root = Path(project_root)
        self.dbt_project_path = self.project_root / "dbt_project"
        self.results_dir = self.project_root / "results"
        self.results_dir.mkdir(exist_ok=True)
        
    def run_dbt_models(self, target: str = "dev") -> bool:
        """Run dbt models for data quality monitoring."""
        logger.info(f"Running dbt models for target: {target}")
        
        try:
            os.chdir(self.dbt_project_path)
            
            # Run specific data quality models
            cmd = ["dbt", "run", "--select", "+data_quality", "--target", target]
            logger.info(f"Executing: {' '.join(cmd)}")
            
            result = subprocess.run(cmd, capture_output=True, text=True, check=True)
            logger.info("dbt models completed successfully")
            logger.info(f"Output: {result.stdout}")
            
            return True
            
        except subprocess.CalledProcessError as e:
            logger.error(f"dbt run failed: {e}")
            logger.error(f"Error output: {e.stderr}")
            return False
    
    def run_dbt_tests(self, target: str = "dev") -> bool:
        """Run dbt tests for data quality validation."""
        logger.info(f"Running dbt tests for target: {target}")
        
        try:
            os.chdir(self.dbt_project_path)
            
            # Run data quality tests
            cmd = ["dbt", "test", "--select", "data_quality", "--target", target]
            logger.info(f"Executing: {' '.join(cmd)}")
            
            result = subprocess.run(cmd, capture_output=True, text=True, check=True)
            logger.info("dbt tests completed successfully")
            logger.info(f"Output: {result.stdout}")
            
            return True
            
        except subprocess.CalledProcessError as e:
            logger.error(f"dbt test failed: {e}")
            logger.error(f"Error output: {e.stderr}")
            return False
    
    def get_quality_results(self) -> Dict[str, Any]:
        """Get latest quality check results from the database."""
        logger.info("Retrieving quality check results...")
        
        try:
            os.chdir(self.dbt_project_path)
            
            # Query the dashboard for results
            query = """
            SELECT 
                table_name,
                overall_score,
                quality_tier,
                risk_level,
                total_alerts,
                critical_alerts,
                high_alerts,
                dashboard_refresh_time
            FROM {{ ref('core_data_quality_dashboard') }}
            ORDER BY overall_score DESC
            """
            
            # Run query using dbt
            cmd = ["dbt", "run-operation", "execute_query", "--args", f"query={query}"]
            result = subprocess.run(cmd, capture_output=True, text=True)
            
            if result.returncode == 0:
                # Parse results (simplified - in production you'd use proper JSON parsing)
                results = {
                    "timestamp": datetime.now().isoformat(),
                    "tables": [],
                    "summary": {}
                }
                
                # For now, return a mock structure
                # In production, you'd parse actual dbt output
                logger.info("Quality results retrieved successfully")
                return results
            else:
                logger.error(f"Failed to get quality results: {result.stderr}")
                return {}
                
        except Exception as e:
            logger.error(f"Error getting quality results: {e}")
            return {}
    
    def generate_report(self, results: Dict[str, Any]) -> str:
        """Generate a quality check report."""
        logger.info("Generating quality check report...")
        
        timestamp = datetime.now().strftime("%Y%m%d_%H%M%S")
        report_file = self.results_dir / f"quality_report_{timestamp}.json"
        
        # Add metadata to results
        results["report_metadata"] = {
            "generated_at": datetime.now().isoformat(),
            "version": "1.0.0",
            "project_root": str(self.project_root)
        }
        
        try:
            with open(report_file, 'w') as f:
                json.dump(results, f, indent=2, default=str)
            
            logger.info(f"Report generated: {report_file}")
            return str(report_file)
            
        except IOError as e:
            logger.error(f"Failed to generate report: {e}")
            return ""
    
    def check_alerts(self) -> List[Dict[str, Any]]:
        """Check for new alerts and return them."""
        logger.info("Checking for new alerts...")
        
        try:
            os.chdir(self.dbt_project_path)
            
            # Query for new alerts
            query = """
            SELECT 
                alert_id,
                alert_type,
                table_name,
                priority_level,
                alert_message,
                alert_timestamp
            FROM {{ ref('data_quality_alerts') }}
            WHERE alert_status = 'NEW'
            ORDER BY priority_level, alert_timestamp DESC
            """
            
            # For now, return mock alerts
            # In production, you'd parse actual dbt output
            alerts = []
            logger.info(f"Found {len(alerts)} new alerts")
            
            return alerts
            
        except Exception as e:
            logger.error(f"Error checking alerts: {e}")
            return []
    
    def send_notifications(self, alerts: List[Dict[str, Any]]) -> bool:
        """Send notifications for alerts."""
        logger.info(f"Sending notifications for {len(alerts)} alerts...")
        
        if not alerts:
            logger.info("No alerts to notify about")
            return True
        
        # Group alerts by priority
        critical_alerts = [a for a in alerts if a.get("priority_level") == "CRITICAL"]
        high_alerts = [a for a in alerts if a.get("priority_level") == "HIGH"]
        
        # Send notifications based on priority
        if critical_alerts:
            self._send_critical_notification(critical_alerts)
        
        if high_alerts:
            self._send_high_priority_notification(high_alerts)
        
        logger.info("Notifications sent successfully")
        return True
    
    def _send_critical_notification(self, alerts: List[Dict[str, Any]]) -> None:
        """Send critical alert notification."""
        logger.warning(f"CRITICAL ALERTS: {len(alerts)} critical issues detected")
        
        for alert in alerts:
            logger.warning(f"  - {alert.get('alert_type')} on {alert.get('table_name')}: {alert.get('alert_message')}")
        
        # In production, this would send email/Slack notifications
        # For now, just log the alerts
    
    def _send_high_priority_notification(self, alerts: List[Dict[str, Any]]) -> None:
        """Send high priority alert notification."""
        logger.info(f"HIGH PRIORITY ALERTS: {len(alerts)} high priority issues detected")
        
        for alert in alerts:
            logger.info(f"  - {alert.get('alert_type')} on {alert.get('table_name')}: {alert.get('alert_message')}")
        
        # In production, this would send email/Slack notifications
        # For now, just log the alerts
    
    def run_full_check(self, target: str = "dev") -> bool:
        """Run complete quality check cycle."""
        logger.info("Starting full quality check cycle...")
        
        steps = [
            ("Running dbt models", lambda: self.run_dbt_models(target)),
            ("Running dbt tests", lambda: self.run_dbt_tests(target)),
            ("Getting quality results", self.get_quality_results),
            ("Checking alerts", self.check_alerts),
            ("Sending notifications", lambda: self.send_notifications([])),
        ]
        
        results = {}
        
        for step_name, step_func in steps:
            logger.info(f"Step: {step_name}")
            try:
                result = step_func()
                results[step_name] = result
                
                if step_name in ["Running dbt models", "Running dbt tests"] and not result:
                    logger.error(f"Critical step failed: {step_name}")
                    return False
                    
            except Exception as e:
                logger.error(f"Step failed: {step_name} - {e}")
                results[step_name] = {"error": str(e)}
        
        # Generate final report
        report_file = self.generate_report(results)
        if report_file:
            logger.info(f"Full quality check completed. Report: {report_file}")
        else:
            logger.warning("Quality check completed but report generation failed")
        
        return True
    
    def run_continuous_monitoring(self, interval_minutes: int = 60) -> None:
        """Run continuous monitoring with specified interval."""
        logger.info(f"Starting continuous monitoring (interval: {interval_minutes} minutes)")
        
        while True:
            try:
                logger.info("Running quality check cycle...")
                success = self.run_full_check()
                
                if success:
                    logger.info("Quality check cycle completed successfully")
                else:
                    logger.error("Quality check cycle failed")
                
                # Wait for next interval
                logger.info(f"Waiting {interval_minutes} minutes until next check...")
                import time
                time.sleep(interval_minutes * 60)
                
            except KeyboardInterrupt:
                logger.info("Continuous monitoring stopped by user")
                break
            except Exception as e:
                logger.error(f"Error in continuous monitoring: {e}")
                logger.info("Continuing with next cycle...")


def main():
    """Main entry point."""
    import argparse
    
    parser = argparse.ArgumentParser(description="Data Quality Check Runner")
    parser.add_argument("--project-root", default=os.getcwd(), help="Project root directory")
    parser.add_argument("--target", default="dev", help="dbt target environment")
    parser.add_argument("--mode", choices=["single", "continuous"], default="single", 
                       help="Run mode: single check or continuous monitoring")
    parser.add_argument("--interval", type=int, default=60, 
                       help="Interval in minutes for continuous mode")
    
    args = parser.parse_args()
    
    runner = QualityCheckRunner(args.project_root)
    
    if args.mode == "single":
        success = runner.run_full_check(args.target)
        sys.exit(0 if success else 1)
    else:
        runner.run_continuous_monitoring(args.interval)


if __name__ == "__main__":
    main()
