# cobalt-os

A Linux desktop based on [Fedora Kinoite](https://fedoraproject.org/atomic-desktops/kinoite/)
45, Fedora's atomic KDE Plasma desktop, with multimedia codecs, Tailscale and
Homebrew already set up. The whole system is one
[bootc](https://containers.github.io/bootc/) image: it updates in the background,
and you can go back to the previous version if an update goes wrong.

> **Status:** in testing. Only `:stable-testing` is published so far; the first
> `:stable` image arrives with the first [promotion](#releases).

## Install

On a computer that already runs a Fedora Atomic desktop, preferably Kinoite so
that no GNOME settings are left behind, switch to the image and restart:

```bash
sudo bootc switch --transport registry ghcr.io/giocasalini/cobalt-os:stable-testing
sudo systemctl reboot
```

To return to the system you had before, run `sudo bootc rollback` and restart.

There is no ready-made ISO to download. You can build one yourself; see
[Build and test locally](#build-and-test-locally).

### First boot

The first boot unpacks Homebrew and installs the Flatpak apps. The apps need a
network connection, so if they are missing, connect and restart. Check progress
with `systemctl status brew-setup.service` and
`systemctl status flatpak-preinstall.service`.

### Commands

Run `ujust` to list every command. The ones defined in this repository are:

```bash
ujust install-default-apps    # Homebrew: the default Brewfile
ujust install-dev-tools       # Homebrew: the development Brewfile (empty for now)
ujust configure-dev-groups    # add yourself to the docker and libvirt groups
ujust install-config          # re-apply the image defaults, backing up yours
```

## What's in the image

### Added Packages (Build-time)

- `just`, `gum`, `fzf`, `jq` and `uupd`, for `ujust` and automatic updates
- `fuse` and `fuse-libs` (FUSE 2), so that older AppImages start
- Multimedia codecs and drivers from RPM Fusion (`build/25-multimedia.sh`): full
  FFmpeg and GStreamer plugins, hardware video decoding on AMD and Intel GPUs,
  HEIC photos and aptX Bluetooth audio
- `tailscale`, from Tailscale's own repository; run `sudo tailscale up` once to
  join your tailnet
- `steam`, `lutris`, `gamescope` and `mangohud`, for gaming
  (`build/35-gaming.sh`); Steam comes from RPM Fusion

### Added Applications (Runtime)

- **CLI tools (Homebrew)**: `onedrive-cli`, the OneDrive sync client, and
  `distrobox`, which runs other Linux distributions in containers; run
  `ujust install-default-apps` to install them, then `onedrive` to sign in
- **GUI apps (Flatpak)**: Flatseal, ONLYOFFICE, Remmina, Discord, Bottles and
  DistroShelf (a graphical manager for Distrobox), installed on first boot

### Removed or Disabled

- Bluefin's Chairlift and Report apps, which `projectbluefin/common` would
  otherwise add (excluded in `build/10-overlay.sh`)
- NVIDIA drivers are not included

### Services

- `uupd` updates the system on a schedule; laptops update when on AC power
- `tailscaled.service` and `podman.socket` are enabled at boot
- Homebrew updates itself and its packages on a timer

> Update this section whenever you add or remove a package, app, or service.

## How it is built

The image is assembled from shared OCI layers, the way Bluefin and Aurora are:

- **Base** — `quay.io/fedora-ostree-desktops/kinoite`, chosen on the
  `Containerfile`'s `FROM` line
- **Shared runtime** — [`projectbluefin/common`](https://github.com/projectbluefin/common),
  for `ujust`, first-boot setup and the update policy
- **Homebrew** — [`ublue-os/brew`](https://github.com/ublue-os/brew)
- **Everything else** — `build/` and `custom/` in this repository

GitHub Actions builds, signs and publishes the image on every push to `main`, and
checks every pull request first. Renovate looks for updates to the pinned images
and actions every six hours. Images older than 90 days are deleted, except the
current `:stable` and `:stable-testing`.

## Customize

Where to add things:

- **System packages** — `build/20-packages-and-services.sh` ([guide](build/README.md));
  software from another repository gets its own script, like `build/30-tailscale.sh`
- **CLI tools** — `custom/brew/` ([guide](custom/brew/README.md))
- **GUI apps** — `custom/flatpaks/` ([guide](custom/flatpaks/README.md))
- **Commands** — `custom/ujust/` ([guide](custom/ujust/README.md))

[The `customize` skill](.agents/skills/customize/SKILL.md) decides which of
those a given package belongs in.

The `FROM` line in the `Containerfile` is the only place the base is chosen.
`just build` reads the image name and tag from it, and the Fedora version comes
from the base image itself.

## Releases

| Branch   | Image tag         | Audience                       |
| -------- | ----------------- | ------------------------------ |
| `main`   | `:stable-testing` | Testers and release candidates |
| `stable` | `:stable`         | Production                     |

Merging to `main` publishes `:stable-testing`. The promotion PR, opened weekly
on Tuesdays (or by dispatching `promote-main-to-stable.yml`), publishes
`:stable` when merged. Promotion verifies the cosign signature on the
testing image before it reports ready, and refuses to promote at all once `main`
has moved past the commit the promotion PR was built from.

> **Known gap:** the promotion gate checks the digest and the signature only. It
> runs no end-to-end tests, so `release/ready` means "signed and unmodified",
> not "functionally validated".

## Image signing

Images are signed with keyless OIDC via Cosign and GitHub Actions. There is no
key to generate or store.

```bash
cosign verify \
  --certificate-identity-regexp="https://github.com/giocasalini/cobalt-os/.github/workflows/" \
  --certificate-oidc-issuer="https://token.actions.githubusercontent.com" \
  ghcr.io/giocasalini/cobalt-os:stable-testing
```

Unsigned images fail the promotion gate, so `main → stable` reports
`release/blocked` until signing is restored.

### Where the signature is checked

**In CI, on the way to `:stable` — and not verified on the device.** The
promotion gate is the only enforcement point. An installed system pulls its
updates over an unverified transport (`image-info.json`'s `image-ref` is
`ostree-unverified-image:docker://…`), so `bootc upgrade` does not check the
cosign signature.

That is a deliberate statement of what the image can actually do, not an
oversight. Device-side verification runs through
`/etc/containers/policy.json`, which matches a keyless Fulcio certificate on
`subjectEmail` only — mandatory and exact. A GitHub Actions certificate
identifies its workflow in a URI SAN and carries no email, so no policy entry
can match it, and the inherited policy's `""` catch-all
(`insecureAcceptAnything`) would accept the image regardless. A signed-looking
`image-ref` here would verify nothing while implying it verified something.

Making updates verify on the device means signing with a key the policy can
name: publish with a cosign keypair, merge a `sigstoreSigned` scope for your
namespace into the inherited policy (with `jq`, during
[`build/10-overlay.sh`](build/10-overlay.sh) — never by shipping a whole
`policy.json` through `custom/files/`, which freezes every scope you inherited),
add a `registries.d` entry with `use-sigstore-attachments: true` for it, and
flip `IMAGE_REF` back to `ostree-image-signed:`. Validate that on a real
install before shipping it: a scope that does not match turns `bootc upgrade`
into a hard refusal. `tests/contract/image-signing_test.bats` holds the two
sides together, so changing one without the other fails the suite.

## Build and test locally

You need Linux with Podman and [`just`](https://just.systems/), and a few tens of
GB of free disk space.

```bash
just build            # build the container image
just build-qcow2      # turn it into a QCOW2 virtual disk
just run-vm-qcow2     # boot the disk in a VM (QEMU, or a browser console when QEMU is not installed)
just build-iso        # build an installer ISO
just test-unit        # run the test suite
```

The virtual disk is written to `output/qcow2/disk.qcow2`, so you can also import
it into GNOME Boxes or virt-manager. The installer ISO has not been tested yet.

## Troubleshooting

[The `troubleshooting` skill](.agents/skills/troubleshooting/SKILL.md) covers
build, CI, and runtime failures symptom-first. The two most common first-boot
surprises:

- **No Flatpaks.** `flatpak-preinstall.service` needs a network connection and
  reports success even when it cannot reach Flathub, so a first boot before
  Wi-Fi is configured installs nothing. Reboot once you are online.
- **No `brew`.** `brew-setup.service` unpacks Homebrew on first boot; check its
  status before reaching for a reinstall.

## Learn more

- [Fedora Kinoite](https://fedoraproject.org/atomic-desktops/kinoite/)
- [bootc](https://containers.github.io/bootc/)
- [Universal Blue](https://universal-blue.org/) and its
  [Discord](https://discord.gg/WEu6BdFEtp)
- [Project Bluefin](https://projectbluefin.io/), whose
  [finpilot](https://github.com/projectbluefin/finpilot) template this repository
  started from

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). The code is under the
[Apache 2.0 license](LICENSE).
