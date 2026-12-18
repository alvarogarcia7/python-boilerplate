#!/usr/bin/env python3
"""Enforce .commit-policy on a range of commits (used by the CI pipeline).

Every commit in BASE..HEAD must:
  - have an author email listed in the policy file (one per line, "#" comments);
  - carry no Co-Authored-By trailer in its message.

Policy entries may use $NAME or ${NAME}. Values come from a .env file beside the
policy file, then from the environment. An unset variable is an error (fails closed).

Usage: check_commit_policy.py BASE HEAD [--policy PATH]
Exit codes: 0 all commits allowed, 1 violations found, 2 the check itself failed.
"""

import argparse
import os
import re
import subprocess
import sys

TRAILER_RE = re.compile(r"^\s*co-authored-by\s*:", re.IGNORECASE | re.MULTILINE)
ENV_LINE_RE = re.compile(r"^[ \t]*([A-Za-z_][A-Za-z0-9_]*)[ \t]*=[ \t]*(.*)$")
ENV_REF_RE = re.compile(r"\$\{([A-Za-z_][A-Za-z0-9_]*)\}|\$([A-Za-z_][A-Za-z0-9_]*)")


class PolicyError(Exception):
    """The policy file itself is unusable; the check cannot run."""


def unquote(value: str) -> str:
    value = value.rstrip("\r\n").strip()
    if len(value) >= 2 and value[0] == value[-1] and value[0] in "\"'":
        return value[1:-1]
    return value


def read_env_file(path: str) -> dict[str, str]:
    values: dict[str, str] = {}
    if not os.path.isfile(path):
        return values
    with open(path, encoding="utf-8") as env_file:
        for line in env_file:
            match = ENV_LINE_RE.match(line)
            if match:
                values[match.group(1)] = unquote(match.group(2))
    return values


def expand_entry(entry: str, env_values: dict[str, str]) -> str:
    def replace(match: re.Match[str]) -> str:
        name = match.group(1) or match.group(2)
        value = env_values.get(name) or os.environ.get(name, "")
        if not value:
            raise PolicyError(
                f"policy entry '{entry}' uses ${name}, which is not set in .env or the environment"
            )
        return value

    return ENV_REF_RE.sub(replace, entry)


def load_allowed(policy_path: str) -> set[str]:
    if not os.path.isfile(policy_path):
        raise PolicyError(f"policy file {policy_path} is missing")
    env_values = read_env_file(os.path.join(os.path.dirname(policy_path), ".env"))
    allowed: set[str] = set()
    with open(policy_path, encoding="utf-8") as policy:
        for line in policy:
            raw = line.split("#", 1)[0].strip()
            if raw:
                allowed.add(expand_entry(raw, env_values).strip().lower())
    if not allowed:
        raise PolicyError(f"{policy_path} lists no allowed emails")
    return allowed


def git(*args: str) -> str:
    return subprocess.run(
        ["git", *args], check=True, capture_output=True, text=True
    ).stdout


def commits_in_range(base: str, head: str) -> list[tuple[str, str, str]]:
    shas = git("rev-list", "--reverse", head, "--not", base).split()
    commits: list[tuple[str, str, str]] = []
    for sha in shas:
        author_email, _, message = git("show", "-s", "--format=%ae%n%B", sha).partition(
            "\n"
        )
        commits.append((sha, author_email.strip(), message))
    return commits


def main() -> int:
    parser = argparse.ArgumentParser(
        description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter
    )
    parser.add_argument("base")
    parser.add_argument("head")
    parser.add_argument("--policy", default=".commit-policy")
    args = parser.parse_args()

    try:
        allowed = load_allowed(args.policy)
        commits = commits_in_range(args.base, args.head)
    except (PolicyError, subprocess.CalledProcessError, OSError) as error:
        print(f"commit-policy: check failed: {error}", file=sys.stderr)
        return 2

    failures: list[str] = []
    for sha, author_email, message in commits:
        if author_email.lower() not in allowed:
            failures.append(
                f"{sha[:10]}: author {author_email} is not listed in {args.policy}"
            )
        if TRAILER_RE.search(message):
            failures.append(f"{sha[:10]}: message contains a Co-Authored-By trailer")

    if failures:
        print("commit-policy: violations found:", file=sys.stderr)
        for failure in failures:
            print(f"  - {failure}", file=sys.stderr)
        return 1

    print(f"commit-policy: {len(commits)} commit(s) checked, all allowed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
