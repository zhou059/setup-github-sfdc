# setup-github-sfdc

This repo contains a Claude skill for setting up GitHub SSH authentication for the `sfdc-qbranch-emu` GitHub org.

## Skill

```yaml
name: setup-github-auth
description: Set up git and gh CLIs, authenticate to GitHub via SSH, authorize the sfdc-qbranch-emu org, and verify the SSH connection. Use when onboarding a new machine, setting up GitHub access, or troubleshooting SSH/auth issues with the sfdc-qbranch-emu org.
```

This skill sets up a machine to authenticate to the `sfdc-qbranch-emu` GitHub org over SSH. It installs `git` and `gh` if missing, runs `gh auth login` to create an SSH key and authenticate, grants the `read:org` scope needed for SSO, prompts you to authorize the SSH key for the org, and confirms with a live SSH test.

The driver is `.claude/skills/setup-github-auth/setup.sh`. It is interactive: two browser-based OAuth steps and one manual key-authorization step require a real terminal.

## Prerequisites

- **macOS:** Homebrew installed (`brew` on PATH)
- **Linux:** Ubuntu 20.04+ with `sudo` access
- An interactive terminal, not headless, because browser windows open during auth
- A GitHub account that is a member of `sfdc-qbranch-emu`

## Run

```bash
bash .claude/skills/setup-github-auth/setup.sh
```

Run from the repo root. The script is idempotent: already-installed tools and an existing authenticated session are detected and skipped.

## What Happens At Each Step

| Step | What the script does | Expected output |
|------|----------------------|-----------------|
| 1 - git | Checks `git --version`; installs via brew/apt if missing | `git version 2.x.x` |
| 2 - gh | Checks `gh --version`; installs via brew or official apt repo if missing | `gh version 2.x.x` |
| 3 - auth login | Runs `gh auth login --hostname github.com --git-protocol ssh --web`; opens browser for OAuth; uploads SSH key | Browser OAuth flow, then `Logged in as <username>` |
| 4 - read:org scope | Checks existing token scopes; runs `gh auth refresh --scopes read:org` if needed | Browser may open for scope grant |
| 5 - SSO authorize | **Manual step.** Prints URL to [https://github.com/settings/keys](https://github.com/settings/keys) and waits for Enter | You click "Configure SSO" then "Authorize" for `sfdc-qbranch-emu` |
| 6 - SSH test | Runs `ssh -T git@github.com` | `Hi <username>! You've successfully authenticated` then **PASS** |

## Gotchas

- **SSO authorization is always manual.** GitHub does not expose an API for authorizing an SSH key for SAML SSO. The script cannot automate step 5. You must visit the URL it prints.
- **Step 4 may be a no-op.** `gh auth login` usually grants `read:org` automatically. The scope check is a safety net.
- **Linux apt install is verbose.** The `dd` keyring step prints nothing on success; that's expected.
- **`ssh -T git@github.com` exits with code 1 even on success.** GitHub sends a non-zero exit after printing the greeting. The script checks the output text, not the exit code.

## Troubleshooting

| Symptom | Fix |
|---------|-----|
| `ssh -T` shows `Permission denied (publickey)` | SSH key not SSO-authorized. Redo step 5: [https://github.com/settings/keys](https://github.com/settings/keys) then Configure SSO then Authorize `sfdc-qbranch-emu` |
| `gh auth status` shows wrong account | Run `gh auth logout --hostname github.com`, then re-run the script |
| `ssh-keygen` prompt during `gh auth login` | Enter a passphrase or leave blank; both work |
| Browser does not open on headless Linux | Run `gh auth login --git-protocol ssh` without `--web` and follow the device-flow instructions in the terminal |
| `apt-get: command not found` on macOS | Script auto-selects brew on macOS; this should not occur |
