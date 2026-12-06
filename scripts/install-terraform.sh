#!/usr/bin/env bash
# Installs Terraform into ~/bin. In Google Cloud Shell the home directory is
# persistent, so Terraform stays installed between sessions (apt installs don't).
set -euo pipefail
VERSION="${1:-1.17.3}"
mkdir -p "$HOME/bin"
cd "$(mktemp -d)"
curl -fsSLO "https://releases.hashicorp.com/terraform/${VERSION}/terraform_${VERSION}_linux_amd64.zip"
curl -fsSLO "https://releases.hashicorp.com/terraform/${VERSION}/terraform_${VERSION}_SHA256SUMS"
grep "linux_amd64.zip" "terraform_${VERSION}_SHA256SUMS" | sha256sum -c -
unzip -o -q "terraform_${VERSION}_linux_amd64.zip" -d "$HOME/bin"
# Cloud Shell ships a `terraform` placeholder that only prints install hints.
# Put ~/bin first and drop any function/alias placeholder for new shells.
if ! grep -q '# aui-devops terraform' "$HOME/.bashrc"; then
  cat >> "$HOME/.bashrc" <<'RC'
# aui-devops terraform
unset -f terraform 2>/dev/null; unalias terraform 2>/dev/null
export PATH="$HOME/bin:$PATH"
RC
fi
"$HOME/bin/terraform" version
echo 'Done. Now run:  source ~/.bashrc && hash -r && terraform version'
