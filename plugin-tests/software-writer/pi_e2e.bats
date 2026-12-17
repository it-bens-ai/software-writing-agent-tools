#!/usr/bin/env bats
# bats file_tags=software-writer,pi-e2e
# Drive real pi offline with the scripted model in fixtures/pi/driver.ts.
# setup_file prepares both layouts once and saves immutable outputs for each test.
# npm skips ~/.npmrc but installs --offline from the developer's ~/.npm cache.
bats_require_minimum_version 1.11.0

load 'test_helper/common_setup'

PI_BIN="${REPO_ROOT}/node_modules/.bin/pi"
FIXTURES_DIR="${BATS_TEST_DIRNAME}/fixtures/pi"
SKILLS=(writing-code writing-tests writing-docs sweeping-dead-code)
MARKER_PREFIX="pi-e2e extension: "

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

with_timeout() {
    local status
    "${TIMEOUT_BIN}" 60 "$@" || {
        status=$?
        if [[ "${status}" == 124 ]]; then
            printf 'pi_e2e.bats: timed out after 60s: %s\n' "$*" >&2
        fi
        return "${status}"
    }
}

# Clone a one-commit snapshot of the package inputs, including untracked files.
# Both layouts use this snapshot so they exercise the same working tree changes.
install_git_layout() {
    local source="${BATS_FILE_TMPDIR}/git-source" layout="${BATS_FILE_TMPDIR}/git-layout"
    local listed="${BATS_FILE_TMPDIR}/git-source-listed" present="${BATS_FILE_TMPDIR}/git-source-present"
    local path
    with_timeout git -C "${REPO_ROOT}" ls-files -z --cached --others --exclude-standard -- \
        .gitignore .npmignore LICENSE README.md package.json package-lock.json plugins >"${listed}"
    while IFS= read -r -d '' path; do
        if [[ -e "${REPO_ROOT}/${path}" || -L "${REPO_ROOT}/${path}" ]]; then
            printf '%s\0' "${path}"
        fi
    done <"${listed}" >"${present}"
    mkdir -p "${source}"
    tar -C "${REPO_ROOT}" --null -T "${present}" -cf "${BATS_FILE_TMPDIR}/git-source.tar"
    tar -C "${source}" -xf "${BATS_FILE_TMPDIR}/git-source.tar"
    with_timeout git -C "${source}" init --quiet
    with_timeout git -C "${source}" add --force --pathspec-from-file="${present}" --pathspec-file-nul
    with_timeout git -C "${source}" -c user.name=pi-e2e -c user.email=pi-e2e@localhost -c commit.gpgsign=false \
        commit --quiet --no-verify -m "working tree snapshot"
    with_timeout git clone --quiet "${source}" "${layout}"
    (cd "${layout}" && npm_config_userconfig=/dev/null with_timeout npm install --omit=dev --legacy-peer-deps --offline --no-audit --no-fund)
    with_timeout git -C "${layout}" status --porcelain >"${BATS_FILE_TMPDIR}/git-layout-status"
}

# Install the packed tarball under a private prefix. The .[] filter accepts both
# npm pack JSON shapes: an array or an object keyed by package name.
install_npm_layout() {
    local pack_dir="${BATS_FILE_TMPDIR}/npm-pack" prefix="${BATS_FILE_TMPDIR}/npm-prefix" packed tarball
    mkdir -p "${pack_dir}" "${prefix}"
    packed=$(cd "${BATS_FILE_TMPDIR}/git-source" && npm_config_userconfig=/dev/null with_timeout npm pack --offline --json --pack-destination "${pack_dir}")
    tarball=$(jq -er '[.[]] | if length == 1 then .[0].filename else error("expected one packed package, got \(length)") end' <<<"${packed}")
    npm_config_userconfig=/dev/null with_timeout npm install "${pack_dir}/${tarball}" --prefix "${prefix}" --legacy-peer-deps --offline --no-audit --no-fund
}

# Run one scenario with all four extension files present to expose cross-skill delivery.
# The directory form replaces the extension file of $3 with a directory pi cannot read.
# Args: $1=variant (git|npm), $2=scenario (read|skill), $3=skill, $4=prompt, $5=extension form (file|directory)
run_pi_scenario() {
    local variant="$1" scenario="$2" skill="$3" prompt="$4" extension_form="$5"
    local run_dir package_dir name
    case "${extension_form}" in
        file) run_dir="${BATS_FILE_TMPDIR}/${variant}-${scenario}-${skill}" ;;
        directory) run_dir="${BATS_FILE_TMPDIR}/${variant}-${scenario}-${skill}-directory-extension" ;;
        *) printf 'pi_e2e.bats: unknown extension form %s\n' "${extension_form}" >&2; return 1 ;;
    esac
    local CLAUDE_PROJECT_DIR="${run_dir}/project"
    case "${variant}" in
        git) package_dir="${BATS_FILE_TMPDIR}/git-layout" ;;
        npm) package_dir="${BATS_FILE_TMPDIR}/npm-prefix/node_modules/@it-bens-ai/software-writing-agent-tools" ;;
        *) printf 'pi_e2e.bats: unknown layout %s\n' "${variant}" >&2; return 1 ;;
    esac

    with_timeout git init --quiet "${CLAUDE_PROJECT_DIR}"
    for name in "${SKILLS[@]}"; do
        make_extension "${name}" "${MARKER_PREFIX}${name}"
    done
    if [[ "${extension_form}" == directory ]]; then
        rm "${CLAUDE_PROJECT_DIR}/.claude/extensions/software-writer/${skill}.md"
        mkdir "${CLAUDE_PROJECT_DIR}/.claude/extensions/software-writer/${skill}.md"
    fi
    # Pi also discovers user skills under HOME/.agents/skills.
    export HOME="${run_dir}/home" PI_CODING_AGENT_DIR="${run_dir}/agent"
    mkdir -p "${HOME}" "${PI_CODING_AGENT_DIR}"
    with_timeout "${PI_BIN}" install "${package_dir}" </dev/null
    : >"${run_dir}/trace.jsonl"

    local status=0
    (
        cd "${CLAUDE_PROJECT_DIR}" || exit 1
        SCENARIO="${scenario}" SKILL="${skill}" TRACE="${run_dir}/trace.jsonl" \
            with_timeout "${PI_BIN}" --offline --no-session -e "${FIXTURES_DIR}/driver.ts" \
            --model faux/faux-1 --mode json -p "${prompt}" \
            </dev/null >"${run_dir}/stdout.jsonl" 2>"${run_dir}/stderr.log"
    ) || status=$?
    printf '%s\n' "${status}" >"${run_dir}/exit-code"
    if [[ "${status}" != 0 ]]; then
        printf '%s: pi exited %s\n' "${run_dir##*/}" "${status}" >&2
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
            run_pi_scenario "${variant}" read "${skill}" "Load the ${skill} skill." file &
            scenario_pids+=("$!")
            run_pi_scenario "${variant}" skill "${skill}" "/skill:${skill}" file &
            scenario_pids+=("$!")
        done
    done
    run_pi_scenario git skill writing-code "/skill:writing-code" directory &
    scenario_pids+=("$!")
    for pid in "${scenario_pids[@]}"; do
        if ! wait "${pid}"; then
            failed=1
        fi
    done
    return "${failed}"
}

# Read the model request immediately after each tool call, including any context handler edits.
# Args: $1=run, $2=request index, $3=toolCallId
model_read_result() {
    jq -esc --argjson turn "$2" --arg id "$3" --arg marker "${MARKER_PREFIX}" '
        .[$turn] | . as $request
        | .[] | select(.role == "toolResult" and .toolCallId == $id and .toolName == "read")
        | {isError, texts: [.content[] | select(.type == "text") | .text],
           markers: ([$request | .. | strings | indices($marker)[]] | length)}
    ' "${BATS_FILE_TMPDIR}/$1/trace.jsonl"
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
assert_single_extension() {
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
assert_read_load_carries_extension() {
    local result continuation texts
    result=$(model_read_result "$1-read-$2" 1 read-skill)
    continuation=$(model_read_result "$1-read-$2" 2 read-skill-continuation)

    run jq -r '.isError' <<<"${result}"
    assert_output "false"
    texts=$(jq -ec '.texts' <<<"${result}")
    run jq -r '.[0]' <<<"${texts}"
    assert_output --partial "name: $2"
    assert_single_extension "$2" "${texts}"

    # The continuation request still includes the initial read in its history.
    run jq -c 'map(.markers)' <<<"[${result},${continuation}]"
    assert_success
    assert_output '[1,1]'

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
assert_skill_command_carries_extension() {
    local texts expected
    texts=$(first_request_user_texts "$1-skill-$2")
    expected=$(expected_envelope "$2")

    run jq -r --arg skill "$2" '.[0] | startswith("<skill name=\"\($skill)\" ") and endswith("</skill>")' <<<"${texts}"
    assert_output "true"
    assert_single_extension "$2" "${texts}"
    run jq -r --arg expected "${expected}" '
        select(.type == "message_end" and .message.role == "custom")
        | .message | select(.customType == "software-writer-extension")
        | .display == false and .content == $expected
    ' "${BATS_FILE_TMPDIR}/$1-skill-$2/stdout.jsonl"
    assert_success
    assert_output "true"
}

# Args: $1=run
assert_pi_exits_zero() {
    run cat "${BATS_FILE_TMPDIR}/$1/exit-code"
    assert_success
    assert_output "0"
}

# Pi without a UI writes the extension warning to stderr; stdout.jsonl only carries the model's copy.
# Args: $1=run
assert_no_extension_warning_on_stderr() {
    run cat "${BATS_FILE_TMPDIR}/$1/stderr.log"
    assert_success
    refute_output --partial 'software-writer:'
}

# Pi can exit 0 after a provider error. Require the scripted model to finish.
# Args: $1=run
assert_model_finishes_with_done() {
    run jq -r '
        select(.type == "message_end" and .message.role == "assistant")
        | .message | .errorMessage // (.content[] | select(.type == "text") | .text)
    ' "${BATS_FILE_TMPDIR}/$1/stdout.jsonl"
    assert_success
    assert_output "done"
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
    assert_read_load_carries_extension git writing-code
}

@test "git layout: a model read of writing-tests/SKILL.md carries only its envelope once" {
    assert_read_load_carries_extension git writing-tests
}

@test "git layout: a model read of writing-docs/SKILL.md carries only its envelope once" {
    assert_read_load_carries_extension git writing-docs
}

@test "git layout: a model read of sweeping-dead-code/SKILL.md carries only its envelope once" {
    assert_read_load_carries_extension git sweeping-dead-code
}

@test "git layout: /skill:writing-code carries only its hidden envelope after expansion" {
    assert_skill_command_carries_extension git writing-code
}

@test "git layout: /skill:writing-tests carries only its hidden envelope after expansion" {
    assert_skill_command_carries_extension git writing-tests
}

@test "git layout: /skill:writing-docs carries only its hidden envelope after expansion" {
    assert_skill_command_carries_extension git writing-docs
}

@test "git layout: /skill:sweeping-dead-code carries only its hidden envelope after expansion" {
    assert_skill_command_carries_extension git sweeping-dead-code
}

@test "git layout: an extension path that is a directory makes pi warn on stderr" {
    local project
    project=$(cd "${BATS_FILE_TMPDIR}/git-skill-writing-code-directory-extension/project" && pwd -P)
    run cat "${BATS_FILE_TMPDIR}/git-skill-writing-code-directory-extension/stderr.log"
    assert_success
    assert_output --partial "software-writer: the project extension ${project}/.claude/extensions/software-writer/writing-code.md could not be read:"
}

@test "git layout: pi exits 0 in the read writing-code scenario" {
    assert_pi_exits_zero git-read-writing-code
}

@test "git layout: pi writes no software-writer warning to stderr in the read writing-code scenario" {
    assert_no_extension_warning_on_stderr git-read-writing-code
}

@test "git layout: the scripted model finishes with done in the read writing-code scenario" {
    assert_model_finishes_with_done git-read-writing-code
}

@test "git layout: pi exits 0 in the read writing-tests scenario" {
    assert_pi_exits_zero git-read-writing-tests
}

@test "git layout: pi writes no software-writer warning to stderr in the read writing-tests scenario" {
    assert_no_extension_warning_on_stderr git-read-writing-tests
}

@test "git layout: the scripted model finishes with done in the read writing-tests scenario" {
    assert_model_finishes_with_done git-read-writing-tests
}

@test "git layout: pi exits 0 in the read writing-docs scenario" {
    assert_pi_exits_zero git-read-writing-docs
}

@test "git layout: pi writes no software-writer warning to stderr in the read writing-docs scenario" {
    assert_no_extension_warning_on_stderr git-read-writing-docs
}

@test "git layout: the scripted model finishes with done in the read writing-docs scenario" {
    assert_model_finishes_with_done git-read-writing-docs
}

@test "git layout: pi exits 0 in the read sweeping-dead-code scenario" {
    assert_pi_exits_zero git-read-sweeping-dead-code
}

@test "git layout: pi writes no software-writer warning to stderr in the read sweeping-dead-code scenario" {
    assert_no_extension_warning_on_stderr git-read-sweeping-dead-code
}

@test "git layout: the scripted model finishes with done in the read sweeping-dead-code scenario" {
    assert_model_finishes_with_done git-read-sweeping-dead-code
}

@test "git layout: pi exits 0 in the skill writing-code scenario" {
    assert_pi_exits_zero git-skill-writing-code
}

@test "git layout: pi writes no software-writer warning to stderr in the skill writing-code scenario" {
    assert_no_extension_warning_on_stderr git-skill-writing-code
}

@test "git layout: the scripted model finishes with done in the skill writing-code scenario" {
    assert_model_finishes_with_done git-skill-writing-code
}

@test "git layout: pi exits 0 in the skill writing-tests scenario" {
    assert_pi_exits_zero git-skill-writing-tests
}

@test "git layout: pi writes no software-writer warning to stderr in the skill writing-tests scenario" {
    assert_no_extension_warning_on_stderr git-skill-writing-tests
}

@test "git layout: the scripted model finishes with done in the skill writing-tests scenario" {
    assert_model_finishes_with_done git-skill-writing-tests
}

@test "git layout: pi exits 0 in the skill writing-docs scenario" {
    assert_pi_exits_zero git-skill-writing-docs
}

@test "git layout: pi writes no software-writer warning to stderr in the skill writing-docs scenario" {
    assert_no_extension_warning_on_stderr git-skill-writing-docs
}

@test "git layout: the scripted model finishes with done in the skill writing-docs scenario" {
    assert_model_finishes_with_done git-skill-writing-docs
}

@test "git layout: pi exits 0 in the skill sweeping-dead-code scenario" {
    assert_pi_exits_zero git-skill-sweeping-dead-code
}

@test "git layout: pi writes no software-writer warning to stderr in the skill sweeping-dead-code scenario" {
    assert_no_extension_warning_on_stderr git-skill-sweeping-dead-code
}

@test "git layout: the scripted model finishes with done in the skill sweeping-dead-code scenario" {
    assert_model_finishes_with_done git-skill-sweeping-dead-code
}

@test "npm layout: pi lists all five skills in the system prompt" {
    assert_first_request_lists_all_skills npm-read-writing-code
}

@test "npm layout: a model read of writing-code/SKILL.md carries only its envelope once" {
    assert_read_load_carries_extension npm writing-code
}

@test "npm layout: a model read of writing-tests/SKILL.md carries only its envelope once" {
    assert_read_load_carries_extension npm writing-tests
}

@test "npm layout: a model read of writing-docs/SKILL.md carries only its envelope once" {
    assert_read_load_carries_extension npm writing-docs
}

@test "npm layout: a model read of sweeping-dead-code/SKILL.md carries only its envelope once" {
    assert_read_load_carries_extension npm sweeping-dead-code
}

@test "npm layout: /skill:writing-code carries only its hidden envelope after expansion" {
    assert_skill_command_carries_extension npm writing-code
}

@test "npm layout: /skill:writing-tests carries only its hidden envelope after expansion" {
    assert_skill_command_carries_extension npm writing-tests
}

@test "npm layout: /skill:writing-docs carries only its hidden envelope after expansion" {
    assert_skill_command_carries_extension npm writing-docs
}

@test "npm layout: /skill:sweeping-dead-code carries only its hidden envelope after expansion" {
    assert_skill_command_carries_extension npm sweeping-dead-code
}

@test "npm layout: pi exits 0 in the read writing-code scenario" {
    assert_pi_exits_zero npm-read-writing-code
}

@test "npm layout: pi writes no software-writer warning to stderr in the read writing-code scenario" {
    assert_no_extension_warning_on_stderr npm-read-writing-code
}

@test "npm layout: the scripted model finishes with done in the read writing-code scenario" {
    assert_model_finishes_with_done npm-read-writing-code
}

@test "npm layout: pi exits 0 in the read writing-tests scenario" {
    assert_pi_exits_zero npm-read-writing-tests
}

@test "npm layout: pi writes no software-writer warning to stderr in the read writing-tests scenario" {
    assert_no_extension_warning_on_stderr npm-read-writing-tests
}

@test "npm layout: the scripted model finishes with done in the read writing-tests scenario" {
    assert_model_finishes_with_done npm-read-writing-tests
}

@test "npm layout: pi exits 0 in the read writing-docs scenario" {
    assert_pi_exits_zero npm-read-writing-docs
}

@test "npm layout: pi writes no software-writer warning to stderr in the read writing-docs scenario" {
    assert_no_extension_warning_on_stderr npm-read-writing-docs
}

@test "npm layout: the scripted model finishes with done in the read writing-docs scenario" {
    assert_model_finishes_with_done npm-read-writing-docs
}

@test "npm layout: pi exits 0 in the read sweeping-dead-code scenario" {
    assert_pi_exits_zero npm-read-sweeping-dead-code
}

@test "npm layout: pi writes no software-writer warning to stderr in the read sweeping-dead-code scenario" {
    assert_no_extension_warning_on_stderr npm-read-sweeping-dead-code
}

@test "npm layout: the scripted model finishes with done in the read sweeping-dead-code scenario" {
    assert_model_finishes_with_done npm-read-sweeping-dead-code
}

@test "npm layout: pi exits 0 in the skill writing-code scenario" {
    assert_pi_exits_zero npm-skill-writing-code
}

@test "npm layout: pi writes no software-writer warning to stderr in the skill writing-code scenario" {
    assert_no_extension_warning_on_stderr npm-skill-writing-code
}

@test "npm layout: the scripted model finishes with done in the skill writing-code scenario" {
    assert_model_finishes_with_done npm-skill-writing-code
}

@test "npm layout: pi exits 0 in the skill writing-tests scenario" {
    assert_pi_exits_zero npm-skill-writing-tests
}

@test "npm layout: pi writes no software-writer warning to stderr in the skill writing-tests scenario" {
    assert_no_extension_warning_on_stderr npm-skill-writing-tests
}

@test "npm layout: the scripted model finishes with done in the skill writing-tests scenario" {
    assert_model_finishes_with_done npm-skill-writing-tests
}

@test "npm layout: pi exits 0 in the skill writing-docs scenario" {
    assert_pi_exits_zero npm-skill-writing-docs
}

@test "npm layout: pi writes no software-writer warning to stderr in the skill writing-docs scenario" {
    assert_no_extension_warning_on_stderr npm-skill-writing-docs
}

@test "npm layout: the scripted model finishes with done in the skill writing-docs scenario" {
    assert_model_finishes_with_done npm-skill-writing-docs
}

@test "npm layout: pi exits 0 in the skill sweeping-dead-code scenario" {
    assert_pi_exits_zero npm-skill-sweeping-dead-code
}

@test "npm layout: pi writes no software-writer warning to stderr in the skill sweeping-dead-code scenario" {
    assert_no_extension_warning_on_stderr npm-skill-sweeping-dead-code
}

@test "npm layout: the scripted model finishes with done in the skill sweeping-dead-code scenario" {
    assert_model_finishes_with_done npm-skill-sweeping-dead-code
}
