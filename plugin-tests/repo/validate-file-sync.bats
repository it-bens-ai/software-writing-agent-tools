#!/usr/bin/env bats
# bats file_tags=repo,file-sync

load '../test_helper/common_setup'

SCRIPT="${REPO_ROOT}/.github/scripts/validate-file-sync.sh"

setup() {
    FIXTURE_ROOT="${BATS_TEST_TMPDIR}/root"
    mkdir -p "${FIXTURE_ROOT}/.github" "${FIXTURE_ROOT}/src" "${FIXTURE_ROOT}/dest"
    printf 'source content\n' > "${FIXTURE_ROOT}/src/a.md"
    printf 'source content\n' > "${FIXTURE_ROOT}/dest/a.md"
    printf '# comment\n\nsrc/a.md dest/a.md\n' > "${FIXTURE_ROOT}/.github/file-sync.manifest"
}

# bats test_tags=check,in-sync
@test "in-sync copy: exit 0 and ok" {
    run "$SCRIPT" --root "$FIXTURE_ROOT"
    assert_success
    assert_output "ok dest/a.md"
}

# bats test_tags=check,drift
@test "drifted copy: exit 1 and DRIFT" {
    printf 'edited\n' > "${FIXTURE_ROOT}/dest/a.md"
    run "$SCRIPT" --root "$FIXTURE_ROOT"
    assert_failure 1
    assert_output --partial "DRIFT dest/a.md differs from src/a.md"
}

# bats test_tags=check,missing
@test "missing copy: exit 1 and MISSING" {
    rm "${FIXTURE_ROOT}/dest/a.md"
    run "$SCRIPT" --root "$FIXTURE_ROOT"
    assert_failure 1
    assert_output --partial "MISSING dest/a.md"
}

# bats test_tags=fix,drift
@test "--fix repairs a drifted copy" {
    printf 'edited\n' > "${FIXTURE_ROOT}/dest/a.md"
    run "$SCRIPT" --fix --root "$FIXTURE_ROOT"
    assert_success
    assert_output "fixed dest/a.md"
    cmp "${FIXTURE_ROOT}/src/a.md" "${FIXTURE_ROOT}/dest/a.md"
}

# bats test_tags=fix,missing
@test "--fix recreates a missing copy and its parent directory" {
    rm -r "${FIXTURE_ROOT}/dest"
    run "$SCRIPT" --fix --root "$FIXTURE_ROOT"
    assert_success
    assert_output "fixed dest/a.md"
    cmp "${FIXTURE_ROOT}/src/a.md" "${FIXTURE_ROOT}/dest/a.md"
}

# bats test_tags=fix,in-sync
@test "--fix on an in-sync copy prints nothing" {
    run "$SCRIPT" --fix --root "$FIXTURE_ROOT"
    assert_success
    assert_output ""
}

# bats test_tags=check,not-file
@test "copy path is a directory: exit 1 and NOT_FILE" {
    rm "${FIXTURE_ROOT}/dest/a.md"
    mkdir "${FIXTURE_ROOT}/dest/a.md"
    run "$SCRIPT" --root "$FIXTURE_ROOT"
    assert_failure 1
    assert_output "NOT_FILE dest/a.md is not a regular file; remove it, then run --fix"
}

# bats test_tags=fix,not-file
@test "--fix with a directory at the copy path: exit 1 and the directory is left alone" {
    rm "${FIXTURE_ROOT}/dest/a.md"
    mkdir "${FIXTURE_ROOT}/dest/a.md"
    run "$SCRIPT" --fix --root "$FIXTURE_ROOT"
    assert_failure 1
    assert_output "error: cannot fix dest/a.md: not a regular file; remove it, then rerun --fix"
    assert [ -d "${FIXTURE_ROOT}/dest/a.md" ]
    refute [ -e "${FIXTURE_ROOT}/dest/a.md/a.md" ]
}

# bats test_tags=check,drift
@test "drift in several pairs: every pair is reported, then exit 1" {
    printf 'source b\n' > "${FIXTURE_ROOT}/src/b.md"
    printf 'src/b.md dest/b.md\n' >> "${FIXTURE_ROOT}/.github/file-sync.manifest"
    printf 'edited\n' > "${FIXTURE_ROOT}/dest/a.md"
    printf 'edited\n' > "${FIXTURE_ROOT}/dest/b.md"
    run "$SCRIPT" --root "$FIXTURE_ROOT"
    assert_failure 1
    assert_line "DRIFT dest/a.md differs from src/a.md"
    assert_line "DRIFT dest/b.md differs from src/b.md"
}

# bats test_tags=check,manifest
@test "last manifest line without a trailing newline is read" {
    printf 'src/a.md dest/a.md' > "${FIXTURE_ROOT}/.github/file-sync.manifest"
    printf 'edited\n' > "${FIXTURE_ROOT}/dest/a.md"
    run "$SCRIPT" --root "$FIXTURE_ROOT"
    assert_failure 1
    assert_output "DRIFT dest/a.md differs from src/a.md"
}

# bats test_tags=fix,manifest
@test "--fix with a CRLF manifest writes the copy without a CR in its name" {
    printf 'src/a.md dest/a.md\r\n' > "${FIXTURE_ROOT}/.github/file-sync.manifest"
    rm "${FIXTURE_ROOT}/dest/a.md"
    run "$SCRIPT" --fix --root "$FIXTURE_ROOT"
    assert_success
    assert_output "fixed dest/a.md"
    run cmp "${FIXTURE_ROOT}/src/a.md" "${FIXTURE_ROOT}/dest/a.md"
    assert_success
}

# bats test_tags=check,manifest
@test "indented comment line in the manifest is skipped" {
    printf '  # note\n\t# src/b.md dest/b.md\nsrc/a.md dest/a.md\n' > "${FIXTURE_ROOT}/.github/file-sync.manifest"
    run "$SCRIPT" --root "$FIXTURE_ROOT"
    assert_success
    assert_output "ok dest/a.md"
}

# bats test_tags=check,manifest
@test "whitespace-only line in the manifest is skipped" {
    printf 'src/a.md dest/a.md\n \t \n' > "${FIXTURE_ROOT}/.github/file-sync.manifest"
    run "$SCRIPT" --root "$FIXTURE_ROOT"
    assert_success
    assert_output "ok dest/a.md"
}

# bats test_tags=check,root
@test "no --root inside a git repository: the repository root is used" {
    git -C "$FIXTURE_ROOT" init -q
    cd "${FIXTURE_ROOT}/src"
    run "$SCRIPT"
    assert_success
    assert_output "ok dest/a.md"
}

# bats test_tags=input,root
@test "no --root outside a git repository: exit 2" {
    export GIT_CEILING_DIRECTORIES="$BATS_TEST_TMPDIR"
    cd "$FIXTURE_ROOT"
    run "$SCRIPT"
    assert_failure 2
    assert_line "error: cannot determine repo root with git rev-parse --show-toplevel"
}

# bats test_tags=input,source
@test "missing source: exit 2 naming the line" {
    rm "${FIXTURE_ROOT}/src/a.md"
    run "$SCRIPT" --root "$FIXTURE_ROOT"
    assert_failure 2
    assert_output --partial "file-sync.manifest:3"
    assert_output --partial "source not found: src/a.md"
}

# bats test_tags=input,manifest
@test "malformed line: exit 2 naming the line" {
    printf 'src/a.md\n' >> "${FIXTURE_ROOT}/.github/file-sync.manifest"
    run "$SCRIPT" --root "$FIXTURE_ROOT"
    assert_failure 2
    assert_output --partial "file-sync.manifest:4"
}

# bats test_tags=input,manifest
@test "manifest line with three fields: exit 2 naming the line" {
    printf 'src/a.md dest/a.md extra\n' >> "${FIXTURE_ROOT}/.github/file-sync.manifest"
    run "$SCRIPT" --root "$FIXTURE_ROOT"
    assert_failure 2
    assert_line "error: ${FIXTURE_ROOT}/.github/file-sync.manifest:4: expected '<source> <copy>', got: src/a.md dest/a.md extra"
}

# bats test_tags=input,manifest
@test "missing manifest: exit 2" {
    rm "${FIXTURE_ROOT}/.github/file-sync.manifest"
    run "$SCRIPT" --root "$FIXTURE_ROOT"
    assert_failure 2
    assert_output --partial "manifest not found"
}

# bats test_tags=input,argument
@test "unknown argument: exit 2 with usage" {
    run "$SCRIPT" --bogus --root "$FIXTURE_ROOT"
    assert_failure 2
    assert_output --partial "unknown argument: --bogus"
    assert_output --partial "Usage:"
}

# bats test_tags=input,argument
@test "empty --root: exit 2" {
    run "$SCRIPT" --root ""
    assert_failure 2
    assert_line "error: --root requires a non-empty directory"
}

# bats test_tags=input,argument
@test "--root with no value: exit 2" {
    run "$SCRIPT" --root
    assert_failure 2
    assert_line "error: --root requires a directory"
}

# bats test_tags=input,argument
@test "--root naming a non-directory: exit 2" {
    run "$SCRIPT" --root "${FIXTURE_ROOT}/src/a.md"
    assert_failure 2
    assert_output "error: --root is not a directory: ${FIXTURE_ROOT}/src/a.md"
}
