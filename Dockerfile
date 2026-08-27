# La Borne — RetroDECK as a seat for Wolf (games-on-whales).
#
# One person, one console: a Wildlife app image that carries the RetroDECK
# Flatpak, so that the seat engine can open it for a person, with that
# person's own home, and close it when they leave. It is built the way
# Wildlife builds its own Steam image, because it has the same problem:
# a Flatpak runs under bubblewrap, and bubblewrap refuses to run when a
# non-setuid binary is handed capabilities — which is exactly what a seat
# container is. Wildlife's answer is a one-hunk patch; this image carries
# the same one.
#
# Pins, all of them explicit and all of them the update path:
#   BASE_APP_IMAGE     Wildlife's base-app, by DIGEST (the tag `edge` moves)
#   BUBBLEWRAP_VERSION the sandbox helper, by tag
#   RETRODECK_VERSION  what Flathub is expected to hand over — asserted, so a
#                      newer RetroDECK on Flathub fails the build rather than
#                      quietly changing the console under everybody
ARG BASE_APP_IMAGE=ghcr.io/games-on-whales/base-app@sha256:1d7b61da242e767bc5c80c5fe897392b6a9e6854345d3dea6d2f799e7ea98a14

######################################
# bubblewrap, patched (see Wildlife's apps/steam/build/ignore_capabilities.patch)
FROM ${BASE_APP_IMAGE} AS bwrap-builder

ARG BUBBLEWRAP_VERSION=v0.12.0
ENV DEBIAN_FRONTEND=noninteractive
WORKDIR /root
COPY ignore_capabilities.patch /root/
RUN <<_BUILD_BWRAP
    set -eux
    apt-get update -y
    apt-get install -y --no-install-recommends git meson ca-certificates dpkg-dev
    git clone --depth 1 --branch "${BUBBLEWRAP_VERSION}" https://github.com/containers/bubblewrap
    cd bubblewrap
    ./ci/builddeps.sh
    patch -p1 < ../ignore_capabilities.patch
    meson _builddir
    meson compile -C _builddir
    ./_builddir/bwrap --version
_BUILD_BWRAP

######################################
# hadolint ignore=DL3006
FROM ${BASE_APP_IMAGE}

ARG RETRODECK_VERSION=0.10.9b
ARG RETRODECK_FLATPAK=net.retrodeck.retrodeck
ENV DEBIAN_FRONTEND=noninteractive \
    RETRODECK_VERSION=${RETRODECK_VERSION} \
    RETRODECK_FLATPAK=${RETRODECK_FLATPAK}

# flatpak, and the packages a Flatpak expects around it: a session bus (sway
# is already started under dbus-run-session by the base image), the dbus
# proxy flatpak puts between the sandbox and that bus, and bubblewrap itself
# — replaced below by the patched build, after dpkg has had its say.
RUN <<_INSTALL_FLATPAK
    set -eux
    apt-get update -y
    apt-get install -y --no-install-recommends \
        flatpak bubblewrap xdg-dbus-proxy dbus-daemon dbus-user-session ca-certificates
    rm -rf /var/lib/apt/lists/*
_INSTALL_FLATPAK

# RetroDECK itself, system-wide, from Flathub. `flatpak install` pulls the
# runtime and the GL extension it is declared against, so the image carries
# everything the console needs to run on a card it has never seen.
# The version is ASSERTED: the pin is this file, not Flathub's moving branch.
RUN <<_INSTALL_RETRODECK
    set -eux
    flatpak remote-add --system --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
    flatpak install --system -y --noninteractive flathub "${RETRODECK_FLATPAK}"
    installed=$(flatpak info --system "${RETRODECK_FLATPAK}" | awk '/^ *Version:/ {print $2}')
    if [ "${installed}" != "${RETRODECK_VERSION}" ]; then
        echo "Flathub handed over RetroDECK ${installed}; this image pins ${RETRODECK_VERSION}. Bump the pin on purpose." >&2
        exit 1
    fi
    flatpak info --system "${RETRODECK_FLATPAK}" > /opt/borne-retrodeck.info
    flatpak list --system --columns=application,version,branch,size
    # the update channel is this image, not the app: nothing inside a seat
    # phones home for a newer RetroDECK
    rm -rf /var/tmp/flatpak-cache-* /root/.cache/flatpak
_INSTALL_RETRODECK

COPY --from=bwrap-builder --chmod=755 /root/bubblewrap/_builddir/bwrap /usr/bin/bwrap

COPY --chmod=755 scripts/startup-app.sh /opt/gow/startup-app.sh
COPY --chmod=755 scripts/borne-retrodeck /usr/local/bin/borne-retrodeck

ARG IMAGE_SOURCE=https://github.com/tomblancdev/borne
LABEL org.opencontainers.image.source=$IMAGE_SOURCE \
      org.opencontainers.image.title="La Borne" \
      org.opencontainers.image.description="RetroDECK as a Wolf seat: one person, one console" \
      io.borne.retrodeck.version=${RETRODECK_VERSION}
