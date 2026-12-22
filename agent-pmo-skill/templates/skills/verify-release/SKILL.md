---
name: verify-release
description: After a {{PRODUCT}} release, tests every open issue the release may have fixed against the RELEASED artifacts, logs the evidence on each issue, and closes only the ones that pass. Use after a release goes live, or when the user says "verify the release", "close fixed issues", or "check tickets against the release".
---

# Verify Release

Issues close only on evidence from the **released** {{PRODUCT}}. A dev build, local build output or sideloaded package proves nothing: its evidence is void and the issue stays open.

## 1. Install the release

```
V=$(gh release view --json tagName -q .tagName | sed 's/^v//')
{{INSTALL_RELEASED_VERSION}}   # every channel release.yml publishes, pinned to $V
```

**Prove what you're testing:** {{VERSION_PROOF}} must report `$V`. Run by absolute install path, never from this repo. On a mismatch, 🛑 stop and report.

## 2. Collect candidates

Open issues touched between the previous tag and `v$V`:
- issues referenced in `git log v<prev>..v$V`;
- issues referenced in PRs from `gh pr list --state merged --search "merged:>=<prev-date>"`;
- any open issue in an area the diff touched.

Skip nothing because it looks unrelated.

## 3. Test each issue against the release

- Reproduce with the issue's own **Steps To Reproduce** and acceptance criteria, exactly, on the released artifacts.
- Run the fix's pinning test and confirm it exists at the tag (`git show v$V:<path>`). No pinning test means not verified: write one, land it through `release`, and leave the issue open.
- Repeat with permutations (other inputs, edge sizes, platforms) where the issue allows.

## 4. Log evidence (always, pass or fail)

Post with `gh issue comment <n> --body-file <file>`. The comment holds:
- **Version tested:** the pasted version output, OS and install channel.
- **Steps:** the exact commands and UI actions.
- **Inputs:** the repo or fixture, and its commit.
- **Observed:** the actual output, not "works".
- **Verdict:** ✅ fixed in X.Y.Z, or 🔴 still reproduces in X.Y.Z.

## 5. Close or keep

- ✅ `gh issue close <n> --reason completed` only when every step passed on the released version.
- 🔴 Keep it open. Add the `regression` label if it was said to be fixed, and feed it into the next `release` loop.
- ❌ PR closing keywords, closing without a version-stamped comment, or closing on a dev build.

Pi repros count only after you rerun them yourself on the released artifacts.

Report: version tested, issues closed, and issues still open with the reason.
