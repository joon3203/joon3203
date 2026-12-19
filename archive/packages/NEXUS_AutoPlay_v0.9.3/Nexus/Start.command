#!/bin/bash
cd "$(dirname "$0")" || exit 1
open -a "Google Chrome" "$PWD/NEXUS_Arena.html" || open "$PWD/NEXUS_Arena.html"
