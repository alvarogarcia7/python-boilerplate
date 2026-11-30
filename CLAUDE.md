# CLAUDE.md

## Build system

- This project keeps its own `Makefile` and `makefiles/*.mk`. The global "no Makefile, use `bin/std`" rule does not apply here.
- Run tasks through `make`: `make help` lists every target. Every target has a `## description` and its own `.PHONY` line below it.
- Python goes through uv only: `uv sync --frozen`, `uv run`. Never `pip`.
- Pre-commit hooks call `make typecheck` and `make test-python`, so contributors need `make` and uv.
- Lint the entry Makefile with `checkmake Makefile`. The fragments in `makefiles/` are not checked on their own.
- Verify the build system with `make verify-all`. It runs the checks in `scripts/verify-makefiles.sh`.
