# Personal CLI Bootstrap

An idempotent, exact-version Windows bootstrap for the owner's current personal
command-line toolset. This repository is independent of `Win11-window-tilling`.

Every run inventories the locked package IDs first. Already installed and
usable CLIs are left untouched; only missing CLIs are installed. A registered
package whose command is unavailable is repaired with its locked version.

## Initial locked Windows set

- Git 2.55.0.3 and GitHub CLI 2.98.0
- GNU Coreutils 2026.6.16
- ripgrep 15.2.0, fzf 0.74.2, eza 0.23.5
- fastfetch 2.67.1, micro 2.0.15, tealdeer 1.8.1
- Node.js LTS 24.19.0 and pnpm 11.22.0
- Python 3.14.7
- Rustup 1.29.0 with `nightly-2026-08-14` minimal toolchain
- LLVM 22.1.8

Komorebi, YASB, AutoHotkey, WezTerm, Oh My Posh, and zoxide are detected but
remain owned by `Win11-window-tilling`. Windows built-ins such as OpenSSH and
PowerShell are not claimed by this bootstrap.

The current `cargo-xwin.exe` is inventoried but intentionally excluded because
its package version and installation provenance cannot be verified and Windows
Application Control currently blocks it. It should not be reproduced from an
unknown binary.

## Local installation

Run from Windows PowerShell 5.1 or PowerShell 7:

```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force
.\install.ps1
```

The optional Equalizer APO-backed command is deployed only when requested and
only if Equalizer APO is already installed and configured:

```powershell
.\install.ps1 -IncludeAudioBoost
```

After installation, open a new terminal and run:

```powershell
.\scripts\doctor.ps1
```

## One-line distribution

The release command will download a pinned tagged archive, verify its SHA-256,
extract it to a temporary directory, and run `install.ps1`. It will be added
after the repository is published and the first release archive hash exists.
The bootstrap will not use an unpinned moving `main` or `dev` script.

Validate the repository foundation without installing anything:

```powershell
.\scripts\test-foundation.ps1
```

## Ownership and uninstall policy

This alpha does not automatically uninstall shared development tools. Removing
Git, Node.js, Python, Rust, or LLVM automatically could break unrelated user
projects. Installation state and logs are stored under
`%LOCALAPPDATA%\PersonalCliBootstrap`.
