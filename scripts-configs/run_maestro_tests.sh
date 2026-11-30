#!/usr/bin/env bash
set -o errexit
set -o nounset
set -o pipefail

# Runs the Maestro flows in maestro/flows against the OneLogin simulator build.
#
# Requires maestro-runner on the path and a simulator build of the app. See maestro/README.md.
# It does not build the app: it reuses the products from `fastlane buildForTesting`
# (the same build_products.zip the CI unit and snapshot test jobs use).
#
# Usage (from the repo root): ./scripts-configs/run_maestro_tests.sh [path/to/OneLogin.app]
#
# Environment:
#   APP_PATH       Path to OneLogin.app (alternative to the argument). Defaults to the first
#                  OneLogin.app found under fastlane/test_output.
#   TEST_DEVICE    Simulator as "Name (iOS version)". Default: "iPhone 17 (26.5)", as in the Fastfile.
#   MAESTRO_VIDEO  always, on-failure or never. Default: always.

cd "$(dirname "${BASH_SOURCE[0]}")/.."

TEST_DEVICE="${TEST_DEVICE:-iPhone 17 (26.5)}"
REPORT_DIR="fastlane/test_output/maestro"
FLOWS_DIR="maestro/flows"

MAESTRO_VIDEO="${MAESTRO_VIDEO:-always}"
export MAESTRO_VIDEO
export MAESTRO_RUNNER_NO_TELEMETRY=1

# Prefer the official installer's location: it ships the iOS drivers next to the binary.
if [[ -x "${HOME}/.maestro-runner/bin/maestro-runner" ]]; then
  PATH="${HOME}/.maestro-runner/bin:${PATH}"
fi

if ! command -v maestro-runner > /dev/null 2>&1; then
  cat >&2 << 'EOF'
maestro-runner was not found on the path. Install it with:
  curl -fsSL https://open.devicelab.dev/install/maestro-runner | bash -s -- --version 1.1.31
See maestro/README.md.
EOF
  exit 1
fi

# Locate the app.
APP_PATH="${1:-${APP_PATH:-}}"
if [[ -z "${APP_PATH}" ]]; then
  APP_PATH="$(find fastlane/test_output -type d -name 'OneLogin.app' -path '*iphonesimulator*' -print -quit 2> /dev/null || true)"
fi
if [[ -z "${APP_PATH}" || ! -d "${APP_PATH}" ]]; then
  cat >&2 << 'EOF'
OneLogin.app was not found. Either build it:
  bundle exec fastlane buildForTesting scheme:"OneLoginBuild" configuration:"Debug"
or download build_products.zip from a pull request run, then unzip it into fastlane/test_output:
  unzip -q fastlane/test_output/build_products.zip -d fastlane/test_output
You can also pass the path to OneLogin.app as an argument (or APP_PATH). See maestro/README.md.
EOF
  exit 1
fi
echo "Using app: ${APP_PATH}"

# Find and boot the simulator.
DEVICE_NAME="${TEST_DEVICE%% (*}"
DEVICE_VERSION="${TEST_DEVICE##* (}"
DEVICE_VERSION="${DEVICE_VERSION%)}"
UDID="$(xcrun simctl list devices available | awk -v ver="${DEVICE_VERSION}" -v name="${DEVICE_NAME}" '
  /^-- / { in_section = ($0 == "-- iOS " ver " --"); next }
  in_section && index($0, "    " name " (") == 1 {
    match($0, /\([0-9A-F]+-[0-9A-F-]+\)/)
    print substr($0, RSTART + 1, RLENGTH - 2)
    exit
  }')"
if [[ -z "${UDID}" ]]; then
  echo "No available simulator matches TEST_DEVICE='${TEST_DEVICE}'. See: xcrun simctl list devices available" >&2
  exit 1
fi
echo "Using simulator ${TEST_DEVICE} (${UDID})"
xcrun simctl boot "${UDID}" 2> /dev/null || true
xcrun simctl bootstatus "${UDID}" -b > /dev/null

echo "Running Maestro flows..."
maestro-runner \
  --platform ios \
  --device "${UDID}" \
  --app-file "${APP_PATH}" \
  test \
  --output "${REPORT_DIR}" \
  --flatten \
  "${FLOWS_DIR}"
