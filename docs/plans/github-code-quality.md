# GitHub Code Quality — Portfolio Impact Assessment & Decision

**Date:** 2026-06-19 · **Status:** **Decision — DO NOT ENABLE during preview. Re-evaluate at GA (2026-07-20).**
**Scope:** All repositories under `MelbourneDeveloper` + `Nimblesite` (201 repositories: 116 private, 85 public)

> **One-line decision:** Code Quality posts `github-code-quality[bot]` comments on every pull
> request at **Error / Warning / Note** severity, and there is **no documented control** to limit
> those comments to high severity only. That fails our "no low-severity comments piling up on PRs"
> requirement, so we do **not** enable it and do **not** add it to the spec yet. Revisit at general
> availability, when comment-severity controls may exist.

---

## 1. Overview

[**GitHub Code Quality**](https://docs.github.com/en/code-security/how-tos/maintain-quality-code/enable-code-quality)
is a new GitHub capability (public preview; **general availability 2026-07-20**). It runs CodeQL's
*quality* query suite plus an AI layer against the default branch and pull requests, surfacing
maintainability and reliability issues. It is enabled through a repository or organisation
**setting** and runs as GitHub Actions jobs. It is **not** GitHub Copilot code review (a separate
product) and needs no Copilot or Code Security licence.

### What actually lands on a pull request (the deciding factor)

This is what governs the decision. With Code Quality enabled:

- **Standard findings (CodeQL, deterministic)** are posted as **comments on the pull request by
  `github-code-quality[bot]`**, each labelled **Error**, **Warning**, or **Note**, and each carrying
  a one-click autofix. This **includes low-severity Warning and Note ("nit") comments.**
- **Pull-request scanning is on by default** — every PR opened against the default branch is scanned,
  and re-scanned on each update. There is **no documented setting** to scan the default branch only
  and skip PR commenting.
- The code scanning **PR check-failure severity threshold** (settable to `Error` only, or `None`)
  controls **only whether the check fails** — it does **not** suppress the bot's Warning/Note
  *comments*. There is **no documented control** to restrict `github-code-quality[bot]` to
  high-severity comments.
- **AI findings are separate and do not touch PRs:** they appear only on a dedicated "AI findings"
  dashboard and inspect only recently pushed default-branch files. They are *not* the source of PR
  noise — the CodeQL *quality* comments are.

The net effect: enabling the feature today puts a bot on every PR that comments at Warning and Note
level, with no documented way to mute the low-severity ones.

### How it relates to what we already run

| Layer | What it checks | Engine | Where defined |
|---|---|---|---|
| `make lint` (ci.yml) | style / correctness / maintainability | ruff, eslint, clippy, `dart analyze`, fantomas | per-repo linting configs |
| `codeql.yml` | **security** vulnerabilities | CodeQL `security-extended` | `agent-pmo-skill` template |
| **Code Quality** (new) | **maintainability / quality** issues | CodeQL quality suite **+ AI** | GitHub setting (no file) |

Code Quality does **not** overlap `codeql.yml` (that is the *security* suite). It overlaps the
**linters** — identifying quality issues is the same work our per-language linters already perform,
locally and in CI. The linters are tuned to our rules and synced to the editor (Basilisk for
Python, clippy for Rust, and so on); Code Quality's quality suite is generic and not tunable to our
configuration.

### Why it is not yet part of Agent PMO

The standards predate the feature (preview, ~June 2026). Unlike `codeql.yml`, it cannot be
provisioned by committing a template file — it is an account/organisation **setting**, configured
through the UI or the GitHub API.

---

## 2. Cost and language coverage (secondary to the PR-noise issue)

**Language coverage** — Code Quality produces standard CodeQL findings only for **C#, Java,
JS/TS, Python, Ruby, Go**. For Dart, F#, and Rust it produces **AI findings only** (separate
dashboard), which are already covered by `dart analyze`, clippy, and the F# tooling. The local
portfolio skews heavily to Dart (39) and Rust (7), so the standard-finding value is concentrated in
a minority of repositories.

**Cost** — public repositories use free GitHub-hosted Actions minutes (low cost risk); private
repositories draw down the plan's monthly minutes quota and are likely to attract per-repository
licensing after GA. Code Quality is a **GitHub Team / Enterprise Cloud** feature. The cost angle is
secondary here: even where it is free (public repos), the PR-comment behaviour above is the blocker.

---

## 3. Decision — do not enable during preview

**Requirement (non-negotiable):** pull requests carry only high-signal findings. Real security
issues are welcome (those come from `codeql.yml`, unaffected). Low-severity quality nits and
false-positive comments accumulating on PRs are not acceptable.

**Current reality:** Code Quality posts `github-code-quality[bot]` comments at Error/Warning/Note on
every PR, with **no documented way to suppress the Warning/Note comments**. The check-failure
threshold mutes *check failures*, not *comments*. This fails the requirement.

**Therefore:**

- **Do not enable Code Quality on any repository** while it is in preview.
- **Do not add an enable-everywhere standard to `REPO-STANDARDS-SPEC.md`** yet.
- `codeql.yml` (security gate) and the linters (quality gate, IDE-synced source of truth) are
  **unaffected and remain fully in force** — we lose no coverage by waiting.

**What would overturn this decision (re-evaluate at GA, 2026-07-20):**

1. GA ships a control to **restrict PR comments to a chosen severity** (e.g. Error only) or to
   **disable PR commenting** while keeping the default-branch dashboard; **or**
2. A **one-repository pilot** empirically shows that setting the threshold to `Error` also suppresses
   Warning/Note *comments* (i.e. the docs simply under-document an existing control).

If either holds, the fallback rollout is: enable on **public** repos (Error-only comments, advisory,
no merge-blocking quality gates), **prompt the user** before enabling on any **private** repo, keep
linters as the gate — and only then add the `[GITHUB-CODE-QUALITY]` standard to the spec.

---

## 4. Reference — repository value, if reconsidered at GA

Kept for the GA re-evaluation only. No repository is enabled under the current decision. "Findings"
shows the value each *would* receive; it never overrode the PR-noise blocker.

| Group | Examples | Visibility | Findings if enabled |
|---|---|---|---|
| JS/TS, public | [DataProvider](https://github.com/Nimblesite/DataProvider), [eleventy-plugin-techdoc](https://github.com/Nimblesite/eleventy-plugin-techdoc), [nimble_charts](https://github.com/Nimblesite/nimble_charts), Diffy, CommandTree, typeDiagram | Public | Standard (CodeQL) |
| C#, public | RestClient.Net, csharp-devcontainer | Public | Standard (CodeQL) |
| Rust / Dart, public | Basilisk, Deslop, SharpLsp, osprey, Shipwright; no_late, dart_llm, date_and_time, meilisearch-dart, … | Public | AI only (low value) |
| Python / Go, private | api_to_mcp, NimblesiteAgenticPlatform, social_media_automator; mmm, BASIC | Private | Standard, but cost/prompt |
| Other private | Forms, MySynth, GitClient, MailMerge, tmc, ide, VM, … | Private | varies, cost/prompt |

---

## 5. Actions

- [x] Assess Code Quality's PR-surfacing behaviour and configurability (this document).
- [x] **Decision: do not enable during preview; do not add the standard yet** (PR-comment noise is
      uncontrollable at Warning/Note level).
- [ ] **At GA (2026-07-20):** verify whether PR comments can be restricted to `Error` only or
      disabled. If yes → run the public-enable / private-prompt rollout in §3 and add the
      `[GITHUB-CODE-QUALITY]` standard. If no → keep it disabled.
- [ ] **Optional pilot (to overturn earlier):** enable on **one** low-traffic public repo, set the
      check-failure threshold to `Error`, open a test PR, and confirm whether Warning/Note *comments*
      still appear. Decide the portfolio policy from that evidence.
- [ ] Do not enable the organisation-wide toggle under any circumstance (it would capture all 116
      private repos).
- [ ] No change to `codeql.yml` (security) or the linters (quality gate) — they remain in force.
