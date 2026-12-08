#!/usr/bin/env bash

# This file is part of the zapret-sing-box-docker distribution.
# See <https://github.com/F33RNI/zapret-sing-box-docker> for more info.
#
# Copyright (c) 2025-2026 Fern Lane.
#
# Permission is hereby granted, free of charge, to any person obtaining a copy
# of this software and associated documentation files (the "Software"), to deal
# in the Software without restriction, including without limitation the rights
# to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
# copies of the Software, and to permit persons to whom the Software is
# furnished to do so, subject to the following conditions:
#
# The above copyright notice and this permission notice shall be included in
# all copies or substantial portions of the Software.
#
# THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
# IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
# FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
# AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
# LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
# OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
# THE SOFTWARE.

# This script executes blockcheck.sh from _ZAPRET_DIR_INT directory
# NOTE: This script must ONLY be executed inside the container

# Check if we're inside the container
if [[ "$container" != "docker" ]]; then
    echo "ERROR: This script can ONLY be executed INSIDE the container"
    exit 126
fi

# Domains to check (space separated)
DOMAINS=${DOMAINS:-${DOMAINS_DEFAULT:-youtube.com}}
echo "\$DOMAINS=$DOMAINS"
export DOMAINS

# Output file
log_file="${_LOGS_DIR_INT}/blockcheck.log"

# Create blockcheck file for zapret watchdog (see entrypoint.sh for more info)
touch /blockcheck

cd $_ZAPRET_DIR_INT

# Stop zapret first
echo "Stopping zapret..." | tee -a "$_ZAPRET_LOG_FILE"
"$_ZAPRET_DIR_INT/init.d/sysv/zapret2" stop | tee -a "$_ZAPRET_LOG_FILE"

# Prints log file, starts zapret and removes /blockcheck file to restore watchdog
cleanup() {
    echo -e "\n\nLogs file: $log_file"

    # Start zapret back
    echo -e "\nStarting zapret back..." | tee -a "$_ZAPRET_LOG_FILE"
    "$_ZAPRET_DIR_INT/init.d/sysv/zapret2" start | tee -a "$_ZAPRET_LOG_FILE"

    # Restore zapret watchdog (see entrypoint.sh for more info)
    if [ -f "/blockcheck" ]; then rm /blockcheck; fi
}
trap cleanup INT TERM

# Run blockcheck.sh in BATCH mode
echo -e "\nStarting blockcheck2 in batch mode on domains: $DOMAINS"
BATCH=1 \
    DOMAINS="$DOMAINS" \
    CURL_CMD=1 \
    IPVS=4 \
    SKIP_DNSCHECK=1 \
    ENABLE_HTTP=0 \
    ENABLE_HTTPS_TLS12=0 \
    ENABLE_HTTPS_TLS13=1 \
    ENABLE_HTTP3=0 \
    REPEATS=3 \
    PARALLEL=1 \
    SCANLEVEL=standard \
    SECURE_DNS=0 \
    ./blockcheck2.sh | tee "$log_file"
