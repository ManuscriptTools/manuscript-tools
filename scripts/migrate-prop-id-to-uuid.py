#!/usr/bin/env python3
"""migrate-prop-id-to-uuid.py was retired on 2027-01-01. Use `propositions migrate ids` instead."""
import sys

sys.stderr.write(
    "migrate-prop-id-to-uuid.py was retired on 2027-01-01: use the propositions command-line tool instead.\n"
    "  propositions migrate ids <ledger>... --out-dir <directory> --emit-map <file> [--write]\n"
    "The propositions plugin fetches it on macOS. The releases, and how to build it on Linux:\n"
    "  https://github.com/ManuscriptTools/manuscript-tools/releases\n"
    "  https://github.com/ManuscriptTools/manuscript-tools/tree/main/plugins/propositions#the-command-line-tool\n"
)
sys.exit(2)
