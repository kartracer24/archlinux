# Arch Linux aarch64 — unofficial drzee.net port
# Stage 1 "base"     — rootfs bootstrap + full system upgrade
# Stage 2 "graphical" — Wayland desktop stack (default target)

FROM rootfs:arm64 AS base

RUN pacman -Syu --noconfirm


FROM base AS graphical

# wayland compositor + bar + launcher + vnc + terminal + file manager + browser
RUN pacman -Syu --noconfirm \
		firefox \
		fuzzel \
		kitty \
		labwc \
		nautilus \
		waybar \
		wayvnc

# labwc needs a session dir; wayvnc listens on 5900 by default
EXPOSE 5900

CMD ["/usr/bin/labwc"]
