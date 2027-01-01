#!/bin/bash
# Runs `propositions audit all` with the arguments given (run-tool.sh).
exec bash "$(cd "$(dirname "$0")" && pwd)/run-tool.sh" audit all "$@"
