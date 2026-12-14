#!/bin/bash
# Install Acclimatize on the hermes box (Memory Dreaming Upgrade Phase 4). Idempotent.
# Run: sudo bash ~/install/acclimatize/install.sh
set -euo pipefail
[ "$(id -u)" -eq 0 ] || { echo "run with sudo"; exit 1; }
SRC=$(cd "$(dirname "$0")" && pwd)
REPO="<gh-owner>/<vault-repo>"   # EDIT ME
U=acclimatize
as_u() { sudo -u $U -H "$@"; }

echo "== 1/7 gitleaks"
command -v gitleaks >/dev/null || DEBIAN_FRONTEND=noninteractive apt-get -o Acquire::ForceIPv4=true install -y -q gitleaks >/dev/null
gitleaks version >/dev/null 2>&1 && echo "gitleaks ok"

echo "== 2/7 user and folders"
id $U >/dev/null 2>&1 || useradd -m -s /bin/bash $U
chmod 750 /home/$U
install -d -o root -g root -m 755 /opt/acclimatize
install -o root -g root -m 644 $SRC/prompt.md $SRC/mcp.json $SRC/settings.json /opt/acclimatize/
install -o root -g root -m 755 $SRC/run.sh /opt/acclimatize/run.sh
install -d -o $U -g $U -m 750 /srv/acclimatize /srv/acclimatize/state
install -d -o root -g $U -m 750 /etc/acclimatize

echo "== 3/7 Claude Code for $U (official installer)"
if [ ! -x /home/$U/.local/bin/claude ]; then
  as_u bash -c 'curl -fsSL https://claude.ai/install.sh | bash' >/dev/null
fi
as_u /home/$U/.local/bin/claude --version

echo "== 4/7 GitHub token"
if [ ! -s /etc/acclimatize/github-token ]; then
  cat <<'EOF'
Create it at github.com → your photo → Settings → Developer settings → Personal access tokens →
Fine-grained tokens → Generate new token:
  name: acclimatize   expiration: 366 days (Custom)
  Repository access: Only select repositories → <vault-repo>
  Permissions → Repository: Contents = Read and write, Pull requests = Read and write
Generate, copy it, and paste it below (nothing shows as you paste).
EOF
  read -rsp "GitHub token: " T; echo
  # Real check: list PRs (needs the token to see the repo). Push/PR rights are tested by the seeded run.
  GH_TOKEN="$T" gh pr list -R "$REPO" --limit 1 >/dev/null 2>&1 || { echo "That token can't read $REPO. Nothing saved."; exit 1; }
  umask 027; printf '%s' "$T" > /etc/acclimatize/github-token; unset T
  chown root:$U /etc/acclimatize/github-token; chmod 640 /etc/acclimatize/github-token
fi
echo "github token ok"

echo "== 5/7 Claude sign-in"
echo "Sign in once as the acclimatize user: pick a theme, choose your Claude account, open the link, paste the code, then /exit."
read -rp "Press Enter to start... " _
sudo -u $U -i /home/$U/.local/bin/claude
echo "claude check: $(sudo -u $U -i /home/$U/.local/bin/claude -p "Reply with exactly: OK" --model haiku 2>&1 | tail -1)"

echo "== 6/7 vault checkout"
as_u git config --global credential.https://github.com.helper '!gh auth git-credential'
if [ ! -d /srv/acclimatize/vault/.git ]; then
  sudo -u $U -H GH_TOKEN="$(cat /etc/acclimatize/github-token)" git clone -q "https://github.com/$REPO.git" /srv/acclimatize/vault
fi
ls -d /srv/acclimatize/vault/main /srv/acclimatize/vault/agents

echo "== 7/7 timers (nightly 03:13, weekly Sunday 04:13,)"
install -m 644 $SRC/systemd/acclimatize-*.service $SRC/systemd/acclimatize-*.timer /etc/systemd/system/
systemctl daemon-reload
systemctl enable --now acclimatize-nightly.timer acclimatize-weekly.timer >/dev/null
systemctl list-timers --no-pager | grep acclimatize
echo ACCLIMATIZE_INSTALL_DONE
