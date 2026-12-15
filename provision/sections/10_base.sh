#!/usr/bin/env bash
set -euo pipefail

apt-get update
apt-get install -y --no-install-recommends \
  apt-transport-https \
  bash-completion \
  build-essential \
  ca-certificates \
  curl \
  git \
  gnupg \
  jq \
  lsb-release \
  make \
  software-properties-common \
  unzip \
  vim \
  xauth \
  xclip \
  zip

# Enable NTP time synchronization (needed on VirtualBox where the clock drifts across suspend/resume).
# Not every Ubuntu image ships systemd-timesyncd (newer boxes carry chrony instead), so use the
# unit that exists and fall back to installing chrony; failing here would abort the whole base
# section for a mere time-sync detail.
if systemctl cat systemd-timesyncd.service >/dev/null 2>&1; then
  systemctl enable --now systemd-timesyncd
  timedatectl set-ntp true
else
  apt-get install -y --no-install-recommends chrony
  systemctl enable --now chrony
fi
