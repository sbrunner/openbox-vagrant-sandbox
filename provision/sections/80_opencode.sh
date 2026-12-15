#!/usr/bin/env bash
set -euo pipefail

# OpenCode V2: the npm package is @opencode/cli (V1 was opencode-ai). Both provide the
# `opencode` command and must not coexist, so remove a package-managed V1 first.
# The postinstall links the platform binary from the @opencode/cli-linux-x64 optional
# dependency; the install must not run with scripts ignored.
# See ./opencode.md for the V1 -> V2 migration notes (config, plugins, sessions).
opencode_cli_version="2.5.1"
npm uninstall -g opencode-ai
# --ignore-scripts=false: this fleet's ~/.npmrc files set ignore-scripts=true, and npm
# would then skip the postinstall and leave only the placeholder script as binary.
npm install -g --ignore-scripts=false "@opencode/cli@${opencode_cli_version}"
# Fail the section loudly instead of shipping a VM without the command: npm rolls the
# install back when postinstall errors, which otherwise only shows up as command not found.
command -v opencode >/dev/null || {
  echo "opencode not on PATH after install (npm prefix: $(npm config get prefix))" >&2
  exit 1
}
opencode --version

# Mozilla CQ: upstream integration is the release CLI plus `cq install --target opencode`.
# Skipped when the opencode config already defines a cq MCP server (e.g. provided by a
# mounted configuration), because `cq install` would rewrite those host-owned files.
if ! grep -q '"cq"' /home/vagrant/.config/opencode/opencode.json 2>/dev/null; then
  if ! command -v cq >/dev/null 2>&1; then
    cq_version="0.20.1"
    cq_sha256="2fe723fa3f07a3575c9f3c6df6e58a883483d41d740f05ba95b0b50441b29efd"
    curl -fsSL -o /tmp/cq.tar.gz \
      "https://github.com/mozilla-ai/cq/releases/download/cli%2Fv${cq_version}/cq_Linux_x86_64.tar.gz"
    echo "${cq_sha256}  /tmp/cq.tar.gz" | sha256sum -c -
    tar -xzf /tmp/cq.tar.gz -C /usr/local/bin cq
    rm -f /tmp/cq.tar.gz
  fi
  su - vagrant -c 'cq install --target opencode'
fi
