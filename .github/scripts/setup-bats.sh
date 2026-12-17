#!/bin/bash
# Setup BATS (Bash Automated Testing System) for shell script testing
# ===================================================================
# Installs BATS and helper libraries to .bats/ directory.
# Run this once before running tests locally.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(dirname "$(dirname "$SCRIPT_DIR")")"
BATS_DIR="${REPO_ROOT}/.bats"

BATS_VERSION="1.14.0"
BATS_SUPPORT_VERSION="0.3.0"
BATS_ASSERT_VERSION="2.2.4"

echo "Installing BATS testing framework..."

if [[ -d "$BATS_DIR" ]]; then
    echo "Removing existing .bats/ directory..."
    rm -rf "$BATS_DIR"
fi

mkdir -p "$BATS_DIR"

# Clones bats-core/<repo> at tag v<version> into .bats/<repo>.
# Globals:
#   BATS_DIR
# Arguments:
#   Repository name under github.com/bats-core.
#   Version without the leading v.
# Outputs:
#   A progress line on stdout; git's warnings and errors on stderr.
clone_tag() {
    echo "Cloning $1 v$2..."
    git -c advice.detachedHead=false clone --quiet --depth 1 --branch "v$2" \
        "https://github.com/bats-core/$1.git" \
        "${BATS_DIR}/$1"
}

clone_tag bats-core "$BATS_VERSION"
clone_tag bats-support "$BATS_SUPPORT_VERSION"
clone_tag bats-assert "$BATS_ASSERT_VERSION"

echo ""
echo "BATS installed successfully to ${BATS_DIR}/"
echo ""
echo "Run all tests with:"
echo "  ${BATS_DIR}/bats-core/bin/bats -r plugin-tests/"
echo ""
echo "Or run specific plugin tests:"
echo "  ${BATS_DIR}/bats-core/bin/bats plugin-tests/software-writer/*.bats"
