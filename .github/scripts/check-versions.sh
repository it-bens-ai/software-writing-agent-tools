#!/usr/bin/env bash
# Checks that every manifest carries the same release version. With a tag argument it also requires
# the tag (leading "v" accepted) to name that version, so a publish runs only for a tagged release.
set -euo pipefail

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)

if [[ $# -gt 1 ]]; then
    printf 'usage: %s [tag]\n' "${0##*/}" >&2
    exit 2
fi

# Reads one manifest's version string. `jq -e` fails on a missing field, which
# it would otherwise print as `null`; an empty string still passes that test, so
# it is refused here too.
# Globals:
#   repo_root
# Arguments:
#   Manifest path relative to the repository root.
#   jq path to the version field.
# Outputs:
#   Writes the version to stdout, or an error naming the file to stderr.
# Returns:
#   Exits 1 when the field is missing or empty.
manifest_version() {
    local file="$1" query="$2" version
    if ! version=$(jq -er "${query}" "${repo_root}/${file}"); then
        printf 'Version check: %s carries no version at %s\n' "${file}" "${query}" >&2
        exit 1
    fi
    if [[ -z "${version}" ]]; then
        printf 'Version check: %s carries an empty version at %s\n' "${file}" "${query}" >&2
        exit 1
    fi
    printf '%s\n' "${version}"
}

# Reads the `version:` line of a SKILL.md's leading frontmatter block.
# Globals:
#   repo_root
# Arguments:
#   SKILL.md path relative to the repository root.
# Outputs:
#   Writes the version to stdout, or an error naming the file to stderr.
# Returns:
#   Exits 1 when the frontmatter has no version line.
skill_version() {
    local file="$1" version
    version=$(awk 'NR == 1 && $0 != "---" { exit } NR > 1 && $0 == "---" { exit } NR > 1 && /^version: / { sub(/^version: /, ""); print; exit }' \
        "${repo_root}/${file}")
    if [[ -z "${version}" ]]; then
        printf 'Version check: %s carries no version in its frontmatter\n' "${file}" >&2
        exit 1
    fi
    printf '%s\n' "${version}"
}

package_version=$(manifest_version package.json '.version')

shopt -s nullglob
plugin_dirs=("${repo_root}"/plugins/*/)
skill_files=("${repo_root}"/plugins/*/skills/*/SKILL.md)
shopt -u nullglob
if [[ ${#plugin_dirs[@]} -eq 0 ]]; then
    printf 'Version check: no plugin directory matches %s/plugins/*/\n' "${repo_root}" >&2
    exit 1
fi
if [[ ${#skill_files[@]} -eq 0 ]]; then
    printf 'Version check: no SKILL.md matches %s/plugins/*/skills/*/SKILL.md\n' "${repo_root}" >&2
    exit 1
fi

entries=()
for plugin_dir in "${plugin_dirs[@]}"; do
    plugin_dir="${plugin_dir#"${repo_root}/"}"
    claude_manifest="${plugin_dir}.claude-plugin/plugin.json"
    codex_manifest="${plugin_dir}.codex-plugin/plugin.json"
    codex_version=$(manifest_version "${codex_manifest}" '.version')
    # Codex may append a `+codex.<timestamp>` build suffix; the release version precedes it.
    entries+=(
        "${claude_manifest}=$(manifest_version "${claude_manifest}" '.version')"
        "${codex_manifest}=${codex_version%%+*}"
    )
done
for skill in "${skill_files[@]}"; do
    skill="${skill#"${repo_root}/"}"
    entries+=("${skill}=$(skill_version "${skill}")")
done

problems=()
for entry in "${entries[@]}"; do
    if [[ "${entry#*=}" != "${package_version}" ]]; then
        problems+=("${entry}")
    fi
done

if [[ $# -eq 1 ]]; then
    tag_version="${1#v}"
    if [[ "${tag_version}" != "${package_version}" ]]; then
        problems+=("tag=${1}")
    fi
fi

if [[ ${#problems[@]} -gt 0 ]]; then
    printf 'Version mismatch: package.json is %s, but:\n' "${package_version}" >&2
    printf '  %s\n' "${problems[@]}" >&2
    exit 1
fi

printf 'Versions agree: %s\n' "${package_version}"
