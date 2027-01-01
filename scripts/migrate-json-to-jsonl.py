#!/usr/bin/env python3
"""migrate-json-to-jsonl.py was retired on 2027-01-01. Use `propositions migrate json-to-jsonl` instead."""
import sys

sys.stderr.write(
    "migrate-json-to-jsonl.py was retired on 2027-01-01: use the propositions command-line tool instead.\n"
    "  propositions migrate json-to-jsonl <input> [--write]\n"
    "The propositions plugin fetches it on macOS. The releases, and how to build it on Linux:\n"
    "  https://github.com/ManuscriptTools/manuscript-tools/releases\n"
    "  https://github.com/ManuscriptTools/manuscript-tools/tree/main/plugins/propositions#the-command-line-tool\n"
)
sys.exit(2)
