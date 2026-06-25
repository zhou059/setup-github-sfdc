#!/usr/bin/env bash
set -euo pipefail

ORG="sfdc-qbranch-emu"
HOST="github.com"
KEYS_URL="https://github.com/settings/keys"

log() {
  printf '\n==> %s\n' "$*"
}

die() {
  printf 'ERROR: %s\n' "$*" >&2
  exit 1
}

have() {
  command -v "$1" >/dev/null 2>&1
}

install_git() {
  if have git; then
    git --version
    return
  fi

  log "Installing git"
  case "$(uname -s)" in
    Darwin)
      have brew || die "Homebrew is required on macOS. Install brew, then re-run this script."
      brew install git
      ;;
    Linux)
      have apt-get || die "This Linux installer supports Ubuntu/Debian with apt-get."
      sudo apt-get update
      sudo apt-get install -y git
      ;;
    *)
      die "Unsupported OS: $(uname -s)"
      ;;
  esac

  git --version
}

install_gh() {
  if have gh; then
    gh --version
    return
  fi

  log "Installing GitHub CLI"
  case "$(uname -s)" in
    Darwin)
      have brew || die "Homebrew is required on macOS. Install brew, then re-run this script."
      brew install gh
      ;;
    Linux)
      have apt-get || die "This Linux installer supports Ubuntu/Debian with apt-get."
      sudo apt-get update
      sudo apt-get install -y curl
      curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg |
        sudo dd of=/usr/share/keyrings/githubcli-archive-keyring.gpg
      sudo chmod go+r /usr/share/keyrings/githubcli-archive-keyring.gpg
      echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" |
        sudo tee /etc/apt/sources.list.d/github-cli.list >/dev/null
      sudo apt-get update
      sudo apt-get install -y gh
      ;;
    *)
      die "Unsupported OS: $(uname -s)"
      ;;
  esac

  gh --version
}

ensure_gh_auth() {
  if gh auth status --hostname "$HOST" >/dev/null 2>&1; then
    log "GitHub CLI is already authenticated"
    gh auth status --hostname "$HOST"
    return
  fi

  log "Starting GitHub CLI SSH auth"
  gh auth login --hostname "$HOST" --git-protocol ssh --web
  gh auth status --hostname "$HOST"
}

ensure_read_org_scope() {
  log "Checking GitHub token scopes"

  local scopes
  scopes="$(gh auth status --hostname "$HOST" --show-token-scopes 2>&1 || true)"
  printf '%s\n' "$scopes"

  if printf '%s\n' "$scopes" | grep -Eq '(^|[ ,])read:org([ ,]|$)'; then
    log "read:org scope is already present"
    return
  fi

  log "Requesting read:org scope"
  gh auth refresh --hostname "$HOST" --scopes read:org
}

prompt_sso_authorization() {
  log "Authorize the SSH key for ${ORG}"
  cat <<EOF
Open this page:
  ${KEYS_URL}

For the SSH key created or used by GitHub CLI:
  1. Click "Configure SSO".
  2. Click "Authorize" for ${ORG}.

GitHub does not expose an API for this SAML SSO key authorization step, so it must be done manually.
EOF
  read -r -p "Press Enter after authorizing the key for ${ORG}..."
}

verify_ssh() {
  log "Testing SSH authentication to GitHub"

  local output
  set +e
  output="$(ssh -T "git@${HOST}" 2>&1)"
  set -e

  printf '%s\n' "$output"

  if printf '%s\n' "$output" | grep -q "successfully authenticated"; then
    printf '\nPASS: SSH authentication to GitHub succeeded.\n'
    return
  fi

  die "SSH authentication did not succeed. If you see Permission denied, authorize the SSH key for ${ORG} at ${KEYS_URL}, then re-run this script."
}

main() {
  log "Step 1 - git"
  install_git

  log "Step 2 - gh"
  install_gh

  log "Step 3 - auth login"
  ensure_gh_auth

  log "Step 4 - read:org scope"
  ensure_read_org_scope

  log "Step 5 - SSO authorize"
  prompt_sso_authorization

  log "Step 6 - SSH test"
  verify_ssh
}

main "$@"
