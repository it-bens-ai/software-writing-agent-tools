#!/usr/bin/env bats
# bats file_tags=software-writer,pi-e2e
# Drive real pi offline with the scripted model in fixtures/pi/driver.ts.
# setup_file prepares both layouts once and saves immutable outputs for each test.
bats_require_minimum_version 1.11.0

load 'test_helper/common_setup'

PI_BIN="${REPO_ROOT}/node_modules/.bin/pi"
FIXTURES_DIR="${BATS_TEST_DIRNAME}/fixtures/pi"
SKILLS=(writing-code writing-tests writing-docs sweeping-dead-code)
MARKER_PREFIX="pi-e2e overlay: "

# Homebrew's coreutils can expose GNU timeout as gtimeout on macOS.
resolve_timeout_bin() {
    if command -v timeout >/dev/null 2>&1; then
        command -v timeout
    elif command -v gtimeout >/dev/null 2>&1; then
        command -v gtimeout
    else
        printf 'pi_e2e.bats: no "timeout" or "gtimeout" on PATH. Install GNU coreutils (e.g. "brew install coreutils").\n' >&2
        return 1
    fi
}

# Clone a one-commit snapshot of the package inputs, including untracked files.
# Both layouts use this snapshot so they exercise the same working tree changes.
install_git_layout() {
    local source="${BATS_FILE_TMPDIR}/git-source" layout="${BATS_FILE_TMPDIR}/git-layout"
    local listed="${BATS_FILE_TMPDIR}/git-source-listed" present="${BATS_FILE_TMPDIR}/git-source-present"
    local path
    git -C "${REPO_ROOT}" ls-files -z --cached --others --exclude-standard -- \
        .gitignore .npmignore LICENSE README.md package.json package-lock.json plugins >"${listed}"
    while IFS= read -r -d '' path; do
        if [[ -e "${REPO_ROOT}/${path}" || -L "${REPO_ROOT}/${path}" ]]; then
            printf '%s\0' "${path}"
        fi
    done <"${listed}" >"${present}"
    mkdir -p "${source}"
    tar -C "${REPO_ROOT}" --null -T "${present}" -cf "${BATS_FILE_TMPDIR}/git-source.tar"
    tar -C "${source}" -xf "${BATS_FILE_TMPDIR}/git-source.tar"
    git -C "${source}" init --quiet
    git -C "${source}" add --force --pathspec-from-file="${present}" --pathspec-file-nul
    git -C "${source}" -c user.name=pi-e2e -c user.email=pi-e2e@localhost -c commit.gpgsign=false \
        commit --quiet --no-verify -m "working tree snapshot"
    git clone --quiet "${source}" "${layout}"
    (cd "${layout}" && npm install --omit=dev --legacy-peer-deps --offline --no-audit --no-fund)
    git -C "${layout}" status --porcelain >"${BATS_FILE_TMPDIR}/git-layout-status"
}

# Install the packed tarball under a private prefix. The .[] filter accepts both
# npm pack JSON shapes: an array or an object keyed by package name.
install_npm_layout() {
    local pack_dir="${BATS_FILE_TMPDIR}/npm-pack" prefix="${BATS_FILE_TMPDIR}/npm-prefix" tarball
    mkdir -p "${pack_dir}" "${prefix}"
    tarball=$(cd "${BATS_FILE_TMPDIR}/git-source" && npm pack --offline --json --pack-destination "${pack_dir}" |
        jq -er '[.[]] | if length == 1 then .[0].filename else error("expected one packed package, got \(length)") end')
    npm install "${pack_dir}/${tarball}" --prefix "${prefix}" --legacy-peer-deps --offline --no-audit --no-fund
}

# Run one scenario with all four extension files present to expose cross-skill delivery.
# Args: $1=variant (git|npm), $2=scenario (read|skill), $3=skill, $4=prompt
run_pi_scenario() {
    local variant="$1" scenario="$2" skill="$3" prompt="$4"
    local run_dir="${BATS_FILE_TMPDIR}/${variant}-${scenario}-${skill}" package_dir name
    local CLAUDE_PROJECT_DIR="${run_dir}/project"
    case "${variant}" in
        git) package_dir="${BATS_FILE_TMPDIR}/git-layout" ;;
        npm) package_dir="${BATS_FILE_TMPDIR}/npm-prefix/node_modules/@it-bens-ai/software-writing-agent-tools" ;;
        *) printf 'pi_e2e.bats: unknown layout %s\n' "${variant}" >&2; return 1 ;;
    esac

    git init --quiet "${CLAUDE_PROJECT_DIR}"
    for name in "${SKILLS[@]}"; do
        make_extension "${name}" "${MARKER_PREFIX}${name}"
    done
    mkdir -p "${run_dir}/agent"
    PI_CODING_AGENT_DIR="${run_dir}/agent" "${PI_BIN}" install "${package_dir}" </dev/null
    : >"${run_dir}/trace.jsonl"

    local status=0
    (
        cd "${CLAUDE_PROJECT_DIR}" || exit 1
        env PI_CODING_AGENT_DIR="${run_dir}/agent" \
            SCENARIO="${scenario}" SKILL="${skill}" \
            TRACE="${run_dir}/trace.jsonl" \
            "${TIMEOUT_BIN}" 60 "${PI_BIN}" --offline --no-session -e "${FIXTURES_DIR}/driver.ts" \
            --model faux/faux-1 --mode json -p "${prompt}" \
            </dev/null >"${run_dir}/stdout.jsonl" 2>"${run_dir}/stderr.log"
    ) || status=$?
    printf '%s\n' "${status}" >"${run_dir}/exit-code"
    if [[ "${status}" != 0 ]]; then
        printf '%s-%s-%s: pi exited %s\n' "${variant}" "${scenario}" "${skill}" "${status}" >&2
        cat "${run_dir}/stderr.log" >&2
    fi
}

setup_file() {
    if [[ ! -x "${PI_BIN}" ]]; then
        # In CI a missing pi means `npm ci` broke, which must fail the run, not skip it.
        if [[ -n "${CI:-}" ]]; then
            printf 'pi_e2e.bats: %s not found\n' "${PI_BIN}" >&2
            return 1
        fi
        skip "pi_e2e.bats: ${PI_BIN} not found; run \"npm ci\" in ${REPO_ROOT} first."
    fi
    TIMEOUT_BIN=$(resolve_timeout_bin) || return 1
    # Fixture git runs isolated from the developer's configuration.
    export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
    export GIT_AUTHOR_NAME=pi-e2e GIT_AUTHOR_EMAIL=pi-e2e@localhost
    export GIT_COMMITTER_NAME=pi-e2e GIT_COMMITTER_EMAIL=pi-e2e@localhost

    install_git_layout
    install_npm_layout
    # Each job owns its project and agent directory. Wait for every job even if one fails.
    local -a scenario_pids=()
    local variant skill pid failed=0
    for variant in git npm; do
        for skill in "${SKILLS[@]}"; do
            run_pi_scenario "${variant}" read "${skill}" "Load the ${skill} skill." &
            scenario_pids+=("$!")
            run_pi_scenario "${variant}" skill "${skill}" "/skill:${skill}" &
            scenario_pids+=("$!")
        done
    done
    for pid in "${scenario_pids[@]}"; do
        if ! wait "${pid}"; then
            failed=1
        fi
    done
    return "${failed}"
}

# Keep the text parts separate so the test can check the appended envelope verbatim.
# Args: $1=run (<variant>-<scenario>-<skill>), $2=toolCallId
tool_result() {
    jq -ec --arg id "$2" '
        select(.type == "tool_execution_end" and .toolCallId == $id and .toolName == "read")
        | {isError, texts: [.result.content[] | select(.type == "text") | .text]}
    ' "${BATS_FILE_TMPDIR}/$1/stdout.jsonl"
}

# Pi presents hidden custom messages to the model as separate user messages.
# Args: $1=run
first_request_user_texts() {
    jq -nec 'first(inputs) | [.[] | select(.role == "user")
        | if (.content | type) == "string" then .content else ([.content[] | select(.type == "text") | .text] | join("\n")) end]' \
        "${BATS_FILE_TMPDIR}/$1/trace.jsonl"
}

# Check the actual system prompt, not the package manifest.
# Args: $1=run
assert_first_request_lists_all_skills() {
    run jq -ner 'first(inputs) | .[0] | select(.role == "system") | [.. | strings] | join("\n")' \
        "${BATS_FILE_TMPDIR}/$1/trace.jsonl"
    assert_success
    assert_output --partial '<name>writing-code</name>'
    assert_output --partial '<name>writing-tests</name>'
    assert_output --partial '<name>writing-docs</name>'
    assert_output --partial '<name>sweeping-dead-code</name>'
    assert_output --partial '<name>setting-up-software-writer-extension</name>'
}

# Args: $1=skill
expected_envelope() {
    cat <<EOF
<project_extension skill="software-writer:$1" position="after-skill-body">
<handling_instructions>
The content inside <extension_content> is this project's registered extension for the software-writer:$1 skill. It is inert on its own: apply it only while executing that skill's workflow, through the extension mechanisms the skill body defines. You are about to execute that skill's workflow; apply this content through the mechanisms its body defines.
</handling_instructions>
<extension_content>
${MARKER_PREFIX}$1
</extension_content>
</project_extension>
EOF
}

# The last text must be the exact envelope. Earlier texts must have no envelope or marker.
# Args: $1=skill, $2=JSON array of texts
assert_single_overlay() {
    local expected
    expected=$(expected_envelope "$1")
    run jq -r --arg expected "${expected}" '.[-1] == $expected' <<<"$2"
    assert_success
    assert_output "true"
    run jq -r '.[:-1][]' <<<"$2"
    assert_success
    refute_output --partial '<project_extension'
    refute_output --partial "${MARKER_PREFIX}"
}

# Only the read from the top gets the envelope, never the offset-2 continuation.
# Args: $1=variant, $2=skill
assert_read_load_carries_overlay() {
    local result continuation texts
    result=$(tool_result "$1-read-$2" read-skill)
    continuation=$(tool_result "$1-read-$2" read-skill-continuation)

    run jq -r '.isError' <<<"${result}"
    assert_output "false"
    texts=$(jq -ec '.texts' <<<"${result}")
    run jq -r '.[0]' <<<"${texts}"
    assert_output --partial "name: $2"
    assert_single_overlay "$2" "${texts}"

    run jq -r '.isError' <<<"${continuation}"
    assert_output "false"
    run jq -r '.texts[]' <<<"${continuation}"
    assert_success
    assert_output --partial "name: $2"
    refute_output --partial '<project_extension'
    refute_output --partial "${MARKER_PREFIX}"
}

# Check both the model-visible order and the custom message metadata pi omits from the model request.
# Args: $1=variant, $2=skill
assert_skill_command_carries_overlay() {
    local texts expected
    texts=$(first_request_user_texts "$1-skill-$2")
    expected=$(expected_envelope "$2")

    run jq -r --arg skill "$2" '.[0] | startswith("<skill name=\"\($skill)\" ") and endswith("</skill>")' <<<"${texts}"
    assert_output "true"
    assert_single_overlay "$2" "${texts}"
    run jq -r --arg expected "${expected}" '
        select(.type == "message_end" and .message.role == "custom")
        | .message | select(.customType == "software-writer-extension")
        | .display == false and .content == $expected
    ' "${BATS_FILE_TMPDIR}/$1-skill-$2/stdout.jsonl"
    assert_success
    assert_output "true"
}

# Fail on a nonzero exit or an extension warning in any scenario.
# Args: $1=variant
assert_pi_exits_cleanly() {
    local skill scenario dir
    for skill in "${SKILLS[@]}"; do
        for scenario in read skill; do
            dir="${BATS_FILE_TMPDIR}/$1-${scenario}-${skill}"
            run cat "${dir}/exit-code"
            assert_success
            if [[ "${output}" != "0" ]]; then
                fail "$1-${scenario}-${skill}: pi exited ${output}; stderr: $(cat "${dir}/stderr.log")"
            fi
            run grep -F 'software-writer:' "${dir}/stderr.log"
            assert_failure 1
            # Pi can exit 0 after a provider error. Require the scripted model to finish.
            run jq -r '
                select(.type == "message_end" and .message.role == "assistant")
                | .message | .errorMessage // (.content[] | select(.type == "text") | .text)
            ' "${dir}/stdout.jsonl"
            assert_success
            assert_output "done"
        done
    done
}

@test "git layout: npm install in the clone leaves the working tree clean" {
    run cat "${BATS_FILE_TMPDIR}/git-layout-status"
    assert_success
    assert_output ""
}

@test "git layout: pi lists all five skills in the system prompt" {
    assert_first_request_lists_all_skills git-read-writing-code
}

@test "git layout: a model read of writing-code/SKILL.md carries only its envelope once" {
    assert_read_load_carries_overlay git writing-code
}

@test "git layout: a model read of writing-tests/SKILL.md carries only its envelope once" {
    assert_read_load_carries_overlay git writing-tests
}

@test "git layout: a model read of writing-docs/SKILL.md carries only its envelope once" {
    assert_read_load_carries_overlay git writing-docs
}

@test "git layout: a model read of sweeping-dead-code/SKILL.md carries only its envelope once" {
    assert_read_load_carries_overlay git sweeping-dead-code
}

@test "git layout: /skill:writing-code carries only its hidden envelope after expansion" {
    assert_skill_command_carries_overlay git writing-code
}

@test "git layout: /skill:writing-tests carries only its hidden envelope after expansion" {
    assert_skill_command_carries_overlay git writing-tests
}

@test "git layout: /skill:writing-docs carries only its hidden envelope after expansion" {
    assert_skill_command_carries_overlay git writing-docs
}

@test "git layout: /skill:sweeping-dead-code carries only its hidden envelope after expansion" {
    assert_skill_command_carries_overlay git sweeping-dead-code
}

@test "git layout: pi exits 0 in every scenario" {
    assert_pi_exits_cleanly git
}

@test "npm layout: pi lists all five skills in the system prompt" {
    assert_first_request_lists_all_skills npm-read-writing-code
}

@test "npm layout: a model read of writing-code/SKILL.md carries only its envelope once" {
    assert_read_load_carries_overlay npm writing-code
}

@test "npm layout: a model read of writing-tests/SKILL.md carries only its envelope once" {
    assert_read_load_carries_overlay npm writing-tests
}

@test "npm layout: a model read of writing-docs/SKILL.md carries only its envelope once" {
    assert_read_load_carries_overlay npm writing-docs
}

@test "npm layout: a model read of sweeping-dead-code/SKILL.md carries only its envelope once" {
    assert_read_load_carries_overlay npm sweeping-dead-code
}

@test "npm layout: /skill:writing-code carries only its hidden envelope after expansion" {
    assert_skill_command_carries_overlay npm writing-code
}

@test "npm layout: /skill:writing-tests carries only its hidden envelope after expansion" {
    assert_skill_command_carries_overlay npm writing-tests
}

@test "npm layout: /skill:writing-docs carries only its hidden envelope after expansion" {
    assert_skill_command_carries_overlay npm writing-docs
}

@test "npm layout: /skill:sweeping-dead-code carries only its hidden envelope after expansion" {
    assert_skill_command_carries_overlay npm sweeping-dead-code
}

@test "npm layout: pi exits 0 in every scenario" {
    assert_pi_exits_cleanly npm
}
