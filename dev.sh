#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"
exec flutter run -d chrome --web-port=8081 --dart-define=ENVIRONMENT=dev "$@"
