#!/usr/bin/env python3
"""validate-propositions.py was retired on 2027-01-01. Use `propositions validate ledger` instead."""
import sys

sys.stderr.write(
    "validate-propositions.py was retired on 2027-01-01: use the propositions command-line tool instead.\n"
    "  propositions validate ledger --jsonl <ledger> --meta <metadata> --tex <main file> [--strict]\n"
    "The propositions plugin fetches it on macOS. The releases, and how to build it on Linux:\n"
    "  https://github.com/ManuscriptTools/manuscript-tools/releases\n"
    "  https://github.com/ManuscriptTools/manuscript-tools/tree/main/plugins/propositions#the-command-line-tool\n"
)
sys.exit(2)
