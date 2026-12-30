#!/usr/bin/env bash

set -euo pipefail

###############################################################################
# Multimedia codecs from RPM Fusion
###############################################################################
# Fedora leaves out, or builds in reduced form, codecs covered by patents. This
# phase adds them from RPM Fusion:
#
#   ffmpeg                   - full FFmpeg (H.264, H.265, AAC), replacing
#                              Fedora's ffmpeg-free and its libraries
#   gstreamer1-plugins-*     - the same formats for GStreamer applications
#   mesa-va-drivers-freeworld - hardware video decoding on AMD GPUs; installs
#                              beside Fedora's Mesa, it does not replace it
#   intel-media-driver       - hardware video decoding on Intel, Broadwell on
#   libva-intel-driver       - the same for older Intel GPUs
#   libheif-freeworld        - HEIC photos, as taken by iPhones
#   pipewire-codec-aptx      - aptX for Bluetooth headphones
#
# NVIDIA is deliberately not covered.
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

echo "::group:: Install codecs"

# --allowerasing lets the full FFmpeg replace the ffmpeg-free libraries that
# Plasma pulls in.
dnf5 install -y --allowerasing \
	ffmpeg \
	gstreamer1-plugin-libav \
	gstreamer1-plugins-bad-freeworld \
	gstreamer1-plugins-ugly \
	libheif-freeworld \
	pipewire-codec-aptx

echo "::endgroup::"

echo "::group:: Install hardware video drivers"

dnf5 install -y \
	mesa-va-drivers-freeworld \
	intel-media-driver \
	libva-intel-driver

echo "::endgroup::"

echo "::group:: Remove RPM Fusion"

dnf5 remove -y rpmfusion-free-release rpmfusion-nonfree-release

echo "::endgroup::"
