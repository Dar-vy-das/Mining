# Mining

A 2D mobile mining game made with Godot 4.7, targeting iOS and Android (other platforms later).

- Renderer: Compatibility (widest device support, also exports to web/desktop)
- Orientation: adaptive. Base viewport 720×720 with `expand` stretch, so portrait and landscape both work; UI goes inside `SafeArea`.
- Desktop testing: window opens at 720×1280; mouse emulates touch. Run with `--resolution 1280x720` to test landscape.

## Setup

```sh
git clone --recurse-submodules https://github.com/Dar-vy-das/Mining.git
# or, in an existing clone:
git submodule update --init --recursive
```

Open `project.godot` in Godot 4.7+.

## Structure

| Path | Contents |
|---|---|
| `addons/framework/` | Shared framework ([Dar-vy-das/Framework](https://github.com/Dar-vy-das/Framework)), git submodule |
| `scenes/` | Game scenes (`.tscn`) |
| `scripts/` | Game-specific GDScript |
| `assets/` | Sprites, audio, fonts |

## Working on the framework

Edit files in `addons/framework/`, then commit and push **inside that folder**, and finally commit the updated submodule pointer in this repo.
