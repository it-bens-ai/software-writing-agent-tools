#!/usr/bin/env bats
# bats file_tags=repo,check-versions

load '../test_helper/common_setup'

# Writes $2 plus a trailing newline to $1, relative to the fixture root.
write_file() {
    mkdir -p "$(dirname "${FIXTURE_ROOT}/$1")"
    printf '%s\n' "$2" > "${FIXTURE_ROOT}/$1"
}

# Writes plugin $1 with both host manifests and skill $2, all at version $3.
write_plugin() {
    write_file "plugins/$1/.claude-plugin/plugin.json" "{\"name\": \"$1\", \"version\": \"$3\"}"
    write_file "plugins/$1/.codex-plugin/plugin.json" "{\"name\": \"$1\", \"version\": \"$3\"}"
    write_file "plugins/$1/skills/$2/SKILL.md" $'---\nname: '"$2"$'\nversion: '"$3"$'\n---\n\n# Skill'
}

setup() {
    FIXTURE_ROOT="${BATS_TEST_TMPDIR}/root"
    SCRIPT="${FIXTURE_ROOT}/.github/scripts/check-versions.sh"
    mkdir -p "${FIXTURE_ROOT}/.github/scripts"
    cp "${REPO_ROOT}/.github/scripts/check-versions.sh" "$SCRIPT"
    write_file package.json '{"name": "fixture", "version": "1.2.3"}'
    write_plugin alpha one 1.2.3
    write_plugin beta two 1.2.3
}

# bats test_tags=agree
@test "every version matches package.json: exit 0 and Versions agree" {
    run "$SCRIPT"
    assert_success
    assert_output "Versions agree: 1.2.3"
}

# bats test_tags=mismatch
@test "Claude Code manifest differs: exit 1 naming only that manifest" {
    write_file plugins/beta/.claude-plugin/plugin.json '{"name": "beta", "version": "1.2.4"}'
    run "$SCRIPT"
    assert_failure 1
    assert_output $'Version mismatch: package.json is 1.2.3, but:\n  plugins/beta/.claude-plugin/plugin.json=1.2.4'
}

# bats test_tags=mismatch
@test "Codex manifest differs: exit 1 naming it" {
    write_file plugins/beta/.codex-plugin/plugin.json '{"name": "beta", "version": "1.2.4"}'
    run "$SCRIPT"
    assert_failure 1
    assert_line "  plugins/beta/.codex-plugin/plugin.json=1.2.4"
}

# bats test_tags=mismatch
@test "SKILL.md version differs: exit 1 naming it" {
    write_file plugins/beta/skills/two/SKILL.md $'---\nname: two\nversion: 1.2.4\n---'
    run "$SCRIPT"
    assert_failure 1
    assert_line "  plugins/beta/skills/two/SKILL.md=1.2.4"
}

# bats test_tags=agree,codex
@test "Codex manifest with a +codex build suffix: the suffix is ignored" {
    write_file plugins/beta/.codex-plugin/plugin.json '{"name": "beta", "version": "1.2.3+codex.20261217120000"}'
    run "$SCRIPT"
    assert_success
    assert_output "Versions agree: 1.2.3"
}

# bats test_tags=missing
@test "manifest without a version field: exit 1 naming the file" {
    write_file plugins/beta/.claude-plugin/plugin.json '{"name": "beta"}'
    run "$SCRIPT"
    assert_failure 1
    assert_line "Version check: plugins/beta/.claude-plugin/plugin.json carries no version at .version"
}

# bats test_tags=missing
@test "manifest with an empty version: exit 1 naming the file" {
    write_file plugins/beta/.codex-plugin/plugin.json '{"name": "beta", "version": ""}'
    run "$SCRIPT"
    assert_failure 1
    assert_line "Version check: plugins/beta/.codex-plugin/plugin.json carries an empty version at .version"
}

# bats test_tags=missing
@test "package.json without a version field: exit 1 naming package.json" {
    write_file package.json '{"name": "fixture"}'
    run "$SCRIPT"
    assert_failure 1
    assert_line "Version check: package.json carries no version at .version"
}

# bats test_tags=missing,skill
@test "SKILL.md frontmatter without a version line: exit 1 naming the file" {
    write_file plugins/beta/skills/two/SKILL.md $'---\nname: two\n---'
    run "$SCRIPT"
    assert_failure 1
    assert_line "Version check: plugins/beta/skills/two/SKILL.md carries no version in its frontmatter"
}

# bats test_tags=missing,skill
@test "SKILL.md version line below the frontmatter: not read, exit 1" {
    write_file plugins/beta/skills/two/SKILL.md $'---\nname: two\n---\n\nversion: 1.2.3'
    run "$SCRIPT"
    assert_failure 1
    assert_line "Version check: plugins/beta/skills/two/SKILL.md carries no version in its frontmatter"
}

# bats test_tags=missing,skill
@test "SKILL.md without frontmatter: a version line is not read, exit 1" {
    write_file plugins/beta/skills/two/SKILL.md $'# Two\nversion: 1.2.3'
    run "$SCRIPT"
    assert_failure 1
    assert_line "Version check: plugins/beta/skills/two/SKILL.md carries no version in its frontmatter"
}

# bats test_tags=tag
@test "tag v1.2.3 matches package.json: exit 0" {
    run "$SCRIPT" v1.2.3
    assert_success
    assert_output "Versions agree: 1.2.3"
}

# bats test_tags=tag
@test "tag without the leading v matches package.json: exit 0" {
    run "$SCRIPT" 1.2.3
    assert_success
    assert_output "Versions agree: 1.2.3"
}

# bats test_tags=tag,mismatch
@test "tag v1.2.4 differs from package.json: exit 1 naming the tag" {
    run "$SCRIPT" v1.2.4
    assert_failure 1
    assert_line "Version mismatch: package.json is 1.2.3, but:"
    assert_line "  tag=v1.2.4"
}

# bats test_tags=input
@test "no plugin directory: exit 1 naming the glob" {
    rm -r "${FIXTURE_ROOT}/plugins"
    run "$SCRIPT"
    assert_failure 1
    assert_line "Version check: no plugin directory matches ${FIXTURE_ROOT}/plugins/*/"
}

# bats test_tags=input
@test "no SKILL.md: exit 1 naming the glob" {
    rm -r "${FIXTURE_ROOT}/plugins/alpha/skills" "${FIXTURE_ROOT}/plugins/beta/skills"
    run "$SCRIPT"
    assert_failure 1
    assert_line "Version check: no SKILL.md matches ${FIXTURE_ROOT}/plugins/*/skills/*/SKILL.md"
}

# bats test_tags=input
@test "two arguments: exit 2 with usage" {
    run "$SCRIPT" v1.2.3 extra
    assert_failure 2
    assert_output "usage: check-versions.sh [tag]"
}
