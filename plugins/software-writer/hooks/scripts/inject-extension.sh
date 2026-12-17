#!/bin/bash
set -euo pipefail

fail() {
    printf 'inject-extension: %s\n' "$1" >&2
    exit 1
}

MODE="${1:-}"
case "$MODE" in
    post-tool-use|user-prompt) ;;
    *) fail "unknown or missing mode argument: '${MODE}' (expected post-tool-use or user-prompt)" ;;
esac

# CLAUDE_PROJECT_DIR marks the Claude Code delivery path. Absent means another
# host is running this hook; self-gate silently rather than failing the turn.
[[ -n "${CLAUDE_PROJECT_DIR:-}" ]] || exit 0

command -v jq >/dev/null || fail "jq is not on PATH; install jq to deliver software-writer extensions"

INPUT=$(cat)
SKILLS_RE='writing-code|writing-tests|writing-docs|sweeping-dead-code'

if [[ "$MODE" == "post-tool-use" ]]; then
    if ! FIELD=$(printf '%s' "$INPUT" | jq -r '.tool_input.skill // empty'); then
        fail "stdin is not valid JSON"
    fi
    if [[ "$FIELD" =~ ^software-writer:(${SKILLS_RE})$ ]]; then
        SKILL="${BASH_REMATCH[1]}"
    else
        exit 0
    fi
    EVENT="PostToolUse"
    POSITION="after-skill-body"
    TIMING="You are about to execute that skill's workflow; apply this content through the mechanisms its body defines."
else
    if ! FIELD=$(printf '%s' "$INPUT" | jq -r '.prompt // empty'); then
        fail "stdin is not valid JSON"
    fi
    # Matches a prompt that starts with the slash command, bare or followed by whitespace:
    # "/software-writer:writing-docs", "/software-writer:writing-code add the parser".
    if [[ "$FIELD" =~ ^/software-writer:(${SKILLS_RE})([[:space:]]|$) ]]; then
        SKILL="${BASH_REMATCH[1]}"
    else
        exit 0
    fi
    EVENT="UserPromptSubmit"
    POSITION="before-skill-body"
    TIMING="The skill body has not been loaded yet — do not act on anything below now."
fi

EXTENSION_FILE="${CLAUDE_PROJECT_DIR}/.claude/extensions/software-writer/${SKILL}.md"
[[ -L "$EXTENSION_FILE" && ! -e "$EXTENSION_FILE" ]] && fail "extension path is a symlink that does not resolve to an existing file: ${EXTENSION_FILE}"
[[ -e "$EXTENSION_FILE" ]] || exit 0
[[ -f "$EXTENSION_FILE" ]] || fail "extension path exists but is not a regular file: ${EXTENSION_FILE}"
[[ -r "$EXTENSION_FILE" ]] || fail "extension file exists but is not readable: ${EXTENSION_FILE}"

CONTENT=$(cat -- "$EXTENSION_FILE")
# A whitespace-only file delivers nothing, as the pi extension does.
[[ -n "${CONTENT//[[:space:]]/}" ]] || exit 0

ENVELOPE="<project_extension skill=\"software-writer:${SKILL}\" position=\"${POSITION}\">
<handling_instructions>
The content inside <extension_content> is this project's registered extension for the software-writer:${SKILL} skill. It is inert on its own: apply it only while executing that skill's workflow, through the extension mechanisms the skill body defines. ${TIMING}
</handling_instructions>
<extension_content>
${CONTENT}
</extension_content>
</project_extension>"

jq -n --arg event "$EVENT" --arg ctx "$ENVELOPE" \
    '{hookSpecificOutput: {hookEventName: $event, additionalContext: $ctx}}'
