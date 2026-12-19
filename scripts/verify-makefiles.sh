#!/usr/bin/env bash
# Verify the integrity and structure of the build system itself.
# Run from the repository root. Usage: scripts/verify-makefiles.sh <check>
set -euo pipefail

# Modular makefiles, excluding meta.mk itself
MAKEFILES=$(find makefiles -name '*.mk' ! -name meta.mk | sort)
# The top-level Makefile is verified too
ALL_MAKEFILES="Makefile $MAKEFILES"

check_exist() {
	for file in $MAKEFILES; do
		if [ ! -f "$file" ]; then
			echo "ERROR: Missing makefile: $file"
			exit 1
		fi
	done
	echo "✓ All expected makefiles exist"
}

# A dry run of each file fails on syntax errors
check_readable() {
	for file in $MAKEFILES; do
		# A module on its own may need targets from its siblings (check-uv): ignore those errors
		out=$(make -n -f "$file" 2>&1 || true)
		if printf '%s\n' "$out" | grep -v 'No rule to make target' | grep '\*\*\*' >/dev/null; then
			echo "ERROR: Cannot parse makefile: $file"
			exit 1
		fi
	done
	echo "✓ All makefiles are readable"
}

check_includes() {
	for file in $MAKEFILES; do
		if ! grep -qxF "include $file" Makefile; then
			echo "ERROR: Main Makefile does not include: $file"
			exit 1
		fi
	done
	echo "✓ Main Makefile includes all modular makefiles"
}

# Every target needs a .PHONY declaration (variables are not targets)
check_phony() {
	status=0
	for file in $ALL_MAKEFILES; do
		phony=$(grep '^\.PHONY:' "$file" | sed 's/^\.PHONY://' | tr ' ' '\n')
		for target in $(grep -E '^[a-zA-Z0-9_-]+:' "$file" | grep -v ':=' | cut -d: -f1); do
			if ! grep -qx "$target" <<<"$phony"; then
				echo "ERROR: Target '$target' in $file not declared as .PHONY"
				status=1
			fi
		done
	done
	if [ "$status" -ne 0 ]; then
		exit 1
	fi
	echo "✓ .PHONY declarations verified"
}

check_duplicates() {
	targets=""
	for file in $ALL_MAKEFILES; do
		targets="$targets $(grep -E '^[a-zA-Z0-9_-]+:' "$file" | grep -v ':=' | cut -d: -f1)"
	done
	duplicates=$(printf '%s\n' $targets | sort | uniq -d)
	if [ -n "$duplicates" ]; then
		echo "ERROR: Duplicate targets found: $duplicates"
		exit 1
	fi
	echo "✓ No duplicate targets across makefiles"
}

check_accessible() {
	targets=$(grep -h -E '^[a-zA-Z0-9_-]+:' $MAKEFILES | grep -v ':=' | cut -d: -f1 | sort -u)
	for target in $targets; do
		if ! make -n "$target" >/dev/null 2>&1; then
			echo "ERROR: Target '$target' not accessible from repository root"
			exit 1
		fi
	done
	echo "✓ All targets from modular makefiles are accessible"
}

# Make prints "overriding recipe" / "ignoring old recipe" when a target gets two recipes
check_warnings() {
	status=0
	for target in help init test install-dev install-githooks; do
		out=$(make -n "$target" 2>&1 || true)
		if printf '%s\n' "$out" | grep -E 'warning: (overriding|ignoring old) recipe' >/dev/null; then
			echo "ERROR: make -n $target prints recipe-override warnings"
			status=1
		fi
	done
	if [ "$status" -ne 0 ]; then
		exit 1
	fi
	echo "✓ No 'overriding recipe' warnings"
}

case "${1:?usage: $0 <check>}" in
exist) check_exist ;;
readable) check_readable ;;
includes) check_includes ;;
phony) check_phony ;;
duplicates) check_duplicates ;;
accessible) check_accessible ;;
warnings) check_warnings ;;
*)
	echo "ERROR: Unknown check: $1"
	exit 2
	;;
esac
