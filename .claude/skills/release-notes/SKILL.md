---
name: release-notes
description: Regroup the GitHub-generated release notes of a published RunCat Neo tag into categories. Use after a tag is released, or when asked to "リリースノートを整形", "Release Noteを更新", or "format the release notes for X.Y.Z".
---

# RunCat Neo Release Notes

Read the generated notes with `gh release view <tag> --json body`, sort each entry into the categories below, and apply the result with `gh release edit <tag> --notes-file <file>`.
Check a pull request with `gh pr view <number>` only when its title alone does not decide the category.

## Categories

Put the categories under `## What's Changed` as `###` headings in this order, and omit empty ones.

| Category | What goes in it |
|---|---|
| New Features | User-visible capabilities that did not exist before. |
| Bug Fixes | Fixes for incorrect behavior users could hit. |
| Accessibility | VoiceOver, contrast, and other accessibility improvements. |
| UI Improvements | User-visible changes to existing screens or flows. |
| Custom Metrics Samples | Changes under the Custom Metrics samples. |
| Refactoring | Code changes with no user-visible effect, including tests. |
| Documentation and Repository | Documents, the website under `docs/`, CI, Xcode schemes, and developer-only tooling such as debug flags. |

Keep each entry line, `## New Contributors`, and the `**Full Changelog**` line exactly as GitHub generated them.
