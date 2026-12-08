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

# This script starts the container
# NOTE: This script must ONLY be executed OUTSIDE the container

# Load environment variables and perform basic check
source .env
if [ -z "$PORTS" ] ||
    [ -z "$TZ" ] ||
    [ -z "$LOGS_DIR" ] ||
    [ -z "$DNSCRYPT_CONFIG_FILE" ] ||
    [ -z "$SING_BOX_CONFIG_FILE" ] ||
    [ -z "$ZAPRET_CONFIG_FILE" ] ||
    [ -z "$USQUE_CONFIG_FILE" ] ||
    [ -z "$USQUE_PROXY_MODE" ] ||
    [ -z "$USQUE_PROXY_IP" ] ||
    [ -z "$USQUE_PROXY_PORT" ] ||
    [ -z "$DNSCRYPT_DIR" ] ||
    [ -z "$SING_BOX_DIR" ] ||
    [ -z "$ZAPRET_DIR" ] ||
    [ -z "$_CONFIGS_DIR_INT" ] ||
    [ -z "$_LOGS_DIR_INT" ]; then
    echo "ERROR: Some environment variables are empty / not specified"
    exit 1
fi

# Checks if config file doesn't exist and tries to copy .example config / downloaded config file. Note: existing
#  .example file will be prioritized
# Args:
#   1: Path to existing config file (in download asset) or empty to ignore it
#   2: Path to expected config file
check_copy_config_file() {
    local built_in_config="$1"
    local config_file="$2"

    if [ ! -f "$config_file" ] && [ ! -f "${config_file}.example" ] && [[ -z "$built_in_config" || ! -f "$built_in_config" ]]; then
        echo "ERROR: No config file $config_file or ${config_file}.example"
        exit 1
    elif [ ! -f "$config_file" ]; then
        if [ -f "${config_file}.example" ]; then
            echo "WARNING: File $config_file doesn't exist. Copying example one (${config_file}.example)"
            cp "${config_file}.example" "$config_file"
        else
            echo "WARNING: File $config_file doesn't exist. Copying $built_in_config"
            cp "$built_in_config" "$config_file"
        fi

    fi
}

# Specify nd argument to this script to not use -d when starting the container
if [ "$1" = "nd" ] || [ "$1" = "nodetach" ] || [ "$1" = "no-detach" ]; then _no_detach=true; fi

# Build port arguments
ports_arg="-p $(echo "$PORTS" | awk '{$1=$1};1' | sed -r 's/ +/ -p /g')"
echo "Ports: $ports_arg"

# Make sure container is stopped
echo "Stopping and removing old containers"
./stop.sh rm

# Convert volumes to absolute paths
dnscrypt_config_file_abs=$(readlink -f "$DNSCRYPT_CONFIG_FILE")
sing_box_config_file_abs=$(readlink -f "$SING_BOX_CONFIG_FILE")
zapret_config_file_abs=$(readlink -f "$ZAPRET_CONFIG_FILE")
usque_config_file_abs=$(readlink -f "$USQUE_CONFIG_FILE")
logs_dir_abs=$(readlink -f "$LOGS_DIR")

# Check config files and copy .example if not exists
check_copy_config_file "$DNSCRYPT_DIR/example-dnscrypt-proxy.toml" "$DNSCRYPT_CONFIG_FILE"
check_copy_config_file "" "$SING_BOX_CONFIG_FILE"
check_copy_config_file "$ZAPRET_DIR/config.default" "$ZAPRET_CONFIG_FILE"
if [ ! -f "$USQUE_CONFIG_FILE" ]; then echo "{}" >"$USQUE_CONFIG_FILE"; fi

# Start the container
run_type=()
if [ "$_no_detach" != true ]; then run_type+=("-d"); fi
echo -e "\nStarting container"
if ! docker run \
    --cap-add NET_RAW \
    --cap-add NET_ADMIN \
    $ports_arg \
    --env TZ=${TZ} \
    --env USQUE_PROXY_MODE="$USQUE_PROXY_MODE" \
    --env USQUE_PROXY_IP="$USQUE_PROXY_IP" \
    --env USQUE_PROXY_PORT="$USQUE_PROXY_PORT" \
    --volume "${dnscrypt_config_file_abs}:${_CONFIGS_DIR_INT}/dnscrypt-proxy.toml:ro" \
    --volume "${sing_box_config_file_abs}:${_CONFIGS_DIR_INT}/sing-box.json:ro" \
    --volume "${zapret_config_file_abs}:${_CONFIGS_DIR_INT}/zapret2.conf:ro" \
    --volume "${usque_config_file_abs}:${_CONFIGS_DIR_INT}/usque.json:rw" \
    --volume "${logs_dir_abs}:${_LOGS_DIR_INT}" \
    --name "zapret-sing-box-docker" \
    ${run_type[@]} "f33rni/zapret-sing-box-docker"; then
    echo -e "\nERROR: Unable to start container"
    exit 1
fi

# Wait for container to be ready
echo -e "\nWaiting for container to start..."
attempt=0
while true; do
    attempt=$((attempt + 1))
    if [ $attempt -ge 3 ]; then
        echo "ERROR: Timeout waiting for container to start! Please check errors / config / build files"
        exit 1
    fi
    sleep 1

    # Get container ID
    container_id=$(docker ps | grep zapret-sing-box-docker | tail -n1 | awk '{print $1}')
    if [ -z "$container_id" ]; then continue; fi

    # Check if it's running
    if [ "$(docker container inspect -f '{{.State.Status}}' $container_id)" != "running" ]; then continue; fi

    echo -e "\nContainer is ready! Check logs in logs/ directory for more info"
    exit 0
done
