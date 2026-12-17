# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repository is

This repository builds `jamie-bluefin`, a custom bootc operating system image based on Universal Blue's Bluefin (`ghcr.io/ublue-os/bluefin:stable`). It was created from the [ublue-os/image-template](https://github.com/ublue-os/image-template) repository with GitHub's "Use this template" button, and it keeps receiving the template's changes through a read-only `upstream` remote (see "Keeping up with the upstream template").

GitHub Actions builds the image, signs it with cosign and publishes it to `ghcr.io/jroxendale/jamie-bluefin`. The repository may be edited on different machines with different tools installed, so the real verification of a change is a GitHub Actions build. Most of the content of the image comes from Bluefin itself, which every build picks up afresh, so the files here only describe what differs from Bluefin.

## Layout and how the pieces connect

The `Containerfile` copies `build_files/` and `system_files/` into a scratch build context, starts from the Bluefin base image, runs `build_files/build.sh` and finishes with `bootc container lint`. The rest of the repository supports that build or turns its output into disk images.

- **`build_files/build.sh`** is where the image is customised. It copies `system_files/` over `/`, removes and installs packages with the `dnf5` command, removes unwanted desktop entries and enables systemd units.
- **`system_files/`** mirrors the image's file system. It holds the dconf defaults for the desktop, the GRUB fragments in `usr/lib/bootupd/grub2-static/configs.d/` that keep the boot menu waiting for a key and add a Windows entry when a drive has a Windows boot manager (bootupd only writes them into `grub.cfg` at install time, so existing installs don't pick up changes to them), the first-boot `set-hostname.service` unit and the first-login setup.
- **`system_files/usr/libexec/yad-setup.sh`** is the first-login setup, started by an XDG autostart entry. It locks down the desktop, waits for an internet connection, installs the user's Flatpaks system-wide with a yad progress window, applies the dotfiles with chezmoi and then forces a log out, reboot or shutdown. A marker file in `~/.local/state/yad-setup` stops it from running again. The list of Flatpaks lives in this script, so when adding or removing an application, change it here. Each entry is `flatpak-id|Name`, where the name is what the progress window shows while it installs.
- **`disk_config/`** configures bootc-image-builder. The `disk.toml` file is for qcow2 and raw images, and the `iso.toml` file is for the Anaconda installer ISO, whose kickstart switches the installed system to the published image.
- **`image-template.env`** holds the image name, description and builder image that the Justfile and CI read.
- **`scripts/`** holds scripts for working on the repository itself, not for the image. Run `scripts/setup-upstream.sh` once after cloning.

The GitHub Actions workflows are `.github/workflows/build.yml`, which builds, rechunks, signs and pushes the image, and `.github/workflows/build-disk.yml`, which builds the qcow2 and ISO disk images on demand. Dependabot keeps the pinned versions of actions up to date.

## Validating changes

There is no test suite. Building the image locally needs the `podman` and `just` commands, which may not be installed on the current machine, so check for them before relying on a local build, and don't install them unless asked. When they are available on a Linux machine with KVM, `just rebuild-qcow2` builds the image and a fresh qcow2 disk, and `just run-vm-qcow2` boots that disk in a QEMU container viewed in a web browser. The `run-vm-qcow2` recipe only builds a disk when none exists in `output/`, so without a rebuild it boots an older disk that lacks recent changes. For edited shell scripts, run `bash -n <file>`, and run `shellcheck` too if it is installed. Check TOML, YAML and JSON files for syntax before committing. After pushing, the build in GitHub Actions is the real test, and `bootc container lint` at the end of the `Containerfile` catches many image problems. Check runs with `gh run list`. The GitHub CLI points at this repository only when the setup script has been able to set it, which needs `gh` installed and signed in, so if it's unset, run `gh repo set-default jroxendale/jamie-os` first.

## Comments

The code should explain itself, and a comment only clarifies what the code can't say. Keep each comment to a single short, plain line, and never write a comment that runs over several lines.

## Keeping up with the upstream template

This repository shares its history with ublue-os/image-template, so template changes arrive by merging. The link is recorded in the commits, so a fresh clone keeps it, but the `upstream` remote itself lives in `.git/config` and must be restored on each clone by running `scripts/setup-upstream.sh`. That script adds the remote, fetches only its `main` branch, disables pushing to it and points the GitHub CLI at this repository.

**Only ever read from upstream.** Never push to ublue-os/image-template, never open a pull request or issue there and never point the GitHub CLI at it. All work happens in `jroxendale/jamie-os`.

When bringing in template changes, follow these steps in order:

1. Run `git pull` first, so that changes already on GitHub (often merges from Dependabot) are present locally. Skipping this produces an extra merge commit.
2. Run `git fetch upstream`, then `git log --oneline HEAD..upstream/main` to list new template commits. When it prints nothing, stop.
3. Review the changes with `git diff HEAD...upstream/main`, using three dots so that only the template's changes appear.
4. Run `git merge upstream/main` and give the merge commit a title and body in the commit style below, such as `chore(upstream): merge ublue image-template main`.
5. Check the result, then push. Never force-push without asking first.

Conflicts mostly come from both repositories bumping the same pinned version, because Dependabot here and Renovate upstream update the same lines. Keeping the newer version is almost always right. Conflicts only happen where both sides change the same or neighbouring lines, so customisations belong in files that the template does not have (`system_files/`, `scripts/` and this file), and edits to template files such as the workflows, the `Justfile`, `disk_config/` and the `Containerfile` should stay small. Don't add recipes to the `Justfile` for this reason. A merge without conflicts can still break the build if the template renames something that this repository refers to, so watch the next build after a merge.

## Known issues

The problems below are known and deliberately left alone for now, so don't fix them unless asked. When one is fixed, remove its entry in the same commit as the fix.

The `anaconda-iso` disk build fails with a bootc-image-builder bug that is tracked in [osbuild/image-builder#2866](https://github.com/osbuild/image-builder/issues/2866), with a fix in [osbuild/image-builder#2904](https://github.com/osbuild/image-builder/pull/2904). The qcow2 build is unaffected.

## Commits

Commit titles take the form `type(scope): summary`. Use the imperative ("add", not "added"), in lower case, with no full stop, and keep the title to **50 characters at most**, including the `type(scope): ` prefix. A title on its own is enough when it conveys the intent of the change, and most commits need nothing more. Add a body only when the change needs context that the title cannot carry: leave a blank line and write a single prose paragraph wrapped at 72 characters that explains why the change was made, because the diff already shows what changed. The body is always one paragraph, never several and never bullet points. Check the length of the title and of every body line before committing, merge commits included, and shorten the title or rewrap the body if any line goes over its limit. The only line allowed past 72 characters is a trailer such as `Co-Authored-By`, which must not be wrapped.
