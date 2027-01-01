#!/usr/bin/env python3
"""Runs `propositions audit symbols` with the arguments given (run-tool.sh). Python only because callers start it with python3."""
import os
import sys

tool = os.path.join(os.path.dirname(os.path.abspath(__file__)), "run-tool.sh")
os.execv("/bin/bash", ["bash", tool, "audit", "symbols", *sys.argv[1:]])
