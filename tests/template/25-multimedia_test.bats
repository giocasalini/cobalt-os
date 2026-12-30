#!/usr/bin/env bats
# Unit tests for build/25-multimedia.sh, with dnf5 and rpm stubbed.
#
# Run with: bats tests/template/25-multimedia_test.bats

REPO_ROOT="$(cd "$(dirname "${BATS_TEST_FILENAME}")/../.." && pwd)"
SCRIPT="${REPO_ROOT}/build/25-multimedia.sh"

setup() {
	STUB_BIN="${BATS_TEST_TMPDIR}/bin"
	export DNF5_LOG="${BATS_TEST_TMPDIR}/dnf5.log"
	mkdir -p "${STUB_BIN}"

	cat >"${STUB_BIN}/dnf5" <<'STUB'
#!/usr/bin/bash
printf '%s\n' "$*" >>"${DNF5_LOG}"
[[ -z "${DNF5_FAIL_ON:-}" || "$*" != *"${DNF5_FAIL_ON}"* ]]
STUB
	cat >"${STUB_BIN}/rpm" <<'STUB'
#!/usr/bin/bash
[[ "$*" == "-E %fedora" ]] && echo 45
STUB
	chmod +x "${STUB_BIN}/dnf5" "${STUB_BIN}/rpm"
	export PATH="${STUB_BIN}:${PATH}"
}

@test "25-multimedia: the Containerfile runs it between packages and cleanup" {
	[ -x "${SCRIPT}" ]
	run grep -oE '/ctx/build/(20|25|90)-[a-z-]+\.sh' "${REPO_ROOT}/Containerfile"
	[ "${lines[0]}" = "/ctx/build/20-packages-and-services.sh" ]
	[ "${lines[1]}" = "/ctx/build/25-multimedia.sh" ]
	[ "${lines[2]}" = "/ctx/build/90-cleanup.sh" ]
}

@test "25-multimedia: RPM Fusion follows the base image's Fedora version" {
	run bash "${SCRIPT}"
	[ "$status" -eq 0 ]
	mapfile -t calls <"${DNF5_LOG}"
	[[ "${calls[0]}" == *"/rpmfusion-free-release-45.noarch.rpm"* ]]
	[[ "${calls[0]}" == *"/rpmfusion-nonfree-release-45.noarch.rpm"* ]]
}

@test "25-multimedia: RPM Fusion is removed last" {
	run bash "${SCRIPT}"
	[ "$status" -eq 0 ]
	mapfile -t calls <"${DNF5_LOG}"
	[ "${calls[-1]}" = "remove -y rpmfusion-free-release rpmfusion-nonfree-release" ]
}

@test "25-multimedia: a codec that cannot be installed fails the build" {
	DNF5_FAIL_ON="gstreamer1-plugins-ugly" run bash "${SCRIPT}"
	[ "$status" -ne 0 ]
}
