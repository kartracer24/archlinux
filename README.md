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

Pick your path:

- **Build the image** → [Guide A](#guide-a-build-the-image-x86_64-host)
- **Test the rootfs on Android** → [Guide B](#guide-b-termux--proot-android)
- **Run the built image** → [Guide C](#guide-c-run-in-docker)

---

## Guide A: Build the image (x86_64 host)

### 1. Prerequisites

- Docker + buildx plugin (arm64 `RUN` steps run under QEMU via binfmt emulation)
- `curl`, `zstd`, `gpg` (checked by the script)
- ~2 GB free disk (140 MB tarball + rootfs image after `pacman -Syu` with graphical packages)

Arch example — docker from the repos, buildx as a dependency:

```bash
sudo pacman -S docker docker-buildx curl zstd gpg
sudo systemctl enable --now docker
```

> Not for Termux — Docker doesn't exist on Android. Use Guide B instead.

### 2. Get the repo

```bash
git clone https://github.com/kartracer24/archlinux.git
cd archlinux
```

### 3. Build steps, in order

```bash
./build.sh fetch    # 1. download tarball + sig + key (resumable)
./build.sh verify   # 2. gpg-verify signature (integrity check only)
./build.sh import   # 3. docker import -> rootfs:arm64 (build prerequisite)
./build.sh binfmt   # 4. one-time arm64 emulation setup (needed before build)
./build.sh build    # 5. build both stages
./build.sh test     # 6. smoke test: arch + pacman mirrors
./build.sh all      # runs all of the above
```

Optional:

```bash
./build.sh push     # tag + push racer24/archlinux:aarch64 (docker login first)
./build.sh clean    # remove scratch dir + local images
```

Once pushed, the image is pullable anywhere (Guide C, step 2).

> **On-device builds?** Not possible for the *image* — Docker doesn't run on Android. Guide B tests the rootfs natively on the phone, but the image itself must be built somewhere with Docker: this x86_64 machine (emulated, slow) or an aarch64 host (native, faster). From the phone, trigger the build remotely over ssh:
>
> ```bash
> ssh user@your-x86-box "cd ~/vscode/archlinux-docker && ./build.sh all"
> ```

---

## Guide B: Termux / proot (Android)

Native aarch64, no emulation, no root, no Docker. The bootstrap rootfs runs directly under proot — this validates the rootfs (pacman, mirrors, packages) on real hardware.

### 1. Prerequisites

Install Termux — use the [F-Droid build](https://f-droid.org/en/packages/com.termux/), the Play Store build is outdated. Then in Termux:

```bash
pkg update
```

### 2. Get the repo

```bash
pkg install git
git clone https://github.com/kartracer24/archlinux.git
cd archlinux
```

### 3. Download and unpack the rootfs

```bash
pkg install proot zstd curl
curl -fLO https://arch-linux-repo.drzee.net/arch/tarballs/os/aarch64/archlinux-bootstrap-2026.12.15-aarch64.tar.zst
zstd -dc archlinux-bootstrap-2026.12.15-aarch64.tar.zst | tar -x
cd root.aarch64
```

### 4. Enter the rootfs

```bash
mkdir -p tmp run
proot -R $PWD -b /dev -b /proc -b /sys -b /etc/resolv.conf /usr/bin/bash
```

> Binding `/etc/resolv.conf` is required — the bootstrap ships a stale one, and without the bind `pacman -Syu` fails with "could not resolve host". Exit with `exit` when done.

### 5. Inside: verify the rootfs

```bash
pacman -Syu        # full upgrade + smoke test that mirrors/keyring work
uname -m           # should print aarch64
```

Troubleshooting: if pacman complains about keys/signatures, initialize the keyring first:

```bash
pacman-key --init && pacman-key --populate archlinux
```

### 6. Cleanup

The tarball (~140 MB) can be deleted after extraction:

```bash
cd .. && rm archlinux-bootstrap-2026.12.15-aarch64.tar.zst
```

You now have a native Arch aarch64 userspace. `pacman -S <pkg>` installs anything from the drzee repos, e.g. the graphical stack from stage 2: `labwc waybar fuzzel wayvnc kitty nautilus firefox`.

---

## Guide C: Run in Docker

### 1. Prerequisites

- An aarch64 host (Pi, cloud ARM — Termux does not support Docker), **or**
- An x86_64 host that completed [Guide A](#guide-a-build-the-image-x86_64-host) (QEMU emulates arm64)

### 2. Get the image

Already built locally in Guide A? Skip. Otherwise pull:

```bash
docker pull racer24/archlinux:aarch64
```

### 3. Run the base stage

```bash
docker run -it racer24/archlinux:aarch64
```

### 4. Run the graphical stage (desktop)

Wayland compositors need runtime access to devices/sockets:

```bash
docker run --rm -it \
	--device /dev/dri --device /dev/input \
	--tmpfs /run --tmpfs /tmp \
	-e XDG_RUNTIME_DIR=/tmp \
	-p 5900:5900 \
	racer24/archlinux:aarch64
```

Create `/etc/wayvnc/config` inside the container so wayvnc listens on all interfaces (it binds to localhost by default, which makes the port forward useless):

```
address: 0.0.0.0
port: 5900
```

Connect with a VNC client on port 5900 (wayvnc). For a fully headless run, drop the device flags and rely on wayvnc only.

## Troubleshooting

- **`exec format error` during build** — binfmt handlers missing or stale: re-run `./build.sh binfmt`
- **`could not resolve host` in proot** — forgot the `/etc/resolv.conf` bind (Guide B, step 4)
- **pacman key/signature errors** — `pacman-key --init && pacman-key --populate archlinux`

## Sources

- Bootstrap tarballs: <https://arch-linux-repo.drzee.net/arch/tarballs/os/aarch64/>
- Ports docs: <https://ports.archlinux.page/aarch64/>
- Signing key: <https://arch-linux-repo.drzee.net/arch/extra/os/aarch64/public.key>
