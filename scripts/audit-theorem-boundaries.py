#!/usr/bin/env python3
"""audit-theorem-boundaries.py was retired on 2027-01-01. Use `propositions audit theorems` instead."""
import sys

sys.stderr.write(
    "audit-theorem-boundaries.py was retired on 2027-01-01: use the propositions command-line tool instead.\n"
    "  propositions audit theorems <main file> [--format text|md|json] [--jsonl <ledger>]\n"
    "The propositions plugin fetches it on macOS. The releases, and how to build it on Linux:\n"
    "  https://github.com/ManuscriptTools/manuscript-tools/releases\n"
    "  https://github.com/ManuscriptTools/manuscript-tools/tree/main/plugins/propositions#the-command-line-tool\n"
)
sys.exit(2)
