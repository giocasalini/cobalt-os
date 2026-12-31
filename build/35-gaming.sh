#!/usr/bin/env bash

set -euo pipefail

###############################################################################
# Gaming: Steam, Lutris, gamescope and MangoHud
###############################################################################
# Fedora packages Lutris, gamescope and MangoHud. Steam is proprietary, so it
# comes from RPM Fusion's nonfree repository.
#
#   steam     - Valve's client; brings the 32-bit graphics libraries that it and
#               older games need, and udev rules for game controllers
#   lutris    - launcher for games from other stores; downloads its own Wine
#   gamescope - runs a game in its own compositor, for scaling and frame limits
#   mangohud  - performance overlay; the i686 build covers 32-bit games, which
#               cannot load the 64-bit one
#
# RPM Fusion's release packages are removed again at the end, so the image
# ships no live third-party source. The removal matters: from Fedora 45 their
# .repo files live in /usr/share/dnf5/repos.d, where 90-cleanup.sh does not
# disable them; it only fails the build if one is still enabled.
###############################################################################

echo "::group:: Enable RPM Fusion"

fedora_version="$(rpm -E %fedora)"
dnf5 install -y \
	"https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-${fedora_version}.noarch.rpm" \
	"https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-${fedora_version}.noarch.rpm"

echo "::endgroup::"

echo "::group:: Install gaming packages"

# Name both MangoHud architectures: with a bare "mangohud" beside the i686 build,
# dnf5 counts the 32-bit package as enough and leaves the 64-bit one out.
dnf5 install -y steam lutris gamescope mangohud.x86_64 mangohud.i686

echo "::endgroup::"

echo "::group:: Remove RPM Fusion"

dnf5 remove -y rpmfusion-free-release rpmfusion-nonfree-release

echo "::endgroup::"
