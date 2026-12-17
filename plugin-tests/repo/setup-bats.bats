#!/usr/bin/env bats
# bats file_tags=repo,setup-bats

load '../test_helper/common_setup'

setup() {
    FIXTURE_ROOT="${BATS_TEST_TMPDIR}/root"
    SCRIPT="${FIXTURE_ROOT}/.github/scripts/setup-bats.sh"
    mkdir -p "${FIXTURE_ROOT}/.github/scripts"
    cp "${REPO_ROOT}/.github/scripts/setup-bats.sh" "$SCRIPT"

    # The stub records each call, then creates the clone target or fails like a failed git clone.
    export GIT_STUB_LOG="${BATS_TEST_TMPDIR}/git.log"
    mkdir -p "${BATS_TEST_TMPDIR}/bin"
    cat > "${BATS_TEST_TMPDIR}/bin/git" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$GIT_STUB_LOG"
for target; do :; done
if [[ -n "${GIT_STUB_FAIL_TARGET:-}" && "$target" == *"/${GIT_STUB_FAIL_TARGET}" ]]; then
    echo "fatal: stub clone of ${target} failed" >&2
    exit 128
fi
mkdir -p "$target"
STUB
    chmod +x "${BATS_TEST_TMPDIR}/bin/git"
    export PATH="${BATS_TEST_TMPDIR}/bin:${PATH}"
}

# Asserts that setup-bats.sh succeeds and clones repository $1 at tag $2 into .bats/$1.
assert_clones_tag() {
    run "$SCRIPT"
    assert_success
    run cat "$GIT_STUB_LOG"
    assert_line --partial "--branch $2 https://github.com/bats-core/$1.git ${FIXTURE_ROOT}/.bats/$1"
}

# bats test_tags=clone
@test "clones bats-core v1.14.0 into .bats/bats-core" {
    assert_clones_tag bats-core v1.14.0
}

# bats test_tags=clone
@test "clones bats-support v0.3.0 into .bats/bats-support" {
    assert_clones_tag bats-support v0.3.0
}

# bats test_tags=clone
@test "clones bats-assert v2.2.4 into .bats/bats-assert" {
    assert_clones_tag bats-assert v2.2.4
}

# bats test_tags=reinstall
@test "existing .bats/ directory: removed before the clones" {
    mkdir -p "${FIXTURE_ROOT}/.bats"
    printf 'stale\n' > "${FIXTURE_ROOT}/.bats/stale-file"
    run "$SCRIPT"
    assert_success
    refute [ -e "${FIXTURE_ROOT}/.bats/stale-file" ]
    assert [ -d "${FIXTURE_ROOT}/.bats/bats-core" ]
    assert [ -d "${FIXTURE_ROOT}/.bats/bats-support" ]
    assert [ -d "${FIXTURE_ROOT}/.bats/bats-assert" ]
}

# bats test_tags=failure
@test "failing clone: exit with the git status and no later clone" {
    export GIT_STUB_FAIL_TARGET=bats-support
    run "$SCRIPT"
    assert_failure 128
    run cat "$GIT_STUB_LOG"
    refute_line --partial "bats-assert"
}

# bats test_tags=failure
@test "failing clone: git's error reaches the output" {
    export GIT_STUB_FAIL_TARGET=bats-support
    run "$SCRIPT"
    assert_failure 128
    assert_line "fatal: stub clone of ${FIXTURE_ROOT}/.bats/bats-support failed"
}
