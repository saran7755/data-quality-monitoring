from setuptools import setup, find_packages

with open("README.md", "r", encoding="utf-8") as fh:
    long_description = fh.read()

with open("requirements.txt", "r", encoding="utf-8") as fh:
    requirements = [line.strip() for line in fh if line.strip() and not line.startswith("#")]

setup(
    name="data-quality-monitoring",
    version="1.0.0",
    author="Data Engineering Team",
    author_email="data-team@company.com",
    description="Comprehensive data quality monitoring and alerting system",
    long_description=long_description,
    long_description_content_type="text/markdown",
    url="https://github.com/company/data-quality-monitoring",
    packages=find_packages(),
    classifiers=[
        "Development Status :: 4 - Beta",
        "Intended Audience :: Developers",
        "License :: OSI Approved :: MIT License",
        "Operating System :: OS Independent",
        "Programming Language :: Python :: 3",
        "Programming Language :: Python :: 3.8",
        "Programming Language :: Python :: 3.9",
        "Programming Language :: Python :: 3.10",
        "Programming Language :: Python :: 3.11",
    ],
    python_requires=">=3.8",
    install_requires=requirements,
    extras_require={
        "dev": [
            "pytest>=7.4.0",
            "pytest-cov>=4.1.0",
            "black>=23.0.0",
            "flake8>=6.0.0",
        ],
        "airflow": [
            "apache-airflow>=2.7.0",
        ],
        "snowflake": [
            "snowflake-connector-python>=3.6.0",
        ],
    },
    entry_points={
        "console_scripts": [
            "dq-monitor=scripts.cli:main",
            "dq-setup=scripts.setup_environment:main",
        ],
    },
    include_package_data=True,
    package_data={
        "": ["*.yml", "*.yaml", "*.sql", "*.md"],
    },
)
