# Contributing to Data Quality Monitoring System

Thank you for your interest in contributing to the Data Quality Monitoring System! This document provides guidelines and information for contributors.

## Table of Contents

- [Getting Started](#getting-started)
- [Development Setup](#development-setup)
- [Contributing Guidelines](#contributing-guidelines)
- [Code of Conduct](#code-of-conduct)
- [Pull Request Process](#pull-request-process)
- [Release Process](#release-process)
- [Community](#community)

## Getting Started

### Prerequisites

- Python 3.8+
- Git
- GitHub account
- Basic knowledge of dbt, SQL, and data engineering concepts

### Setting Up Your Development Environment

1. **Fork the repository**
   ```bash
   # Fork the repository on GitHub
   # Clone your fork locally
   git clone https://github.com/yourusername/data-quality-monitoring.git
   cd data-quality-monitoring
   ```

2. **Set up upstream remote**
   ```bash
   git remote add upstream https://github.com/original-owner/data-quality-monitoring.git
   ```

3. **Create a virtual environment**
   ```bash
   python -m venv venv
   source venv/bin/activate  # On Windows: venv\Scripts\activate
   ```

4. **Install dependencies**
   ```bash
   pip install -r requirements.txt
   pip install -r requirements-dev.txt
   ```

5. **Set up pre-commit hooks**
   ```bash
   pre-commit install
   ```

6. **Configure your environment**
   ```bash
   cp .env.example .env
   # Update .env with your development credentials
   ```

## Development Setup

### Running Tests

```bash
# Run all tests
pytest

# Run with coverage
pytest --cov=scripts --cov-report=html

# Run specific test file
pytest tests/test_quality_checks.py
```

### Code Quality

```bash
# Format code
black scripts/ dbt_project/

# Check imports
isort scripts/ dbt_project/

# Lint code
flake8 scripts/ dbt_project/

# Type checking
mypy scripts/
```

### dbt Development

```bash
cd dbt_project

# Install dbt packages
dbt deps

# Run dbt models
dbt run --select +data_quality

# Run tests
dbt test --select data_quality

# Generate docs
dbt docs generate
```

### Running the System

```bash
# Run setup script
python scripts/setup_environment.py

# Run quality checks
python scripts/run_quality_checks.py --mode single

# Start continuous monitoring
python scripts/run_quality_checks.py --mode continuous
```

## Contributing Guidelines

### Types of Contributions

We welcome the following types of contributions:

1. **Bug Fixes**: Fix issues reported in the bug tracker
2. **Feature Enhancements**: Add new features or improve existing ones
3. **Documentation**: Improve documentation, add examples, or fix typos
4. **Performance Improvements**: Optimize code for better performance
5. **Testing**: Add tests or improve test coverage

### Guidelines for Contributions

#### Code Style

- Follow PEP 8 for Python code
- Use Black for code formatting
- Use isort for import sorting
- Add type hints where appropriate
- Write descriptive commit messages

#### Documentation

- Update relevant documentation for any changes
- Add docstrings to new functions and classes
- Include examples in documentation
- Keep documentation up-to-date with code changes

#### Testing

- Write unit tests for new functionality
- Ensure all tests pass before submitting
- Aim for high test coverage
- Test edge cases and error conditions

### Commit Message Guidelines

Use the following format for commit messages:

```
type(scope): description

[optional body]

[optional footer]
```

**Types:**
- `feat`: New feature
- `fix`: Bug fix
- `docs`: Documentation changes
- `style`: Code style changes (formatting, missing semicolons, etc.)
- `refactor`: Code refactoring
- `test`: Adding or updating tests
- `chore`: Maintenance tasks

**Examples:**
```
feat(alerts): add Slack webhook integration

Add support for sending alerts to Slack channels via webhook.
This includes configuration options and error handling.

Closes #123
```

```
fix(dbt): resolve null pointer exception in quality metrics

Fix issue where null values in source tables caused
the quality metrics calculation to fail.

Fixes #456
```

## Pull Request Process

### Creating a Pull Request

1. **Create a new branch**
   ```bash
   git checkout -b feature/your-feature-name
   ```

2. **Make your changes**
   - Write clean, well-documented code
   - Add tests for new functionality
   - Update documentation

3. **Run tests and quality checks**
   ```bash
   # Run all tests
   pytest
   
   # Check code quality
   black --check scripts/
   flake8 scripts/
   mypy scripts/
   
   # Run dbt tests
   cd dbt_project && dbt test
   ```

4. **Commit your changes**
   ```bash
   git add .
   git commit -m "feat(scope): your commit message"
   ```

5. **Push to your fork**
   ```bash
   git push origin feature/your-feature-name
   ```

6. **Create a Pull Request**
   - Go to the GitHub repository
   - Click "New Pull Request"
   - Select your branch
   - Fill out the PR template
   - Submit the PR

### Pull Request Template

```markdown
## Description
Brief description of the changes made.

## Type of Change
- [ ] Bug fix
- [ ] New feature
- [ ] Breaking change
- [ ] Documentation update

## Testing
- [ ] All tests pass
- [ ] New tests added for new functionality
- [ ] Manual testing completed

## Checklist
- [ ] Code follows project style guidelines
- [ ] Self-review of the code completed
- [ ] Documentation updated
- [ ] Environment variables documented (if applicable)
- [ ] Breaking changes documented (if applicable)

## Issues
Closes #(issue number)
```

### Review Process

1. **Automated Checks**: CI/CD pipeline will run tests and quality checks
2. **Code Review**: Maintainers will review your code
3. **Feedback**: Address any feedback or requested changes
4. **Approval**: Once approved, your PR will be merged

## Release Process

### Versioning

We use semantic versioning (SemVer):
- `MAJOR.MINOR.PATCH`
- `MAJOR`: Breaking changes
- `MINOR`: New features (backward compatible)
- `PATCH`: Bug fixes (backward compatible)

### Release Steps

1. **Update version numbers**
2. **Update CHANGELOG.md**
3. **Create release tag**
4. **Generate release notes**
5. **Publish to PyPI (if applicable)**
6. **Update documentation**

## Code of Conduct

### Our Pledge

We are committed to providing a welcoming and inclusive environment for all contributors.

### Our Standards

- Be respectful and considerate
- Use welcoming and inclusive language
- Focus on what is best for the community
- Show empathy towards other community members

### Unacceptable Behavior

- Harassment, discrimination, or hate speech
- Personal attacks or insults
- Spam or off-topic content
- Sharing private information without consent

### Reporting Issues

If you experience or witness unacceptable behavior, please contact:
- Email: conduct@data-quality-monitoring.com
- GitHub: @project-maintainers

## Community

### Getting Help

- **Discussions**: [GitHub Discussions](https://github.com/yourusername/data-quality-monitoring/discussions)
- **Issues**: [GitHub Issues](https://github.com/yourusername/data-quality-monitoring/issues)
- **Discord**: [Join our Discord server](https://discord.gg/data-quality)
- **Email**: support@data-quality-monitoring.com

### Contributing to Documentation

- **Documentation**: Edit files in the `docs/` directory
- **Examples**: Add examples to the `examples/` directory
- **Tutorials**: Create tutorials in the `tutorials/` directory

### Recognizing Contributors

We recognize all contributors in:
- README.md contributors section
- Release notes
- Annual contributor highlights

## Resources

### Development Resources

- [dbt Documentation](https://docs.getdbt.com/)
- [Great Expectations](https://docs.greatexpectations.io/)
- [Apache Airflow](https://airflow.apache.org/docs/)
- [Snowflake Documentation](https://docs.snowflake.com/)

### Learning Resources

- [Data Engineering Best Practices](https://www.dataengineeringbestpractices.com/)
- [Data Quality Fundamentals](https://www.dataqualityfundamentals.com/)
- [Python Testing Guide](https://docs.pytest.org/)

### Tools

- [VS Code](https://code.visualstudio.com/) - Recommended IDE
- [Docker](https://www.docker.com/) - Containerization
- [GitHub Desktop](https://desktop.github.com/) - Git GUI

## Questions?

If you have any questions about contributing, please:

1. Check the [FAQ](docs/faq.md)
2. Search existing [Issues](https://github.com/yourusername/data-quality-monitoring/issues)
3. Start a [Discussion](https://github.com/yourusername/data-quality-monitoring/discussions)
4. Contact the maintainers

---

Thank you for contributing to the Data Quality Monitoring System! :heart:
