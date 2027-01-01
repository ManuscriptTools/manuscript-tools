#!/usr/bin/env python3
"""Runs `propositions migrate json-to-jsonl` with the arguments given (run-tool.sh). Python only because callers start it with python3."""
import os
import sys

tool = os.path.join(os.path.dirname(os.path.abspath(__file__)), "run-tool.sh")
os.execv("/bin/bash", ["bash", tool, "migrate", "json-to-jsonl", *sys.argv[1:]])
