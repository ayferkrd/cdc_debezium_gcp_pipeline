#!/usr/bin/env bash
set -e

export QUARKUS_HTTP_HOST=0.0.0.0
export QUARKUS_HTTP_PORT="${PORT:-8080}"

exec /debezium/run.sh