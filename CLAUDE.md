# jamie-os

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

jamie-os is a custom bootc image built from the Universal Blue [image template](https://github.com/ublue-os/image-template). It is Fedora Atomic with the COSMIC desktop, finished with some of Bluefin's flavour: a curated set of Flatpaks, Homebrew, and `ujust` recipes for building the image, switching to new builds and trying out other Universal Blue images in virtual machines. GitHub Actions builds the image, signs it with cosign and publishes it to `ghcr.io/jroxendale/jamie-os`.

## What belongs here and what belongs in the dotfiles

This repository covers the system as a whole: packages, services, system-wide configuration under `/usr` and `/etc`, and `ujust` recipes. Configuration that lives in a user's home folder, such as dotfiles and the files that programs keep in `~/.config`, belongs in a separate `dotfiles` repository managed with [chezmoi](https://www.chezmoi.io/). When something could live in either place, it goes in the dotfiles, unless every user of the image needs it or it needs root access.

## Status

The repository is still close to the original template. The roadmap below is in rough order, and should be updated as each item is completed.

1. **Identity.** Done. `image-template.env` names the image and its organisation, and `disk_config/iso.toml` points at it.
2. **Base image.** Done. The `Containerfile` starts from Fedora COSMIC Atomic, `quay.io/fedora-ostree-desktops/cosmic-atomic`, pinned to a Fedora release. That image has no `latest` or `stable` tag, so the image moves to a new Fedora release only when the tag is changed by hand. Move it to each new release, such as 46, a few weeks after Fedora publishes it, rather than waiting for the old one to reach end of life. When working on the image, check whether a newer release than the pinned one is out, and mention it if so.
3. **Universal Blue tools.** Fedora's image includes none of Universal Blue's additions, so add `ujust` and the Universal Blue just recipes, automatic updates, distrobox, and the other Bluefin essentials worth having.
4. **Steam.** Install Steam in the image with `dnf5`. Steam is not in Fedora's own repositories, so the build must first enable the RPM Fusion free and nonfree repositories, which Fedora's image does not include.
5. **Flatpaks.** Ship a list of Flatpaks in the image and install them on first boot, using a systemd unit or a `ujust` recipe as Bluefin does.
6. **Homebrew.** Set up Homebrew as Bluefin does, and ship a Brewfile of command-line tools.
7. **Custom `ujust` recipes.** Add recipes to build this image locally, to switch to a local or published build, and to start virtual machines running this image or other Universal Blue images.
8. **Dotfiles.** Make sure chezmoi is available, and add a recipe that initialises it from the `dotfiles` repository.
9. **README and Artifact Hub.** Replace the template's tutorial with a short README that explains what the image is, how to switch to it and how to verify its signature. Then list the image on [Artifact Hub](https://artifacthub.io/): register it, put the repository ID in `artifacthub-repo.yml` with no email address, and publish that file to the registry under the `artifacthub.io` tag, which is where Artifact Hub reads it. Keep the `io.artifacthub.*` labels in the `Justfile` until then.
10. **Multi-architecture.** Build the image for arm64 as well as x86_64, so that it runs at native speed in virtual machines on Apple Silicon. Fedora COSMIC Atomic is published for both architectures under the same tag. `build.yml` needs to build on both architectures, then publish and sign one tag that covers both, following the way Bluefin does it. Steam is available only for x86_64, so `build.sh` must skip RPM Fusion and Steam on arm64, and some Flatpaks may also be missing there. The arm64 build is for testing: it does not replace testing the x86_64 image on real hardware.
11. **Disk images.** Build a qcow2 disk and an ISO and test both in a virtual machine before installing on real hardware.
12. **Upstream tracking.** Template changes are rare, and copying the occasional one across by hand is easy, so the best way to keep up with the template is still undecided. Explore it once the image is further along. Whatever is chosen should keep this repository's history to its own commits and bring in only the changes that matter to this image.

Someday, well after the COSMIC image is finished, this repository might grow into one that builds several variants of the same customisations on different bases, such as Bluefin or Bazzite as well as COSMIC. Nothing should be built for that yet, but it is the reason for the separation described under "Making changes to the image".

## Layout

The `Containerfile` copies `build_files/` and `system_files/` into a scratch build context, starts from the base image, runs `build_files/build.sh` and finishes with `bootc container lint`. Everything else in the repository either supports that build or turns its output into disk images.

- `build_files/build.sh` installs packages and enables services. It runs with `set -ouex pipefail`. The build files are mounted at `/ctx` during the build, so they never end up in the image.
- `system_files/` mirrors the image's file system and is copied over `/` at build time.
- `image-template.env` holds the image's name, organisation and labels, which the `Justfile` and the workflows read.
- `Justfile` contains the recipes for building, rechunking and tagging the image, and for building and running disk images. The workflows use it too.
- `.github/workflows/build.yml` builds the image for every push to `main`, for every pull request and daily at 10:05 UTC, but pushes and signs it only for `main`.
- `.github/workflows/build-disk.yml` builds qcow2 and ISO disk images when run by hand.
- `disk_config/` holds the bootc-image-builder configuration.

## Making changes to the image

Install RPM packages with `dnf5 install -y` in `build.sh`. If a package comes from a COPR, one of Fedora's community package repositories, disable the COPR again in the same script, so that the finished image does not keep pulling updates from it. Configuration files belong in `system_files/usr/` or `system_files/etc/` rather than being written out by `build.sh`.

`/var` and `/home` are not part of the image, so anything that lives there, such as Flatpaks and Homebrew, cannot be installed during the build. Instead, the image ships a systemd unit or `ujust` recipe that installs it on first boot.

When Bluefin or another Universal Blue image has already solved a problem, copy its approach rather than inventing a new one, and note which upstream file it came from. Put customisations in files that the template does not have, such as `system_files/` and new scripts in `build_files/`, and keep edits to the template's own files (the `Containerfile`, `Justfile`, workflows and `disk_config/`) small, so that changes to the template remain easy to bring in. The exception is template code that does nothing for this image, which is removed rather than kept for the sake of a small diff. For the same reason, `ujust` recipes for the installed system belong in `system_files/`, not in this repository's `Justfile`. `RUN bootc container lint` must stay the last step of the `Containerfile`.

Keep customisations that would suit any desktop, such as the Flatpak list, the Homebrew setup and general `ujust` recipes, in their own files, apart from anything specific to COSMIC, and name the COSMIC-specific files clearly.

Comments should explain why something is done, not repeat what the code says. Many of the template's comments are tutorials written for the template rather than for this image. When editing a file, keep a template comment only if it still fits this image; otherwise rewrite it to describe this image, or remove it. Comments above `Justfile` recipes must stay, because `just --list` shows them as each recipe's description.

## Building and checking

There is no test suite. The build in GitHub Actions is the real test, and `bootc container lint` catches many problems with the image.

This repository may be edited on machines that cannot build the image, so check for a Linux host with `podman` and `just` before relying on a local build, and do not install either unless asked. On a host that can build, `just rebuild-qcow2` builds the image and a fresh qcow2 disk, and `just run-vm-qcow2` boots that disk in a QEMU container viewed through the browser. `run-vm-qcow2` builds a disk only when `output/` has none, so without a rebuild it boots an old disk that lacks the latest changes.

Some checks work on any machine. Run `bash -n` on every shell script you edit, and `shellcheck` too if it is installed; `just lint` runs it on every script. Check the syntax of TOML, YAML and JSON files before committing. `just check` checks the syntax of the `Justfile`, and the build workflow runs it first.

Pull requests are built without being pushed or signed, which makes a pull request a safe way to test a change. After pushing, follow the build with `gh run list`. If the GitHub CLI is not yet pointed at this repository, run `gh repo set-default jroxendale/jamie-os` first.

## Known issues

These problems are known and deliberately left alone for now, so do not fix them unless asked. When one is fixed, remove its entry in the same commit.

- The `anaconda-iso` disk build has been failing because of a bug in bootc-image-builder, tracked in [osbuild/image-builder#2866](https://github.com/osbuild/image-builder/issues/2866) and fixed by [osbuild/image-builder#2904](https://github.com/osbuild/image-builder/pull/2904). The qcow2 build is unaffected. Check whether the fix has been released before working on ISOs.
- `.github/workflows/build-disk.yml` uses `osbuild/bootc-image-builder-action`, which is deprecated in favour of [osbuild/image-builder-action](https://github.com/osbuild/image-builder-action). It still works, but prints a deprecation warning on each run. The replacement takes different inputs and may not support every feature, so migrate when working on disk images (roadmap item 11), and check whether the move also resolves the `anaconda-iso` bug above.

## Signing, pushing and upstream

`cosign.pub` is committed. The matching private key is stored as the `SIGNING_SECRET` repository secret, and `cosign.key` is listed in `.gitignore`. Never create, read or commit a private key in this repository, and never print the secret.

Every push to `main` publishes a new signed image that installed systems will update to, so ask before pushing to `main`, and never force push without asking. Upstream repositories, meaning `ublue-os/image-template`, Bluefin and the other Universal Blue projects, are for reading only: never push to them or open issues or pull requests there.

## Commits

Commit little and often, one logical change per commit, however small. A change of a line or two that affects behaviour deserves its own commit, while a single change should not be spread across several commits. When unrelated changes are ready at the same time, commit them separately, so that each title describes exactly what its commit did.

Run `git pull` before committing, so that new commits land on top of anything already merged on GitHub, such as Dependabot updates, rather than creating a merge commit.

Commit titles take the form `type(scope): summary`, where the type says what kind of change it is. The scope is optional: include it only when the summary alone would leave unclear which part of the repository or image the change affects, and otherwise leave it out, giving `type: summary`. Write titles in the imperative ("add", not "added"), in lower case and without a full stop, and keep them to 50 characters at most, including the `type(scope):` prefix.

Most commits need nothing more than a title. Add a body only when the change needs context that the title cannot carry: leave a blank line, then write a single prose paragraph wrapped at 72 characters that explains why the change was made, since the diff already shows what changed. The body is always one paragraph, never several, and never bullet points.

Before committing, check the length of the title and of every line of the body, merge commits included. Trailers such as `Co-Authored-By` are the only lines allowed past 72 characters, and they must not be wrapped.

Dependabot's commits are the exception to all of this. They are left exactly as Dependabot writes them, never reworded or edited, and its pull requests are merged with "Rebase and merge", so that its commit lands on `main` unchanged and without an extra merge commit.
