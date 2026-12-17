#!/bin/bash
set -euo pipefail

WARNING=""

fail() {
    printf 'inject-extension: %s\n' "$1" >&2
    # After the error, because Claude Code can cut off long stderr.
    [[ -z "$WARNING" ]] || printf '%s\n' "$WARNING" >&2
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
# The field reads below assume exactly one JSON object; without this check an array, string,
# number, or boolean stops them with jq's "Cannot index" error and no hook message.
INPUT_SHAPE=$(printf '%s' "$INPUT" | jq -rs \
    'if length != 1 then "holds \(length) JSON values" elif (.[0] | type) != "object" then "is not a JSON object: got \(.[0] | type)" else empty end') \
    || INPUT_SHAPE="is not valid JSON"
[[ -z "$INPUT_SHAPE" ]] || fail "stdin ${INPUT_SHAPE} (expected one hook event object)"
SKILLS_RE='writing-code|writing-tests|writing-docs|sweeping-dead-code'

if [[ "$MODE" == "post-tool-use" ]]; then
    # `?` makes a non-object tool_input read as no skill instead of a jq error.
    FIELD=$(printf '%s' "$INPUT" | jq -r '.tool_input.skill? // empty')
    if [[ "$FIELD" =~ ^software-writer:(${SKILLS_RE})$ ]]; then
        SKILL="${BASH_REMATCH[1]}"
    else
        exit 0
    fi
    EVENT="PostToolUse"
    POSITION="after-skill-body"
    TIMING="You are about to execute that skill's workflow; apply this content through the mechanisms its body defines."
else
    FIELD=$(printf '%s' "$INPUT" | jq -r '.prompt // empty')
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

# Prints why the path cannot be checked, or nothing when it can. `-d` alone reads an
# unsearchable or dangling path as absent, which would hand the skill a lower root's file.
lookup_error() {
    local path="$1" part
    for part in "${path%/extensions/software-writer}" "${path%/software-writer}" "$path"; do
        if [[ -L "$part" && ! -e "$part" ]]; then
            printf 'symlink that does not resolve to an existing path: %s' "$part"
            return
        fi
        if [[ -d "$part" && ! -x "$part" ]]; then
            printf 'directory is not searchable: %s' "$part"
            return
        fi
    done
}

# Extension roots in precedence order. The first root that holds extensions/software-writer/
# serves every skill, so one project's extension files never mix roots. A root that cannot be
# checked fails only before that root is found; after it, the root cannot win.
FOUND=()
for root in .agents .pi .claude; do
    CANDIDATE="${CLAUDE_PROJECT_DIR}/${root}/extensions/software-writer"
    ERROR=$(lookup_error "$CANDIDATE")
    if [[ -n "$ERROR" ]]; then
        [[ ${#FOUND[@]} -gt 0 ]] || fail "extension directory cannot be checked: ${ERROR}"
    elif [[ -d "$CANDIDATE" ]]; then
        FOUND+=("$CANDIDATE")
    fi
done
[[ ${#FOUND[@]} -gt 0 ]] || exit 0

if [[ ${#FOUND[@]} -gt 1 ]]; then
    printf -v JOINED '%s, ' "${FOUND[@]}"
    WARNING="software-writer: extension directories found at ${JOINED%, }; using ${FOUND[0]}. Remove the others."
fi

finish_without_extension() {
    [[ -z "$WARNING" ]] || jq -n --arg warning "$WARNING" '{systemMessage: $warning}'
    exit 0
}

EXTENSION_FILE="${FOUND[0]}/${SKILL}.md"
[[ -L "$EXTENSION_FILE" && ! -e "$EXTENSION_FILE" ]] && fail "extension path is a symlink that does not resolve to an existing file: ${EXTENSION_FILE}"
[[ -e "$EXTENSION_FILE" ]] || finish_without_extension
[[ -f "$EXTENSION_FILE" ]] || fail "extension path exists but is not a regular file: ${EXTENSION_FILE}"
[[ -r "$EXTENSION_FILE" ]] || fail "extension file exists but is not readable: ${EXTENSION_FILE}"

CONTENT=$(cat -- "$EXTENSION_FILE")
# A whitespace-only file delivers nothing, as the pi extension does.
[[ -n "${CONTENT//[[:space:]]/}" ]] || finish_without_extension

ENVELOPE="<project_extension skill=\"software-writer:${SKILL}\" position=\"${POSITION}\">
<handling_instructions>
The content inside <extension_content> is this project's registered extension for the software-writer:${SKILL} skill. It is inert on its own: apply it only while executing that skill's workflow, through the extension mechanisms the skill body defines. ${TIMING}
</handling_instructions>
<extension_content>
${CONTENT}
</extension_content>
</project_extension>"

jq -n --arg event "$EVENT" --arg ctx "$ENVELOPE" --arg warning "$WARNING" \
    '{hookSpecificOutput: {hookEventName: $event, additionalContext: $ctx}}
    + (if $warning == "" then {} else {systemMessage: $warning} end)'
