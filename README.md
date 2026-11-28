# Github

Kartik's personal Claude Code / Cowork workspace: shared `AGENTS.md`/`SPEC.md`/`ROADMAP.md`/`TASKS.md` conventions across every project under this folder, plus five read-only ChrisTitusTech reference clones. It also hosts a couple of small projects that grew out of that setup — `job-search/`, working notes from an `it-job-search` skill session. See `SPEC.md` for what this project is and `AGENTS.md` for how to work in it.

## Quick start: replicating this Claude Code setup on a fresh Debian host

```sh
curl -fsSL https://claude.ai/install.sh | bash        # Claude Code CLI
curl -LsSf https://astral.sh/uv/install.sh | sh        # uv, for uvx (lint-python.sh runs ruff through it)
sudo apt install shellcheck shfmt devscripts bind9-dnsutils rsync \
  quickshell qt6-declarative-dev-tools cmake ninja-build hugo podman
gem install --user-install mdl                          # markdown linting (lint-markdown.sh, pre-commit hook)
```

That covers the CLI itself, `uv`, the apt packages this repo's custom skills (`bash-scripting`, `linux-sysadmin`/`homelab-admin`, `quickshell`, `hugo`) expect to find on `PATH`, and `mdl` for this repo's own markdown tooling (see below). `gh` isn't in that one-liner — it comes from GitHub's own apt repo, not Debian's default archive; see the full breakdown for the exact steps.

On macOS, the lint toolchain alone comes from the `Brewfile` instead:

```sh
brew bundle                                             # bash 5, shellcheck, shfmt, uv, ruby
"$(brew --prefix ruby)/bin/gem" install --no-document mdl --bindir ~/.local/bin
```

Homebrew's `bash` is not optional there: the lint scripts use `mapfile`, which macOS's stock `/bin/bash` 3.2 lacks, and their `#!/usr/bin/env bash` shebang only finds the newer one when Homebrew's bin dir is ahead of `/bin` on `PATH`. `mdl` has no Homebrew formula, hence the gem on top of Homebrew's `ruby`; `--bindir` can be any directory already on `PATH`.

On Arch Linux, everything except `mdl` is in the official repos:

```sh
sudo pacman -S --needed ruby shellcheck shfmt uv        # uv ships uvx
gem install --user-install --no-document mdl --bindir ~/.local/bin
```

## This repo's own tooling

`lint-markdown.sh` is the repo's one lint entry point (the name predates what it's grown into). It runs, across every tracked file outside the five read-only reference clones:

- `mdl` plus `check-markdown-links.py` (catches local cross-references to files that no longer exist) on markdown.
- `validate-config.sh` on JSON/YAML — just confirms it parses, catching a typo in `.claude/settings.json` or similar before it silently breaks hook/tool wiring at runtime.
- `lint-bash.sh` (`shellcheck` + `shfmt -d` + `bash -n`, or `sh -n` for a `#!/bin/sh` script) on every shell script, found by shebang rather than a `.sh` extension since not all of them have one (`.githooks/pre-commit`). CI installs the shellcheck and shfmt versions recorded in `.lint-versions`, which the pre-commit hook keeps at your newest installed ones — bumping the file, re-linting every shell script with the new version, and failing the commit until the bump is staged — except for a line you've changed yourself or marked `# hold`. The full rules are under [Sync mode](docs/repo-tooling.md#sync-mode) in `docs/repo-tooling.md`.
- `lint-python.sh` (`ruff check` + `ruff format --check`, run via `uvx` so nothing needs a system-wide install) on every `.py` file — at exactly the `ruff` version in `.lint-versions`, set by hand, so local and CI never drift.

`.githooks/pre-commit` runs the same four checks against whatever's staged, so `git commit` blocks on a style violation, a broken local link, invalid config, or a lint finding. Hooks come from `.githooks/`, not `.git/hooks/` — set once per clone with `git config core.hooksPath .githooks`.

`refresh-reference-clone.sh <owner/repo> <branch> <local-dir>` resyncs one of the five static ChrisTitusTech mirrors from its GitHub upstream tarball via `gh api`, diffing before it touches anything and only writing if upstream actually moved. Since that write is an `rsync --delete`, `<local-dir>` must be the mirror `<owner/repo>` maps to in `reference-clones.tsv` (e.g. `ChrisTitusTech/website` to `website-master`), and anything else is refused before the download; so is a sync that would delete or overwrite more than half the mirror's tracked files, unless `--force-large-change` comes first. See `AGENTS.md` non-negotiable #1 for the one narrow exception it represents to "never write into the reference clones."

## CI

Seven GitHub Actions workflows under `.github/workflows/`, none of them a blocking merge gate (no branch protection or rulesets are configured on this public repo — see `SPEC.md`'s Testing & CI section):

- `lint-markdown.yml`, `lint-config.yml`, `lint-bash.yml` and `lint-python.yml` — re-run the matching local lint on push/PR, a backstop for a `--no-verify` bypass or a commit made on a machine without the hook wired up. `lint-bash.yml` and `lint-python.yml` also run the scripts' `unittest` suites.
- `minecraft-tui.yml` — fmt, clippy and the tests for the `minecraft-tui/` Rust crate, plus a release build kept as a 7-day artifact.
- `mdview.yml` — fmt, clippy and the tests for the `mdview/` Rust crate (the GTK4 Markdown viewer), in one job with GTK's development files installed.
- `gitleaks.yml` — secret scanning on every push/PR.

`fjord-ci.yml` and `dependabot.yml`, which built and updated the `fjord/` Astro site, were removed with it on 2026-10-21.

Full breakdown — exact versions, which packages come from third-party apt repos (`gh`), which MCP connectors are cloud/account-based rather than local packages (Gmail, Google Drive, Microsoft 365, etc.), the two enabled plugins, and a skill-by-skill dependency table — is in [`docs/debian-host-claude-setup.md`](docs/debian-host-claude-setup.md).

## Where to find more

- `AGENTS.md` — non-negotiables, repository map, working conventions.
- `SPEC.md` — what this project is, architecture, acceptance criteria.
- `ROADMAP.md` / `TASKS.md` — phased plan and active-phase detail.
- `docs/handoff.md` — continuity notes across sessions; older entries and closed items are in `docs/archival.md`.
- `docs/scripts.md` — every tracked script with its purpose, doc, tests and who it runs as; `docs/repo-tooling.md` holds the detailed contracts of the lint, hook, mirror and Trilium tooling.
- `docs/debian-host-claude-setup.md` — the `dell-optiplex` Debian desktop's equivalent setup (`apt`-based, x86-64, user `kartik`).
- `docs/raspberry-pi-host-setup.md` — the Raspberry Pi 5 host's equivalent setup (Debian `aarch64`, user `pi`).
- `docs/raspberry-pi-5-arch-linux-arm.md` — generic guide to installing Arch Linux ARM on a Raspberry Pi 5: the `linux-rpi` kernel swap, NVMe boot, EEPROM, hardening and recovery. Researched, not yet run on hardware.
- `docs/archlinux-pacman-config.md` — `asus-vivobook` (hostname `archlinux`, Arch Linux with CachyOS `znver4` repos, AMD 780M + RTX 4060). Covers its `pacman.conf`, the Steam/PRIME gaming stack, minimal Plasma desktop, Bluetooth and xpadneo, the Brave video-decode fix, Cloudflare DNS with IPv6 off, KVM/libvirt, and Nordic theming for GTK, Qt/Kvantum and SDDM. All of that was verified from Kartik's pasted command output. `docs/archlinux-gaming-session-2026-10-18.md` is the step-by-step log of the session that set up the gaming stack.
- `scripts/xppen-tablet/README.md` — XP-Pen's official tablet driver on `asus-vivobook` (uninstalled on 2026-10-31; rebuilding needs the vendor tarball downloaded again), repackaged from the vendor tarball as a local pacman package with a seat-scoped udev rule. Covers build, upgrade, removal, verification, and how it differs from the vendor's `install.sh`.
- `scripts/trilium-sync/sync-docs-to-trilium.py` — mirrors `docs/` into Trilium (`trilium.kartikpassbolt.org`) as read-only notes under "claude-agent-workspace docs". Re-run it after docs change. It needs an ETAPI token in `~/.config/trilium-etapi-token` and runs through `uv run --script`.
- `docs/claude-plugins-setup.md` — the project-scoped Claude Code plugins (frontend-design, Playwright, MemPalace, OmniRoute) and opt-in Headroom proxy, with per-OS runtime installs.
- `docs/README-plugin-setup.md` — what the 2026-10-16 plugin setup actually did on the Mac and what's still left to run.
- `job-search/README.md` — Kartik's personal IT job-search working notes (target roles, gap analysis, CV state, action plan); the reusable domain research backing it lives in `.claude/skills/it-job-search/references/`.
