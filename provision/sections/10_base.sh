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

# Enable NTP time synchronization (needed on VirtualBox where the clock drifts across suspend/resume)
systemctl enable --now systemd-timesyncd
timedatectl set-ntp true
