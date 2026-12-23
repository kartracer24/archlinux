# archlinux-docker

Arch Linux **aarch64** Docker image built from the unofficial [drzee.net community port](https://ports.archlinux.page/aarch64/) bootstrap rootfs.

> Not an official Arch port — packages come from the drzee.net community repos (ARMv8.2+ required, e.g. Pixel 6/7/8, Raspberry Pi 5, cloud ARM instances). Not for Raspberry Pi 4 / Cortex-A53.

## Image

```
docker pull racer24/archlinux:aarch64
```

Two build stages:

- `base` — bootstrap rootfs + full `pacman -Syu`
- `graphical` (default) — adds labwc, waybar, fuzzel, wayvnc, kitty, nautilus, firefox

## Build (x86_64 host)

Requires `docker` + `buildx`. Arm64 `RUN` steps run under QEMU via binfmt emulation.

```bash
./build.sh fetch    # download tarball + sig + key (resumable)
./build.sh verify   # gpg-verify signature (integrity check only)
./build.sh import   # docker import -> rootfs:arm64
./build.sh binfmt   # one-time arm64 emulation setup
./build.sh build    # build both stages
./build.sh test     # smoke test: arch + pacman mirrors
./build.sh push     # tag + push to racer24/archlinux (docker login first) — skipped from 'all' for now
./build.sh all      # everything above
./build.sh clean    # remove scratch dir + local images
```

## Run on device (native aarch64)

Pull the image and run directly — no emulation needed:

```bash
docker run -it racer24/archlinux:aarch64
```

### Termux / proot (no docker, e.g. Android)

The bootstrap rootfs runs directly under proot — no root required:

```bash
pkg install proot zstd curl
curl -fLO https://arch-linux-repo.drzee.net/arch/tarballs/os/aarch64/archlinux-bootstrap-2026.12.15-aarch64.tar.zst
zstd -dc archlinux-bootstrap-2026.12.15-aarch64.tar.zst | tar -x
cd root.aarch64
mkdir -p tmp run
proot -R $PWD -b /dev -b /proc -b /sys /usr/bin/bash
# inside: pacman -Syu
```

## Desktop (graphical stage)

Wayland compositors need runtime access to devices/sockets, so run with:

```bash
docker run --rm -it \
	--device /dev/dri --device /dev/input \
	--tmpfs /run --tmpfs /tmp \
	-e XDG_RUNTIME_DIR=/tmp \
	-p 5900:5900 \
	racer24/archlinux:aarch64
```

Connect with a VNC client on port 5900 (wayvnc). For a fully headless run, drop the device flags and rely on wayvnc only.

## Sources

- Bootstrap tarballs: <https://arch-linux-repo.drzee.net/arch/tarballs/os/aarch64/>
- Ports docs: <https://ports.archlinux.page/aarch64/>
- Signing key: <https://arch-linux-repo.drzee.net/arch/extra/os/aarch64/public.key>
