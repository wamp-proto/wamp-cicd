#!/usr/bin/env bash
#
# Test .github/workflows/identifiers.yml: which builds may become a GitHub release.
#
#   - a pull request build is of type "none", from a fork or from a branch of the repository
#     itself, also if its number is unknown or its commit is tagged: no release is made for it;
#   - a push to a branch is "nightly", and a push of a tagged commit is "stable".
#
# Runs the real script of the step "Identify and sanitize", with a stub curl. No network.
#
# Run: bash tests/test-identifiers.sh
#
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
passed=0; failed=0
ok()   { echo "  ok   $1"; passed=$((passed+1)); }
fail() { echo "  FAIL $1"; failed=$((failed+1)); }

# the script of the step: from its "run: |" to the end of the block (10 spaces of indentation)
awk '/- name: Identify and sanitize/{s=1} s&&/^        run: \|/{r=1;next} r&&/[^ ]/&&!/^          /{exit} r{sub(/^          /,"");print}' \
    "${HERE}/../.github/workflows/identifiers.yml" > "${WORK}/ident.sh"
grep -q 'release_type=' "${WORK}/ident.sh" || { echo "cannot read the script from identifiers.yml"; exit 1; }

mkdir -p "${WORK}/bin" "${WORK}/ws/.cicd/scripts"
cp "${HERE}/../scripts/sanitize.sh" "${WORK}/ws/.cicd/scripts/"
printf '#!/usr/bin/env bash\necho "${STUB_PULLS:-[]}"\n' > "${WORK}/bin/curl"; chmod +x "${WORK}/bin/curl"

cd "${WORK}/ws" || exit 1
git init -q -b master .
g() { git -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false -c tag.gpgsign=false -c core.hooksPath=/dev/null "$@"; }
g commit -q --allow-empty -m one; PLAIN=$(git rev-parse HEAD)
g commit -q --allow-empty -m two; g tag -a v26.1.1 -m v26.1.1; TAGGED=$(git rev-parse HEAD)

# run <VAR=value ...>: the outputs of the step, for this event
run() {
    : > "${WORK}/out"
    env -u GITHUB_STEP_SUMMARY PATH="${WORK}/bin:${PATH}" GITHUB_WORKSPACE="${WORK}/ws" GITHUB_OUTPUT="${WORK}/out" GITHUB_TOKEN=x \
        REPO=acme/tool REF_NAME=master REF_TYPE=branch EVENT_NAME=workflow_run WR_EVENT= WR_HEAD_BRANCH= WR_HEAD_REPO= \
        WR_HEAD_SHA= WR_PULL_REQUESTS='[]' PR_NUMBER_EVENT= PR_HEAD_REPO= PR_HEAD_REF= PR_HEAD_SHA= "$@" \
        bash "${WORK}/ident.sh" > "${WORK}/log" 2>&1 || { echo "exit $?"; tail -3 "${WORK}/log"; }
}
# expect <description> <type> <pattern of the name>
expect() {
    local t n
    t=$(sed -n 's/^release_type=//p' "${WORK}/out"); n=$(sed -n 's/^release_name=//p' "${WORK}/out")
    if [[ "$t" == "$2" && "$n" == $3 ]]; then ok "$1: $t"; else fail "$1: got '$t' '$n', want '$2' '$3'"; fi
}
wr=(WR_HEAD_BRANCH=fix_1 WR_HEAD_SHA="$PLAIN")

run "${wr[@]}" WR_EVENT=pull_request WR_HEAD_REPO=someone/tool
expect "pull request from a fork, number unknown" none 'fork-*'
run "${wr[@]}" WR_EVENT=pull_request WR_HEAD_REPO=someone/tool STUB_PULLS='[{"number":7}]'
expect "pull request from a fork" none 'pr7-*'
run "${wr[@]}" WR_EVENT=pull_request WR_HEAD_REPO=acme/tool WR_PULL_REQUESTS='[{"number":8,"head":{"ref":"fix_1","repo":{"full_name":"acme/tool"}}}]'
expect "pull request from a branch of the repository" none 'pr8-*'
run "${wr[@]}" WR_EVENT=pull_request WR_HEAD_REPO=acme/tool
expect "pull request from a branch of the repository, number unknown" none '*'
run "${wr[@]}" WR_EVENT=pull_request_target WR_HEAD_REPO=acme/tool
expect "pull_request_target, number unknown" none '*'
run "${wr[@]}" WR_EVENT=pull_request WR_HEAD_REPO=someone/tool WR_HEAD_SHA="$TAGGED"
expect "pull request from a fork, tagged commit" none 'fork-*'
run EVENT_NAME=pull_request REF_NAME=7/merge PR_NUMBER_EVENT=7 PR_HEAD_REPO=someone/tool PR_HEAD_REF=fix_1 PR_HEAD_SHA="$PLAIN"
expect "in the pull request run itself" none 'pr7-*'
run WR_EVENT=push WR_HEAD_BRANCH=master WR_HEAD_REPO=acme/tool WR_HEAD_SHA="$PLAIN"
expect "push to master" nightly 'master-*'
run WR_EVENT=push WR_HEAD_BRANCH=v26.1.1 WR_HEAD_REPO=acme/tool WR_HEAD_SHA="$TAGGED"
expect "push of a tag" stable 'v26_1_1'
run EVENT_NAME=push REF_TYPE=tag REF_NAME=v26.1.1
expect "in the tag run itself" stable 'v26_1_1'

echo "identifiers: ${passed} passed, ${failed} failed"
[ "$failed" -eq 0 ]
