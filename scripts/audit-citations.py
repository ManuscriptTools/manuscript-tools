#!/usr/bin/env python3
"""audit-citations.py was retired on 2026-11-21. Use `propositions audit citations` instead."""
import sys

sys.stderr.write(
    "audit-citations.py was retired on 2026-11-21: use the propositions command-line tool instead.\n"
    "  propositions audit citations --manuscript-root <directory> [--tex <main file>] [--report-format md|json]\n"
    "The propositions plugin fetches it on macOS. The releases, and how to build it on Linux:\n"
    "  https://github.com/ManuscriptTools/manuscript-tools/releases\n"
    "  https://github.com/ManuscriptTools/manuscript-tools/tree/main/plugins/propositions#the-command-line-tool\n"
)
sys.exit(2)
