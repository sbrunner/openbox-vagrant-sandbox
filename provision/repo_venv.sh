#!/usr/bin/env bash
# Build each repository's Python venv on the guest's LOCAL disk (ext4) and expose it as a
# symlink at <repo>/.venv. Never create a venv inside a VirtualBox shared folder (vboxsf):
# vboxsf's rename() returns success but corrupts the moved subtree, so any pip operation that
# REPLACES a package (install/upgrade/--force-reinstall) half-migrates the venv and breaks it.
#
# Usage:
#   repo_venv.sh REPO_PATH [REPO_PATH ...]
#
# For each repo containing requirements.txt:
#   - create /home/vagrant/venvs/<slug>-<hash> if absent, pip install --only-binary the pins,
#   - make <repo>/.venv a symlink to it (moving aside any pre-existing real directory).
#
# Idempotent and safe to run on every `vagrant reload`. Run as the vagrant user (privileged: false).
set -euo pipefail

VENV_ROOT="/home/vagrant/venvs"

die() { echo "repo_venv: $*" >&2; exit 1; }

if [ "$#" -lt 1 ]; then
  die "usage: repo_venv.sh REPO_PATH [REPO_PATH ...]"
fi

mkdir -p "${VENV_ROOT}"

slugify() {
  local path="$1"
  local base
  base="$(basename "${path}")"
  # lowercase, non [a-z0-9-] -> '-', then prepend a short path hash for uniqueness.
  local slug
  slug="$(printf '%s' "${base}" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9-]+/-/g; s/^-+|-+$//g')"
  [ -n "${slug}" ] || slug="repo"
  local hash
  hash="$(printf '%s' "${path}" | sha1sum | cut -c1-8)"
  printf '%s-%s' "${slug}" "${hash}"
}

link_repo_venv() {
  local repo="$1"
  local venv="$2"
  local link="${repo}/.venv"

  # Already a correct symlink? done.
  if [ -L "${link}" ] && [ "$(readlink -f "${link}")" = "$(readlink -f "${venv}")" ]; then
    echo "repo_venv: ${link} already -> ${venv}"
    return 0
  fi

  # A real directory here means a venv was built on the (likely vboxsf) share: move it aside.
  if [ -d "${link}" ] && [ ! -L "${link}" ]; then
    local backup="${link}.vboxsf-backup.$(date +%s)"
    echo "repo_venv: moving on-share venv ${link} -> ${backup} (do NOT rebuild here)"
    mv "${link}" "${backup}"
  elif [ -e "${link}" ] || [ -L "${link}" ]; then
    rm -f "${link}"
  fi

  ln -s "${venv}" "${link}"
  echo "repo_venv: ${link} -> ${venv}"
}

build_venv() {
  local repo="$1"
  local reqs="${repo}/requirements.txt"
  [ -f "${reqs}" ] || { echo "repo_venv: no requirements.txt in ${repo}, skipping"; return 0; }

  local venv
  venv="${VENV_ROOT}/$(slugify "${repo}")"

  if [ ! -x "${venv}/bin/python3" ]; then
    echo "repo_venv: creating ${venv} on local disk"
    /usr/bin/python3 -m venv "${venv}"
    # Never --upgrade/--force-reinstall pip (that replaces files = the vboxsf trap; here it is
    # a fresh local venv, but keep the same discipline): install the pins in one pass.
    "${venv}/bin/python3" -m pip install --only-binary=:all: --no-cache-dir -r "${reqs}"
  else
    echo "repo_venv: ${venv} exists; leaving it (rm -rf it to rebuild)"
  fi

  link_repo_venv "${repo}" "${venv}"
}

for repo in "$@"; do
  repo="${repo%/}"
  [ -d "${repo}" ] || die "repo path does not exist (not mounted yet?): ${repo}"
  build_venv "${repo}"
done

echo "repo_venv: done."
