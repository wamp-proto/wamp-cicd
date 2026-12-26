Issue:    wamp-proto/wamp-cicd#106
Title:    Create GitHub releases only for landed code, not for pull request builds
URL:      https://github.com/wamp-proto/wamp-cicd/issues/106
State:    OPEN at freeze
Author:   @oberstet
Updated:  2026-12-26T07:43:07Z
Comments: 0
Frozen:   2026-12-26T08:35:06Z by `just new-branch`
SHA-256:  2032700827630c6e561e378c0a7cb29e758ed2ef48505b2f8396006fab58d9e5 (of everything below the line)

---

## Problem

Each pull request build of our projects creates its own public GitHub release, for example `fork-b25cc6b0-oberstet_crossbar-fix_2444-202612251729`. Most of the entries on the releases pages come from this: 141 of the 209 releases of crossbar.

A release should contain only code which has landed. For pull requests, the built packages are attached to the workflow run anyway, where they can be downloaded for testing.

## Proposal

`identifiers.yml` returns the `release_type` `none` for pull request builds, and no longer `development`:

| Build | `release_type` | GitHub release |
|---|---|---|
| Pull request, from a fork or from a branch of the repository | `none` | no |
| Push to `master` or `main` | `nightly` | prerelease, as today |
| Push of a tag | `stable` | release, as today |

The release workflows create a release only for the types they know, so they do not need a change. As all projects use `identifiers.yml@main`, this takes effect everywhere at once.

The condition `release_type == 'development'` in the release workflows is then never true. It can be removed later, with other changes.

## Acceptance criteria

- [ ] No pull request build is of type `nightly` or `stable`, also if the number of the pull request can not be found, or if its commit has a tag.
- [ ] Pushes to the default branch and tags work as before.
- [ ] There is a test for `identifiers.yml`, and it runs in `just test`.

---

_Note: This issue was drafted with AI assistance (Claude Code)._


---

## Comments at freeze (0)

