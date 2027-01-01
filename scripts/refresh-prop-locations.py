#!/usr/bin/env python3
"""refresh-prop-locations.py was retired on 2027-01-01. Use `propositions locations` instead."""
import sys

sys.stderr.write(
    "refresh-prop-locations.py was retired on 2027-01-01: use the propositions command-line tool instead.\n"
    "  propositions locations --jsonl <ledger> --tex <main file> [--dry-run]\n"
    "The propositions plugin fetches it on macOS. The releases, and how to build it on Linux:\n"
    "  https://github.com/ManuscriptTools/manuscript-tools/releases\n"
    "  https://github.com/ManuscriptTools/manuscript-tools/tree/main/plugins/propositions#the-command-line-tool\n"
)
sys.exit(2)
