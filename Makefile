# Include modular makefiles organized by responsibility
include makefiles/uv.mk
include makefiles/python.mk
include makefiles/docker.mk
include makefiles/ruff.mk
include makefiles/meta.mk
include makefiles/hypothesis.mk

.DEFAULT_GOAL := help

help: list-targets ## Show available targets
.PHONY: help

all: test ## Run everything (same as test)
.PHONY: all

clean: ## Remove tool caches
	rm -rf .pytest_cache .mypy_cache .ruff_cache
	find . -path ./.venv -prune -o -name __pycache__ -type d -exec rm -rf {} +
.PHONY: clean

install-githooks: check-uv ## Install git hooks
	uv run pre-commit install
.PHONY: install-githooks

# test-python already collects tests/property_tests, so it is not repeated here
test: check-uv typecheck test-python ## Execute all tests
.PHONY: test

pre-commit: ## Git hook for pre-commit
	uv run pre-commit run --all-files
.PHONY: pre-commit

init: ## Initialize this project in this folder (or git worktree) after clone
	${MAKE} install-dev
	${MAKE} install-githooks
	${MAKE} test
.PHONY: init
