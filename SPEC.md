# SPEC.md

What this project is and how it's built, not how to work on it (see `AGENTS.md`).

## Product Definition

Kartik's personal setup connecting two separate Claude surfaces, Cowork (this cloud session) and Claude Code CLI plus its VS Code extension (running locally on his Windows 11 machine), around one shared documentation convention: ChrisTitusTech's AGENTS.md/SPEC.md/ROADMAP.md/TASKS.md pattern, plus CLAUDE.md/GEMINI.md pointer files. The goal is that either surface, opened cold, can read the same files and understand what's going on without Kartik re-explaining it.

## Goals / Non-Goals

- Goals: give any future Cowork session, or any `claude` invocation anywhere in this folder tree, consistent and accurate context. Keep the reference material (ChrisTitusTech's own repos) separate from and unmodified by Kartik's own configuration.
- Non-goals: this isn't software with users other than Kartik. It doesn't track or modify the ChrisTitusTech repos' own development. It doesn't replace `productivity/`'s kanban task tracking, that's a separate system for a separate purpose.

## Architecture

A single Windows folder (`C:\Users\Kartik\Downloads\Github`) connected to this Cowork session as its one accessible root. Five subfolders of read-only reference material, one `claude-agent-templates/` folder of reusable blank scaffolding, one `productivity/` folder running Cowork's dashboard skill, and this root-level scaffold describing the meta-project itself. Continuity across Cowork sessions runs through `docs/handoff.md`. Continuity for the `claude` CLI runs through this `AGENTS.md`, reached via the `CLAUDE.md` pointer at the folder root.

## Functional Requirements

- A Cowork session picking up mid-project reads `docs/handoff.md`, then this `AGENTS.md`/`SPEC.md`, and has enough context to continue without re-deriving decisions already made.
- Running `claude` from anywhere under this folder tree finds this `CLAUDE.md`, follows it to `AGENTS.md`, and gets the same context instead of the generic `/init` prompt.
- The reference clones stay untouched regardless of what work happens elsewhere in the tree.

## Interfaces / Contracts

File layout as described in `AGENTS.md`'s Repository Map. No APIs, no build system, no runtime; this is documentation and configuration, not code.

Version control: public GitHub repo at `github.com/KartikAkolia/claude-agent-workspace`, default branch `master`. It was created private; it is public by Kartik's choice (confirmed 2026-11-14), so anything committed here is world-readable — keep secrets and credentials out (gitleaks scans every push). Includes the full folder tree, the five reference codebases included by Kartik's explicit choice rather than excluded.

## Testing & CI

The repo is mostly documentation, but its larger scripts have `unittest` suites that CI runs: `scripts/fedora-install/test_install_fedora.py`, `scripts/minecraft-fabric/test_install.py`, `scripts/device-power-saving/test_device_power_saving.py` and `scripts/lib/test_tui_lib.py` (from `lint-bash.yml`), and `scripts/trilium-sync/test_sync_docs_to_trilium.py` (from `lint-python.yml`). The retired dashboard's `node --test` suite in `productivity/dashboard-archive/` is run by hand. Two automated layers exist:

- **Local pre-commit hook** (`.githooks/pre-commit`, wired via `git config core.hooksPath .githooks`): lints staged markdown with `mdl`, checks local cross-references for rot (`check-markdown-links.py`), validates staged JSON/YAML config parses cleanly (`validate-config.sh`), and runs `lint-bash.sh`/`lint-python.sh` over staged shell (bash and POSIX sh) and Python files (shell scripts found by shebang, not extension, since not all of them are `*.sh`). Skips the five reference clones. A commit that deletes or renames a file gets every tracked markdown file's links re-checked. It lints an export of the index, with the index's own tooling and config, so it checks exactly what the commit contains and unstaged edits neither hide nor block anything.
- **GitHub Actions** (`.github/workflows/`): four `lint-*.yml` files (`lint-markdown.yml`, `lint-config.yml`, `lint-bash.yml`, `lint-python.yml`) each re-run the matching local check as a backstop for a bypassed (`--no-verify`) or elsewhere-made commit, and `lint-bash.yml`/`lint-python.yml` also run the test suites above. They were split from a single combined `lint.yml` (2026-09-03) so, e.g., a markdown-only change doesn't also trigger the bash/Python/config checks. Three are path-filtered; `lint-markdown.yml` runs on every push and PR and its first step decides what to check, because deleting or renaming any file can break a link; file discovery for each category is shared between the local full-sweep script (`lint-markdown.sh`) and these workflows via `list-lint-files.sh`. `minecraft-tui.yml` runs fmt, clippy and `cargo test` for the `minecraft-tui/` crate and keeps a release build as an artifact; `mdview.yml` runs the same three for `mdview/`. `gitleaks.yml` scans for secrets on every push/PR. `fjord-ci.yml` and `dependabot.yml` (Fjord's build check and npm updates) were removed with `fjord/` on 2026-10-21.

Neither is an enforced gate in GitHub's UI — this repo has no branch protection or rulesets configured (they're free on a public repo, but none are set up), so a failing Actions check is informational, not blocking. The pre-commit hook is the only mechanism that stops a bad commit before it leaves a machine, and only on machines where `git config core.hooksPath .githooks` has been run and `mdl`/`ruby` are on `PATH`.

Beyond that, validation is manual: confirm on-disk state directly, never report something done without having verified it.

## Acceptance Criteria / Definition of Done

Opening `claude` anywhere in this folder tree surfaces real project context, not a generic `/init`-generated file. A new Cowork session reading `docs/handoff.md` plus these files can state accurately what's done, what's declined, and what's still open, matching `docs/vscode-integration-plan.md`'s status log.
