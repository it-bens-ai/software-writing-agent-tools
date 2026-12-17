#!/usr/bin/env bats
# bats file_tags=software-writer
# Single-quoted patterns hold literal backticks and `$` from extension content on purpose.
# shellcheck disable=SC2016

load 'test_helper/common_setup'

setup() {
    common_setup
}

teardown() {
    # Tests that remove search permission would otherwise block the temp directory cleanup.
    chmod -R u+rwx "${BATS_TEST_TMPDIR}" 2>/dev/null || true
}

# =============================================================================
# GATING TESTS - silent no-op (exit 0, no output)
# =============================================================================

# bats test_tags=gating
@test "post-tool-use: ignores non-software-writer skill" {
    make_extension "writing-tests" "## Post-Step-2"
    run_post_tool_use "superpowers:brainstorming"
    assert_success
    assert_output ""
}

# bats test_tags=gating
@test "post-tool-use: ignores software-writer skill without extension file" {
    run_post_tool_use "software-writer:writing-tests"
    assert_success
    assert_output ""
}

# bats test_tags=gating
@test "post-tool-use: ignores an extension directory without the skill's file" {
    make_extension "writing-tests" "Rules for tests only."
    run_post_tool_use "software-writer:writing-code"
    assert_success
    assert_output ""
}

# bats test_tags=gating
@test "post-tool-use: ignores input without tool_input.skill" {
    run bash -c 'printf "%s" "{\"tool_input\": {}}" | bash "$1" post-tool-use' _ "$SCRIPT"
    assert_success
    assert_output ""
}

# bats test_tags=gating
@test "post-tool-use: ignores a tool_input that is not an object" {
    make_extension "writing-tests" "## Post-Step-2"
    run bash -c 'printf "%s" "{\"tool_input\": []}" | bash "$1" post-tool-use 2>&1' _ "$SCRIPT"
    assert_success
    assert_output ""
}

# bats test_tags=gating
@test "user-prompt: ignores input without prompt" {
    make_extension "writing-code" "## Pre-Step-4"
    run bash -c 'printf "%s" "{\"session_id\": \"abc\"}" | bash "$1" user-prompt' _ "$SCRIPT"
    assert_success
    assert_output ""
}

# bats test_tags=gating
@test "self-gates silently when CLAUDE_PROJECT_DIR is set but empty" {
    # Malformed stdin fails the hook unless the gate exits before reading it.
    run bash -c 'printf "%s" "not json {" | CLAUDE_PROJECT_DIR= bash "$1" user-prompt 2>&1' _ "$SCRIPT"
    assert_success
    assert_output ""
}

# bats test_tags=gating
@test "user-prompt: ignores prompt without software-writer slash command" {
    make_extension "writing-tests" "## Post-Step-2"
    run_user_prompt "please fix the tests"
    assert_success
    assert_output ""
}

# bats test_tags=gating
@test "user-prompt: ignores software-writer prompt without extension file" {
    run_user_prompt "/software-writer:writing-tests add coverage"
    assert_success
    assert_output ""
}

# bats test_tags=gating
@test "post-tool-use: ignores a whitespace-only extension file" {
    make_extension "writing-tests" $' \t\n  \r\n'
    run_post_tool_use "software-writer:writing-tests"
    assert_success
    assert_output ""
}

# bats test_tags=gating
@test "user-prompt: ignores a whitespace-only extension file" {
    make_extension "writing-code" $'\n\n\t'
    run_user_prompt "/software-writer:writing-code"
    assert_success
    assert_output ""
}

# bats test_tags=gating
@test "post-tool-use: ignores a zero-byte extension file" {
    mkdir -p "$(extension_dir)"
    : > "$(extension_dir)/writing-docs.md"
    run_post_tool_use "software-writer:writing-docs"
    assert_success
    assert_output ""
}

# bats test_tags=gating
@test "user-prompt: ignores slash command with trailing characters in skill name" {
    make_extension "writing-tests" "## Post-Step-2"
    run_user_prompt "/software-writer:writing-testsx"
    assert_success
    assert_output ""
}

# bats test_tags=gating
@test "user-prompt: ignores software-writer slash command after the start of the prompt" {
    make_extension "writing-code" "## Pre-Step-4"
    run_user_prompt "please run /software-writer:writing-code on the parser"
    assert_success
    assert_output ""
}

# bats test_tags=gating
@test "post-tool-use: ignores skill name with trailing characters" {
    make_extension "writing-tests" "## Post-Step-2"
    run_post_tool_use "software-writer:writing-tests-extra"
    assert_success
    assert_output ""
}

# bats test_tags=gating
@test "post-tool-use: ignores skill name with leading characters" {
    make_extension "writing-tests" "## Post-Step-2"
    run_post_tool_use "other:software-writer:writing-tests"
    assert_success
    assert_output ""
}

# =============================================================================
# DELIVERY TESTS - post-tool-use mode
# =============================================================================

# bats test_tags=delivery
@test "post-tool-use: delivers extension for writing-tests" {
    make_extension "writing-tests" "## Post-Step-2

Check the fixture registry."
    run_post_tool_use "software-writer:writing-tests"
    assert_success

    local event context
    event=$(printf '%s' "$output" | jq -r '.hookSpecificOutput.hookEventName')
    context=$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext')
    [ "$event" = "PostToolUse" ]

    [[ "$context" == '<project_extension skill="software-writer:writing-tests" position="after-skill-body">'* ]] || false
    [[ "$context" == *'</project_extension>' ]] || false
    [[ "$context" == *'<handling_instructions>'* ]] || false
    [[ "$context" == *'inert on its own'* ]] || false
    [[ "$context" == *'You are about to execute that skill'* ]] || false
    [[ "$context" == *'<extension_content>'* ]] || false
    [[ "$context" == *'Check the fixture registry.'* ]] || false
}

# bats test_tags=delivery
@test "post-tool-use: delivers extension for writing-docs" {
    make_extension "writing-docs" "## Named-value assignments"
    run_post_tool_use "software-writer:writing-docs"
    assert_success

    local context
    context=$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext')
    [[ "$context" == *'skill="software-writer:writing-docs"'* ]] || false
    [[ "$context" == *$'<extension_content>\n## Named-value assignments\n</extension_content>'* ]] || false
}

# bats test_tags=delivery
@test "post-tool-use: delivers extension for sweeping-dead-code" {
    make_extension "sweeping-dead-code" "## Named-value assignments

- \`sweep.entry_points\` = \`cmd/server/main.go\`"
    run_post_tool_use "software-writer:sweeping-dead-code"
    assert_success

    local event context
    event=$(printf '%s' "$output" | jq -r '.hookSpecificOutput.hookEventName')
    context=$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext')
    [ "$event" = "PostToolUse" ]

    [[ "$context" == '<project_extension skill="software-writer:sweeping-dead-code" position="after-skill-body">'* ]] || false
    [[ "$context" == *'`sweep.entry_points` = `cmd/server/main.go`'* ]] || false
}

# bats test_tags=delivery
@test "post-tool-use: preserves quotes and backslashes from extension content" {
    make_extension "writing-code" 'Use `jq -r "\(.a)\t\(.b)"` for TSV output.'
    run_post_tool_use "software-writer:writing-code"
    assert_success

    local context
    context=$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext')
    [[ "$context" == *'Use `jq -r "\(.a)\t\(.b)"` for TSV output.'* ]] || false
}

# =============================================================================
# DELIVERY TESTS - user-prompt mode
# =============================================================================

# bats test_tags=delivery
@test "user-prompt: delivers extension for writing-code with arguments" {
    make_extension "writing-code" "## Pre-Step-4

Consult the DI container docs."
    run_user_prompt "/software-writer:writing-code add the parser"
    assert_success

    local event context
    event=$(printf '%s' "$output" | jq -r '.hookSpecificOutput.hookEventName')
    context=$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext')
    [ "$event" = "UserPromptSubmit" ]

    [[ "$context" == '<project_extension skill="software-writer:writing-code" position="before-skill-body">'* ]] || false
    [[ "$context" == *'The skill body has not been loaded yet'* ]] || false
    [[ "$context" == *'Consult the DI container docs.'* ]] || false
}

# bats test_tags=delivery
@test "user-prompt: delivers extension for bare slash command" {
    make_extension "writing-docs" "## Post-Step-1"
    run_user_prompt "/software-writer:writing-docs"
    assert_success

    local context
    context=$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext')
    [[ "$context" == *'skill="software-writer:writing-docs"'* ]] || false
    [[ "$context" == *'position="before-skill-body"'* ]] || false
    [[ "$context" == *$'<extension_content>\n## Post-Step-1\n</extension_content>'* ]] || false
}

# bats test_tags=delivery
@test "user-prompt: delivers extension for writing-tests with arguments" {
    make_extension "writing-tests" "## Post-Step-2

Check the fixture registry."
    run_user_prompt "/software-writer:writing-tests add coverage"
    assert_success

    local event context
    event=$(printf '%s' "$output" | jq -r '.hookSpecificOutput.hookEventName')
    context=$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext')
    [ "$event" = "UserPromptSubmit" ]

    [[ "$context" == '<project_extension skill="software-writer:writing-tests" position="before-skill-body">'* ]] || false
    [[ "$context" == *'Check the fixture registry.'* ]] || false
}

# bats test_tags=delivery
@test "user-prompt: delivers extension for sweeping-dead-code with arguments" {
    make_extension "sweeping-dead-code" "## Pre-Step-4

Run the project's dead-code target only."
    run_user_prompt "/software-writer:sweeping-dead-code src/"
    assert_success

    local event context
    event=$(printf '%s' "$output" | jq -r '.hookSpecificOutput.hookEventName')
    context=$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext')
    [ "$event" = "UserPromptSubmit" ]

    [[ "$context" == '<project_extension skill="software-writer:sweeping-dead-code" position="before-skill-body">'* ]] || false
    [[ "$context" == *"Run the project's dead-code target only."* ]] || false
}

# =============================================================================
# ROOT TESTS - .agents, .pi, and .claude extension directories
# =============================================================================

# bats test_tags=roots
@test "post-tool-use: delivers from .pi when it is the only root, without a warning" {
    make_extension "writing-code" "Rules from pi." ".pi"
    run_post_tool_use "software-writer:writing-code"
    assert_success

    printf '%s' "$output" | jq -e 'has("systemMessage") | not'
    local context
    context=$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext')
    [[ "$context" == *$'<extension_content>\nRules from pi.\n</extension_content>'* ]] || false
}

# bats test_tags=roots
@test "user-prompt: delivers from .claude when it is the only root, without a warning" {
    make_extension "writing-docs" "Rules from claude." ".claude"
    run_user_prompt "/software-writer:writing-docs"
    assert_success

    printf '%s' "$output" | jq -e 'has("systemMessage") | not'
    local context
    context=$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext')
    [[ "$context" == *$'<extension_content>\nRules from claude.\n</extension_content>'* ]] || false
}

# bats test_tags=roots
@test "post-tool-use: prefers .agents over .pi, naming both directories in the warning" {
    make_extension "writing-code" "Rules from agents." ".agents"
    make_extension "writing-code" "Rules from pi." ".pi"
    run_post_tool_use "software-writer:writing-code"
    assert_success

    local context warning
    context=$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext')
    warning=$(printf '%s' "$output" | jq -r '.systemMessage')
    [[ "$context" == *$'<extension_content>\nRules from agents.\n</extension_content>'* ]] || false
    [ "$warning" = "software-writer: extension directories found at $(extension_dir .agents), $(extension_dir .pi); using $(extension_dir .agents). Remove the others." ]
}

# bats test_tags=roots
@test "post-tool-use: prefers .pi over .claude, naming both directories in the warning" {
    make_extension "writing-tests" "Rules from pi." ".pi"
    make_extension "writing-tests" "Rules from claude." ".claude"
    run_post_tool_use "software-writer:writing-tests"
    assert_success

    local context warning
    context=$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext')
    warning=$(printf '%s' "$output" | jq -r '.systemMessage')
    [[ "$context" == *$'<extension_content>\nRules from pi.\n</extension_content>'* ]] || false
    [ "$warning" = "software-writer: extension directories found at $(extension_dir .pi), $(extension_dir .claude); using $(extension_dir .pi). Remove the others." ]
}

# bats test_tags=roots
@test "user-prompt: with all three roots, warns with the directories in precedence order" {
    make_extension "sweeping-dead-code" "Rules from claude." ".claude"
    make_extension "sweeping-dead-code" "Rules from pi." ".pi"
    make_extension "sweeping-dead-code" "Rules from agents." ".agents"
    run_user_prompt "/software-writer:sweeping-dead-code"
    assert_success

    local context warning
    context=$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext')
    warning=$(printf '%s' "$output" | jq -r '.systemMessage')
    [[ "$context" == *$'<extension_content>\nRules from agents.\n</extension_content>'* ]] || false
    [ "$warning" = "software-writer: extension directories found at $(extension_dir .agents), $(extension_dir .pi), $(extension_dir .claude); using $(extension_dir .agents). Remove the others." ]
}

# bats test_tags=roots
@test "post-tool-use: a higher root without the skill's file hides the lower root's file" {
    make_extension "writing-tests" "Rules for tests only." ".agents"
    make_extension "writing-code" "Rules from claude." ".claude"
    run_post_tool_use "software-writer:writing-code"
    assert_success

    printf '%s' "$output" | jq -e --arg warning "software-writer: extension directories found at $(extension_dir .agents), $(extension_dir .claude); using $(extension_dir .agents). Remove the others." \
        '. == {systemMessage: $warning}'
}

# bats test_tags=roots
@test "user-prompt: a whitespace-only file under the chosen root still warns about several roots" {
    make_extension "writing-code" "   " ".pi"
    make_extension "writing-code" "Rules from claude." ".claude"
    run_user_prompt "/software-writer:writing-code"
    assert_success

    printf '%s' "$output" | jq -e --arg warning "software-writer: extension directories found at $(extension_dir .pi), $(extension_dir .claude); using $(extension_dir .pi). Remove the others." \
        '. == {systemMessage: $warning}'
}

# bats test_tags=roots,failure
@test "post-tool-use: fails when the extension directory path is a regular file" {
    mkdir -p "${CLAUDE_PROJECT_DIR}/.agents/extensions"
    : > "$(extension_dir .agents)"
    # Executable, so only the directory check can reject it.
    chmod 755 "$(extension_dir .agents)"
    run_post_tool_use "software-writer:writing-code"
    assert_failure 1
    assert_output "inject-extension: extension directory is not a searchable directory: $(extension_dir .agents)"
}

# bats test_tags=roots,failure
@test "post-tool-use: a failure under the chosen root prints the warning about several roots after the error" {
    mkdir -p "$(extension_dir .agents)/writing-code.md"
    make_extension "writing-code" "Rules from claude." ".claude"
    run_post_tool_use "software-writer:writing-code"
    assert_failure 1
    assert_output "inject-extension: extension path exists but is not a regular file: $(extension_dir .agents)/writing-code.md
software-writer: extension directories found at $(extension_dir .agents), $(extension_dir .claude); using $(extension_dir .agents). Remove the others."
}

# bats test_tags=roots
@test "post-tool-use: searches past a root whose extensions directory is not searchable" {
    (( EUID != 0 )) || skip "root searches directories regardless of mode"
    mkdir -p "${CLAUDE_PROJECT_DIR}/.agents/extensions"
    make_extension "writing-code" "Rules from claude." ".claude"
    chmod 000 "${CLAUDE_PROJECT_DIR}/.agents/extensions"
    run_post_tool_use "software-writer:writing-code"
    assert_success

    printf '%s' "$output" | jq -e 'has("systemMessage") | not'
    local context
    context=$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext')
    [[ "$context" == *$'<extension_content>\nRules from claude.\n</extension_content>'* ]] || false
}

# bats test_tags=roots
@test "user-prompt: searches past a root that is a symlink to a missing target" {
    ln -s "missing-root" "${CLAUDE_PROJECT_DIR}/.pi"
    make_extension "writing-code" "Rules from claude." ".claude"
    run_user_prompt "/software-writer:writing-code"
    assert_success

    printf '%s' "$output" | jq -e 'has("systemMessage") | not'
    local context
    context=$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext')
    [[ "$context" == *$'<extension_content>\nRules from claude.\n</extension_content>'* ]] || false
}

# bats test_tags=roots
@test "post-tool-use: searches past a root that is a symlink to a directory without an extension directory" {
    mkdir -p "${CLAUDE_PROJECT_DIR}/shared"
    ln -s "shared" "${CLAUDE_PROJECT_DIR}/.pi"
    make_extension "writing-code" "Rules from claude." ".claude"
    run_post_tool_use "software-writer:writing-code"
    assert_success

    printf '%s' "$output" | jq -e 'has("systemMessage") | not'
    local context
    context=$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext')
    [[ "$context" == *$'<extension_content>\nRules from claude.\n</extension_content>'* ]] || false
}

# bats test_tags=roots,failure
@test "post-tool-use: fails, naming every directory found, when the chosen extension directory is a symlink to a missing target" {
    mkdir -p "${CLAUDE_PROJECT_DIR}/.agents/extensions"
    ln -s "missing" "$(extension_dir .agents)"
    make_extension "writing-code" "Rules from claude." ".claude"
    run_post_tool_use "software-writer:writing-code"
    assert_failure 1
    assert_output "inject-extension: extension directory is not a searchable directory: $(extension_dir .agents)
software-writer: extension directories found at $(extension_dir .agents), $(extension_dir .claude); using $(extension_dir .agents). Remove the others."
}

# bats test_tags=roots,failure
@test "post-tool-use: fails when the chosen extension directory is not searchable" {
    (( EUID != 0 )) || skip "root searches directories regardless of mode"
    make_extension "writing-code" "Rules from agents."
    chmod 600 "$(extension_dir)"
    run_post_tool_use "software-writer:writing-code"
    assert_failure 1
    assert_output "inject-extension: extension directory is not a searchable directory: $(extension_dir)"
}

# bats test_tags=roots
@test "post-tool-use: delivers from an extension directory that is a symlink to a directory" {
    mkdir -p "${CLAUDE_PROJECT_DIR}/shared-extension" "${CLAUDE_PROJECT_DIR}/.agents/extensions"
    printf '%s\n' "Rules through the symlink." > "${CLAUDE_PROJECT_DIR}/shared-extension/writing-code.md"
    ln -s "${CLAUDE_PROJECT_DIR}/shared-extension" "$(extension_dir)"
    run_post_tool_use "software-writer:writing-code"
    assert_success

    local context
    context=$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext')
    [[ "$context" == *$'<extension_content>\nRules through the symlink.\n</extension_content>'* ]] || false
}

# =============================================================================
# CODEX HOST TESTS - no CLAUDE_PROJECT_DIR: self-gate silently
# =============================================================================
# Codex runs the same plugin hooks but never sets CLAUDE_PROJECT_DIR; it
# delivers extensions through a committed AGENTS.override.md, not this hook.
# The hook must produce nothing (exit 0, no output) on that host, for every
# mode and prompt — including a matching software-writer invocation.

# bats test_tags=codex
@test "user-prompt: ignores cwd extension file on Codex (no CLAUDE_PROJECT_DIR)" {
    make_extension "writing-code" "## Pre-Step-4"
    local json
    json=$(jq -n --arg cwd "$CLAUDE_PROJECT_DIR" '{prompt: "/software-writer:writing-code add the parser", cwd: $cwd}')
    run bash -c 'unset CLAUDE_PROJECT_DIR; printf "%s" "$1" | bash "$2" user-prompt' _ "$json" "$SCRIPT"
    assert_success
    assert_output ""
}

# bats test_tags=codex
@test "post-tool-use: self-gates silently when CLAUDE_PROJECT_DIR is unset (Codex)" {
    run bash -c 'unset CLAUDE_PROJECT_DIR; printf "%s" "{\"tool_input\": {\"skill\": \"software-writer:writing-code\"}}" | bash "$1" post-tool-use' _ "$SCRIPT"
    assert_success
    assert_output ""
}

# bats test_tags=codex
@test "self-gates silently without jq when CLAUDE_PROJECT_DIR is unset (Codex)" {
    mkdir -p "${BATS_TEST_TMPDIR}/empty-bin"
    run env -u CLAUDE_PROJECT_DIR PATH="${BATS_TEST_TMPDIR}/empty-bin" /bin/bash "$SCRIPT" user-prompt </dev/null
    assert_success
    assert_output ""
}

# =============================================================================
# FAILURE TESTS - loud failures (non-zero exit, stderr message)
# =============================================================================

# bats test_tags=failure
@test "fails on unknown mode argument" {
    run bash -c 'printf "%s" "{}" | bash "$1" session-start 2>&1' _ "$SCRIPT"
    assert_failure
    assert_output --partial "mode"
}

# bats test_tags=failure
@test "fails on missing mode argument" {
    run bash -c 'printf "%s" "{}" | bash "$1" 2>&1' _ "$SCRIPT"
    assert_failure
    assert_output --partial "mode"
}

# bats test_tags=failure
@test "fails naming jq when jq is not on PATH" {
    mkdir -p "${BATS_TEST_TMPDIR}/empty-bin"
    run env PATH="${BATS_TEST_TMPDIR}/empty-bin" /bin/bash "$SCRIPT" post-tool-use </dev/null
    assert_failure 1
    assert_output "inject-extension: jq is not on PATH; install jq to deliver software-writer extensions"
}

# bats test_tags=failure
@test "post-tool-use: fails on malformed stdin JSON" {
    run bash -c 'printf "%s" "not json {" | bash "$1" post-tool-use 2>&1' _ "$SCRIPT"
    assert_failure
    assert_output --partial "inject-extension: stdin is not valid JSON"
}

# bats test_tags=failure
@test "user-prompt: fails on malformed stdin JSON" {
    run bash -c 'printf "%s" "not json {" | bash "$1" user-prompt 2>&1' _ "$SCRIPT"
    assert_failure
    assert_output --partial "inject-extension: stdin is not valid JSON"
}

# bats test_tags=failure
@test "post-tool-use: fails naming the type when stdin JSON is an array" {
    run bash -c 'printf "%s" "[]" | bash "$1" post-tool-use 2>&1' _ "$SCRIPT"
    assert_failure 1
    assert_output "inject-extension: stdin is not a JSON object: got array (expected one hook event object)"
}

# bats test_tags=failure
@test "user-prompt: fails naming the type when stdin JSON is a string" {
    run bash -c 'printf "%s" "\"x\"" | bash "$1" user-prompt 2>&1' _ "$SCRIPT"
    assert_failure 1
    assert_output "inject-extension: stdin is not a JSON object: got string (expected one hook event object)"
}

# bats test_tags=failure
@test "user-prompt: fails naming the count when stdin holds two JSON objects" {
    run bash -c 'printf "%s" "{\"prompt\":\"/software-writer:writing-code\"}{\"prompt\":\"x\"}" | bash "$1" user-prompt 2>&1' _ "$SCRIPT"
    assert_failure 1
    assert_output "inject-extension: stdin holds 2 JSON values (expected one hook event object)"
}

# bats test_tags=failure
@test "post-tool-use: fails naming the count when stdin is empty" {
    run bash -c 'printf "" | bash "$1" post-tool-use 2>&1' _ "$SCRIPT"
    assert_failure 1
    assert_output "inject-extension: stdin holds 0 JSON values (expected one hook event object)"
}

# bats test_tags=failure
@test "fails when the extension path exists but is not a regular file" {
    local extension
    extension="$(extension_dir)/writing-tests.md"
    mkdir -p "$extension"
    run_post_tool_use "software-writer:writing-tests"
    assert_failure 1
    assert_output --partial "extension path exists but is not a regular file"
}

# bats test_tags=delivery
@test "injects the extension when the extension path is a symlink to a regular file" {
    make_extension "writing-tests" "Content read through the symlink."
    local extension
    extension="$(extension_dir)/writing-tests.md"
    mv "$extension" "${CLAUDE_PROJECT_DIR}/real-extension.md"
    ln -s "${CLAUDE_PROJECT_DIR}/real-extension.md" "$extension"
    run_post_tool_use "software-writer:writing-tests"
    assert_success

    local context
    context=$(printf '%s' "$output" | jq -r '.hookSpecificOutput.additionalContext')
    [[ "$context" == *$'<extension_content>\nContent read through the symlink.\n</extension_content>'* ]] || false
}

# bats test_tags=failure
@test "fails when the extension path is a symlink to a missing target" {
    local extension
    extension="$(extension_dir)/writing-tests.md"
    mkdir -p "$(dirname "$extension")"
    ln -s "${CLAUDE_PROJECT_DIR}/missing-target.md" "$extension"
    run_post_tool_use "software-writer:writing-tests"
    assert_failure 1
    assert_output --partial "extension path is a symlink that does not resolve to an existing file"
}

# bats test_tags=failure
@test "fails when the extension file exists but has no read permission" {
    (( EUID != 0 )) || skip "root reads files regardless of mode"
    make_extension "writing-tests" "## Post-Step-2"
    local extension
    extension="$(extension_dir)/writing-tests.md"
    chmod 000 "$extension"
    run_post_tool_use "software-writer:writing-tests"
    assert_failure 1
    assert_output --partial "extension file exists but is not readable"
}
