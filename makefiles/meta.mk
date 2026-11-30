# This Makefile provides meta targets for verifying the integrity and structure
# of the build system itself

MAKEFILES_DIR := makefiles
# Dynamically discover all .mk files in makefiles directory (excluding meta.mk itself)
MAKEFILES := $(filter-out $(MAKEFILES_DIR)/meta.mk, $(wildcard $(MAKEFILES_DIR)/*.mk))
# Also include the top-level Makefile for verification
ALL_MAKEFILES := Makefile $(MAKEFILES)

# Check that all expected makefiles exist
verify-makefiles-exist: ## Verify all expected makefiles exist
	@for file in $(MAKEFILES); do \
		if [ ! -f "$$file" ]; then \
			echo "ERROR: Missing makefile: $$file"; \
			exit 1; \
		fi; \
	done
	@echo "✓ All expected makefiles exist"
.PHONY: verify-makefiles-exist

# Check that makefiles parse: a dry run of each file fails on syntax errors
verify-makefiles-readable: verify-makefiles-exist ## Verify makefiles are readable
	@for file in $(MAKEFILES); do \
		if ! make -n -f "$$file" >/dev/null 2>&1; then \
			echo "ERROR: Cannot parse makefile: $$file"; \
			exit 1; \
		fi; \
	done
	@echo "✓ All makefiles are readable"
.PHONY: verify-makefiles-readable

# Check that main Makefile includes all expected makefiles
verify-main-includes: verify-makefiles-exist ## Verify main Makefile includes all modules
	@for file in $(MAKEFILES); do \
		if ! grep -qxF "include $$file" Makefile; then \
			echo "ERROR: Main Makefile does not include: $$file"; \
			exit 1; \
		fi; \
	done
	@echo "✓ Main Makefile includes all modular makefiles"
.PHONY: verify-main-includes

# Check that every target has a .PHONY declaration (variables are not targets)
verify-phony-declarations: verify-makefiles-readable ## Verify .PHONY declarations
	@status=0; \
	for file in $(ALL_MAKEFILES); do \
		phony=$$(grep '^\.PHONY:' "$$file" | sed 's/^\.PHONY://' | tr ' ' '\n'); \
		for target in $$(grep -E '^[a-zA-Z0-9_-]+:' "$$file" | grep -v ':=' | cut -d: -f1); do \
			if ! echo "$$phony" | grep -qx "$$target"; then \
				echo "ERROR: Target '$$target' in $$file not declared as .PHONY"; \
				status=1; \
			fi; \
		done; \
	done; \
	exit $$status
	@echo "✓ .PHONY declarations verified"
.PHONY: verify-phony-declarations

# Verify that no duplicate targets exist across makefiles
verify-no-duplicates: verify-makefiles-readable ## Verify no duplicate targets
	@targets=""; \
	for file in $(ALL_MAKEFILES); do \
		targets="$$targets $$(grep -E '^[a-zA-Z0-9_-]+:' $$file | grep -v ':=' | cut -d: -f1)"; \
	done; \
	duplicates=$$(printf '%s\n' $$targets | sort | uniq -d); \
	if [ -n "$$duplicates" ]; then \
		echo "ERROR: Duplicate targets found: $$duplicates"; \
		exit 1; \
	fi
	@echo "✓ No duplicate targets across makefiles"
.PHONY: verify-no-duplicates

# Test that all targets from modular makefiles are accessible
verify-targets-accessible: verify-main-includes ## Verify targets are accessible from root
	@targets=$$(grep -h -E '^[a-zA-Z0-9_-]+:' $(MAKEFILES) | grep -v ':=' | cut -d: -f1 | sort -u); \
	for target in $$targets; do \
		if ! make -n $$target >/dev/null 2>&1; then \
			echo "ERROR: Target '$$target' not accessible from repository root"; \
			exit 1; \
		fi; \
	done; \
	echo "✓ All targets from modular makefiles are accessible"
.PHONY: verify-targets-accessible

# List all available targets with their help text
list-targets: ## List all available make targets
	@echo "Available targets:"; \
	echo ""; \
	grep -h "##" $(ALL_MAKEFILES) 2>/dev/null | \
		grep -E "^[a-zA-Z0-9_-]+:" | \
		sed 's/:.*##\s*/:/' | \
		sed 's/:/ /'
.PHONY: list-targets

# Run all verification checks
verify-all: verify-makefiles-exist verify-makefiles-readable verify-main-includes verify-phony-declarations verify-no-duplicates verify-targets-accessible ## Run all makefile verification checks
	@echo "✓ All makefile verifications passed"
.PHONY: verify-all
