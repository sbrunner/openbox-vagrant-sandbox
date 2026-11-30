#!/usr/bin/env bash
set -euo pipefail

install -m 0755 -d /etc/apt/keyrings
if [ ! -f /etc/apt/keyrings/nodesource.gpg ]; then
  curl -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key | gpg --dearmor -o /etc/apt/keyrings/nodesource.gpg
  chmod a+r /etc/apt/keyrings/nodesource.gpg
fi

echo \
  "deb [signed-by=/etc/apt/keyrings/nodesource.gpg] https://deb.nodesource.com/node_24.x nodistro main" \
  >/etc/apt/sources.list.d/nodesource.list

apt-get update
# NodeSource's nodejs bundles npm and declares Conflicts: npm (the Ubuntu package, a leftover of
# the distro nodejs 18); purge it and its orphaned node-* libraries before upgrading nodejs.
if dpkg -s npm >/dev/null 2>&1; then
  apt-get purge -y npm
  apt-get autoremove -y --purge
fi
apt-get install -y --no-install-recommends nodejs

NVM_VERSION="v0.40.3"
if [ ! -d /home/vagrant/.nvm ]; then
  sudo -u vagrant bash -c "curl -fsSL https://raw.githubusercontent.com/nvm-sh/nvm/${NVM_VERSION}/install.sh | bash"
fi

if ! grep -q '# init node/npm' /home/vagrant/.bashrc; then
cat <<'EOF' >>/home/vagrant/.bashrc

# init node/npm
export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && . "$NVM_DIR/nvm.sh"
[ -s "$NVM_DIR/bash_completion" ] && . "$NVM_DIR/bash_completion"
export PATH=${HOME}/.npm_local/bin/:${PATH}
if command -v npm >/dev/null 2>&1; then
  source <(npm completion)
fi
EOF
fi

# Self-heal: an earlier version appended `export PATH="$NVM_BIN:$PATH"` with NVM_BIN undefined,
# which prepends an empty entry (the cwd) to PATH. Drop the line if present.
sed -i '/export PATH="\$NVM_BIN:\$PATH"/d' /home/vagrant/.bashrc

if ! command -v bun >/dev/null 2>&1; then
  su - vagrant -c 'curl -fsSL https://bun.sh/install | bash'
fi

if ! grep -q 'BUN_INSTALL' /home/vagrant/.profile; then
  cat <<'EOF' >>/home/vagrant/.profile
export BUN_INSTALL="$HOME/.bun"
export PATH="$BUN_INSTALL/bin:$PATH"
EOF
fi
