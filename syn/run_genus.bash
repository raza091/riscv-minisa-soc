#!/usr/bin/bash
# Versioned Genus launcher (adapted from the VN-team structure, no site paths).
# Set your Cadence env however your install needs (module load / source cshrc).
RUN_FILE="$(dirname "$(readlink -f "$0")")/run.tcl"
LAST_VER=$(find . -maxdepth 1 -type d -name "ver*" | sed 's|./ver||' | sort -n | tail -1)
LAST_VER=${LAST_VER:-0}
export VERSION_DIR="ver$((LAST_VER+1))"
mkdir -p ${VERSION_DIR}/logs
echo "VERSION_DIR=${VERSION_DIR}"
genus -wait 90 -f "$RUN_FILE" -log ${VERSION_DIR}/logs/genus.log -overwrite
