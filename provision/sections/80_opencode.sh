#!/usr/bin/env bash
set -euo pipefail

npm install -g opencode-ai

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
