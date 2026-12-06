#!/usr/bin/env bash
# Installs Terraform into ~/bin. In Google Cloud Shell the home directory is
# persistent, so Terraform stays installed between sessions (apt installs don't).
set -euo pipefail
VERSION="${1:-1.14.1}"
mkdir -p "$HOME/bin"
cd "$(mktemp -d)"
curl -fsSLO "https://releases.hashicorp.com/terraform/${VERSION}/terraform_${VERSION}_linux_amd64.zip"
curl -fsSLO "https://releases.hashicorp.com/terraform/${VERSION}/terraform_${VERSION}_SHA256SUMS"
grep "linux_amd64.zip" "terraform_${VERSION}_SHA256SUMS" | sha256sum -c -
unzip -o -q "terraform_${VERSION}_linux_amd64.zip" -d "$HOME/bin"
grep -q 'HOME/bin' "$HOME/.bashrc" || echo 'export PATH="$HOME/bin:$PATH"' >> "$HOME/.bashrc"
"$HOME/bin/terraform" version
echo 'Done. Run: export PATH="$HOME/bin:$PATH"  (new terminals pick it up automatically)'
