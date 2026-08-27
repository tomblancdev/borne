<p align="center"><img src="ui/static/logo-animated.svg" alt="la borne — one seat, one console" width="640"></p>

# La Borne

**RetroDECK as a seat.** A container image for [Wolf](https://github.com/games-on-whales/wolf)
(games-on-whales) that carries the [RetroDECK](https://github.com/RetroDECK/RetroDECK) Flatpak,
so that the seat engine can open a whole retro console for a person — their
own home, their own saves, their own settings — the moment they connect from
Moonlight, and close it when they leave. Nothing runs until someone asks.

```
a person ──Moonlight──▶ wolf (the seat engine) ──▶ borne:<pin>   one container, this person's home
                                                  ├── /home/retro        ← the engine's per-person folder
                                                  ├── /srv/roms  (ro)    ← one ROM store for the house, if you mount one
                                                  └── /srv/roms/bios     ← the BIOS tree the same way
```

It is a [Wildlife](https://github.com/games-on-whales/gow)-shaped image —
`FROM base-app`, sway as the compositor, the same startup contract — with
one thing Wildlife does not ship: **a Flatpak running inside a seat.** A
Flatpak runs under bubblewrap, and bubblewrap refuses to run when a
non-setuid binary is handed capabilities, which is exactly what a seat
container is. Wildlife's own Steam image answers that with a one-hunk patch;
this image carries the same one, and asks for the same `HostConfig`.

## Use

Add it to Wolf like any other app — [`deploy/wolf-app.example.json`](deploy/wolf-app.example.json)
is the whole definition (`POST /api/v1/apps/add`, or the same fields in
`config.toml`). Three things about it are not optional:

| | |
|---|---|
| `base_create_json` | the Steam-grade set — `SYS_ADMIN` and friends, `seccomp=unconfined`, `apparmor=unconfined`. Without them bubblewrap cannot make its sandbox and RetroDECK never appears |
| `RUN_SWAY=true` | RetroDECK is a Wayland/X11 app and wants a compositor; the base image starts sway when asked |
| the image pin | `ghcr.io/tomblancdev/borne:<version>` — a tag is the update; `edge` is `main` and moves |

What the seat is given, all optional, all environment:

| Variable | Default | Meaning |
|---|---|---|
| `BORNE_ROMS` | `/srv/roms` | a ROM store, one folder per system in ES-DE's names (`snes`, `megadrive`, …). Mount it read-only and every seat shares one copy. Not mounted = the person's own `roms` folder |
| `BORNE_BIOS` | `$BORNE_ROMS/bios` | the BIOS/firmware tree, the same way |
| `BORNE_HOME` | `~/retrodeck` | where RetroDECK keeps this person's console — RetroDECK's own *Internal storage* answer |

**The first run is RetroDECK's own wizard**, once per person, driven from
Moonlight: choose *Internal storage* and let it install (a minute or two). The
image does not pre-answer it — RetroDECK has no headless first run today, and
pretending to have one would mean shipping a half-initialised console.

## Where the data goes

| | in the seat | nature |
|---|---|---|
| the console itself (emulator configs, themes, scraped media, shader caches) | `~/retrodeck/…` and `~/.var/app/net.retrodeck.retrodeck/` | rebuildable — the wizard makes it again |
| saves, states, screenshots, gamelists | `~/retrodeck/{saves,states,screenshots,ES-DE/gamelists}` | **irreplaceable** — whoever runs the engine decides where `/home/retro` lives and what backs it up |
| ROMs, BIOS | wherever `BORNE_ROMS` points | shared, read-only, never inside a person's home |

## Pins

Everything that decides what this image *is* sits at the top of the
[`Dockerfile`](Dockerfile), as build arguments, and each is the update path:
Wildlife's `base-app` **by digest**, bubblewrap **by tag**, RetroDECK **by
version — asserted**: if Flathub hands over a newer RetroDECK than the pin,
the build fails instead of quietly changing the console under everybody.
Bump the pin on purpose, tag, and the new image is the release.

## Build

```sh
podman build -t borne .        # ~6 GB: a base image, a KDE runtime, RetroDECK
```

CI (`.github/workflows/ci.yml`) builds and pushes `ghcr.io/tomblancdev/borne`
on every push to `main` (`edge`) and on every `v*` tag (`<version>`, `<major>`).

## This repo carries no environment

Addresses, hostnames, domains and the names of whoever runs it belong to
their own configuration; the only thing crossing between a deployment and
this repo is a pinned tag. `sh tools/no-environment.sh` enforces it, and CI
runs it before anything else builds.

## License

MIT — Tom Blanc. The mark belongs to the
[La Loge](https://github.com/tomblancdev/la-loge) family (Big Shoulders
Stencil + IBM Plex Mono, OFL, embedded). RetroDECK, Wolf and Wildlife are
their authors' — this image only carries them.
