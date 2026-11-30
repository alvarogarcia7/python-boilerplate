# This Makefile provides meta targets for verifying the integrity and structure
# of the build system itself. The checks live in scripts/verify-makefiles.sh.

MAKEFILES_DIR := makefiles
# Dynamically discover all .mk files in makefiles directory (excluding meta.mk itself)
MAKEFILES := $(filter-out $(MAKEFILES_DIR)/meta.mk, $(wildcard $(MAKEFILES_DIR)/*.mk))
# Also include the top-level Makefile for verification
ALL_MAKEFILES := Makefile $(MAKEFILES)

VERIFY_MAKEFILES := scripts/verify-makefiles.sh

# Check that all expected makefiles exist
verify-makefiles-exist: ## Verify all expected makefiles exist
	@$(VERIFY_MAKEFILES) exist
.PHONY: verify-makefiles-exist

# Check that makefiles parse: a dry run of each file fails on syntax errors
verify-makefiles-readable: verify-makefiles-exist ## Verify makefiles are readable
	@$(VERIFY_MAKEFILES) readable
.PHONY: verify-makefiles-readable

# Check that main Makefile includes all expected makefiles
verify-main-includes: verify-makefiles-exist ## Verify main Makefile includes all modules
	@$(VERIFY_MAKEFILES) includes
.PHONY: verify-main-includes

# Check that every target has a .PHONY declaration
verify-phony-declarations: verify-makefiles-readable ## Verify .PHONY declarations
	@$(VERIFY_MAKEFILES) phony
.PHONY: verify-phony-declarations

# Verify that no duplicate targets exist across makefiles
verify-no-duplicates: verify-makefiles-readable ## Verify no duplicate targets
	@$(VERIFY_MAKEFILES) duplicates
.PHONY: verify-no-duplicates

# Test that all targets from modular makefiles are accessible
verify-targets-accessible: verify-main-includes ## Verify targets are accessible from root
	@$(VERIFY_MAKEFILES) accessible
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
