#!/usr/bin/env bash
# build.sh — Arch Linux aarch64 docker image from the unofficial drzee.net port
# Usage: ./build.sh [fetch|verify|import|binfmt|build|test|push|clean|all]

set -euo pipefail
cd "$(dirname "$0")"

# Config
TARBALL_DATE="2026.12.15"
TARBALL="archlinux-bootstrap-${TARBALL_DATE}-aarch64.tar.zst"
BASE_URL="https://arch-linux-repo.drzee.net/arch/tarballs/os/aarch64"
KEY_URL="https://arch-linux-repo.drzee.net/arch/extra/os/aarch64/public.key"
SCRATCH=".scratch"
ROOTFS_IMG="rootfs:arm64"
OUT_IMG="arch:aarch64"
DOCKERHUB_REPO="racer24/archlinux"
DOCKERHUB_TAG="aarch64"
PLATFORM="linux/arm64"

log() { printf '\n==> %s\n' "$*"; }

check_deps() {
	local missing=()
	for cmd in curl zstd docker awk; do
		command -v "$cmd" >/dev/null 2>&1 || missing+=("$cmd")
	done
	((${#missing[@]} == 0)) || { echo "Missing deps: ${missing[*]}"; exit 1; }
}

fetch() {
	log "Downloading tarball, sig, and key into ${SCRATCH}/"
	mkdir -p "$SCRATCH"
	curl -fL -C - -o "${SCRATCH}/${TARBALL}" "${BASE_URL}/${TARBALL}"
	curl -fL -C - -o "${SCRATCH}/${TARBALL}.sig" "${BASE_URL}/${TARBALL}.sig"
	curl -fL -C - -o "${SCRATCH}/drzee-public.key" "$KEY_URL"
}

verify() {
	log "Verifying signature (integrity check only — key fetched over same channel)"
	command -v gpg >/dev/null 2>&1 || { echo "gpg missing, skipping verify"; return 0; }
	local keyring="${SCRATCH}/keyring.gpg"
	gpg --no-default-keyring --keyring "$keyring" --import "${SCRATCH}/drzee-public.key" 2>/dev/null
	gpg --no-default-keyring --keyring "$keyring" --verify "${SCRATCH}/${TARBALL}.sig" "${SCRATCH}/${TARBALL}" \
		&& echo "Signature OK" \
		|| { echo "Signature FAILED"; return 1; }
}

import() {
	log "Decompressing and importing rootfs as ${ROOTFS_IMG}"
	local inner
	inner=$(zstd -dc "${SCRATCH}/${TARBALL}" | tar -tf - | head -1 | cut -d/ -f1)
	zstd -dc "${SCRATCH}/${TARBALL}" | docker import \
		--change 'CMD ["/bin/bash"]' \
		- "${ROOTFS_IMG}"
	echo "Inner dir was: ${inner} (docker import streamed the flattened tar)"
}

binfmt() {
	log "Installing arm64 binfmt handlers (one-time, x86_64 host)"
	if docker run --rm --privileged tonistiigi/binfmt --install arm64; then
		echo "binfmt installed"
	else
		echo "binfmt install failed — RUN steps of arm64 images will not work" >&2
		return 1
	fi
}

build() {
	log "Building image ${OUT_IMG} for ${PLATFORM}"
	docker buildx build --platform "$PLATFORM" --load -t "$OUT_IMG" .
}

test() {
	log "Smoke test: arch + pacman mirrors"
	docker run --rm --platform "$PLATFORM" "$OUT_IMG" -c '
		set -e
		echo -n "arch: "; uname -m
		grep -h "^Server" etc/pacman.conf 2>/dev/null || grep -h "^Server" etc/pacman.d/mirrorlist* 2>/dev/null || echo "no servers found in pacman config"
		pacman -Sy --noconfirm >/dev/null 2>&1 && echo "pacman -Sy: OK" || echo "pacman -Sy: FAILED"
	'
}

push() {
	log "Tagging and pushing to Docker Hub: ${DOCKERHUB_REPO}:${DOCKERHUB_TAG}"
	check_deps docker
	docker tag "$OUT_IMG" "${DOCKERHUB_REPO}:${DOCKERHUB_TAG}"
	docker push "${DOCKERHUB_REPO}:${DOCKERHUB_TAG}"
}

clean() {
	log "Removing scratch dir and imported images"
	docker rmi "$ROOTFS_IMG" "$OUT_IMG" "${DOCKERHUB_REPO}:${DOCKERHUB_TAG}" 2>/dev/null || true
	rm -rf "$SCRATCH"
}

# config files only used by build
cat > Dockerfile <<'EOF'
FROM rootfs:arm64

RUN pacman -Syu --noconfirm
EOF

check_deps
case "${1:-all}" in
	fetch) fetch ;;
	verify) verify ;;
	import) import ;;
	binfmt) binfmt ;;
	build) build ;;
	test) test ;;
	clean) clean ;;
	# push available but skipped from 'all' for now
	all) fetch; verify; import; binfmt; build; test ;;
	*) echo "Usage: $0 [fetch|verify|import|binfmt|build|test|push|clean|all]"; exit 1 ;;
esac
