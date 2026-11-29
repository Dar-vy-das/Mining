# Mining

A 2D mining game made with Godot 4.7.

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
