#!/bin/bash
# La Borne — the seat's own start. Runs as the seat's user (the base image's
# entrypoint drops to it) once the compositor plumbing is in place; what it
# does is put the shared content where RetroDECK will look for it, and hand
# RetroDECK to the compositor.
set -e
source /opt/gow/bash-lib/utils.sh
source /opt/gow/launch-comp.sh

# What this seat is given by whoever runs the engine (all optional):
#   BORNE_ROMS   a directory of ROMs, one folder per system, ES-DE names
#                (snes, nes, megadrive, …) — mounted read-only, shared by
#                every seat. No mount = the person's own roms folder.
#   BORNE_BIOS   the BIOS/firmware tree the same way (default: <roms>/bios)
#   BORNE_HOME   where RetroDECK keeps this person's console (default:
#                ~/retrodeck — RetroDECK's own "Internal storage" answer)
BORNE_ROMS="${BORNE_ROMS:-/srv/roms}"
BORNE_BIOS="${BORNE_BIOS:-${BORNE_ROMS}/bios}"
BORNE_HOME="${BORNE_HOME:-${HOME}/retrodeck}"
export BORNE_ROMS BORNE_BIOS BORNE_HOME

# A shared folder replaces the person's own only when it is actually there
# (mounted) and the person's own is empty or already a link. A real folder
# with something in it is somebody's data and is left alone, loudly.
link_shared() {
  local dest="$1" src="$2"
  if [ ! -d "${src}" ]; then
    gow_log "[borne] ${src} is not mounted; ${dest} stays the person's own"
    return 0
  fi
  if [ -L "${dest}" ]; then
    ln -sfn "${src}" "${dest}"
  elif [ -d "${dest}" ]; then
    if rmdir "${dest}" 2>/dev/null; then
      ln -sfn "${src}" "${dest}"
    else
      gow_log "[borne] ${dest} is a real folder with content — NOT replaced by ${src}"
      return 0
    fi
  else
    mkdir -p "$(dirname "${dest}")"
    ln -sfn "${src}" "${dest}"
  fi
  gow_log "[borne] ${dest} -> ${src}"
}

mkdir -p "${BORNE_HOME}"
link_shared "${BORNE_HOME}/roms" "${BORNE_ROMS}"
link_shared "${BORNE_HOME}/bios" "${BORNE_BIOS}"

gow_log "[borne] RetroDECK ${RETRODECK_VERSION} (${RETRODECK_FLATPAK}) — home ${BORNE_HOME}"
# the compositor (sway) is started by the base image's launcher and runs the
# command below inside it; the wrapper is what makes a Flatpak run in there
launcher /usr/local/bin/borne-retrodeck
