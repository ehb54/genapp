#!/bin/bash
set -eu
cd "$(dirname "$0")"
if [ "$#" -eq 0 ]; then
    set -- start
fi
exec python3 ./messaging_supervisor.py "$@"
