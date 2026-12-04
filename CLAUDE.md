# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

"The Old Mansion" is a 2D side-scrolling platformer built in **Godot 4.7** (GDScript, Forward+ renderer, D3D12 on Windows). There is no build system, linter, or test suite; the project is edited and run through the Godot editor.

- Open/run in editor: `godot --editor --path .` (or open `project.godot` in the Godot editor)
- Run the main scene: `godot --path .`
- Run a specific scene: `godot --path . res://scenes/library.tscn`

The main scene (`run/main_scene` in `project.godot`) is referenced by UID, not path; grep `scenes/` for the UID to find which scene it is. The intended entry point is the hub, `scenes/conservatory_scenes/main_hub.tscn` (`uid://cdx36ki4ykdlw`).

## Architecture

- **Rooms are standalone scenes.** `main_hub.tscn`, `conservatory.tscn`, and `library.tscn` are each self-contained levels with their own `TileMap`, `Camera2D`, collision (`StaticBody2D` / `WorldBoundaryShape2D`), and their own instance of the player (`scenes/Character.tscn`).
- **Level cameras.** Each level's `Camera2D` is a child of its `Player` with `limit_*` set to the room's interior (inside the solid wall/floor/ceiling tiles) expanded by 720 px. Library interior: x −3780..1440, y −5940..0; Conservatory: x −2520..2520, y −5580..0. Update the limits if a room's walls move.
- **Room travel.** `scripts/scene_manager.gd` is an autoload (`SceneManager`) that fades to black between scenes (`SceneManager.go_to(path, door_id)`), holds cross-scene state (`last_door_id`, `hub_prompt_shown`), and registers all gameplay input actions in code (`move_left`/`move_right`/`move_up`/`move_down`: arrows, D-pad, left stick; `jump`: Space, bottom face button; `interact`: Space, right face button). Use these actions, not the built-in `ui_*` ones. Doors and candles share one interaction hook: while the player stands in one's `Area2D` it sets `player.current_interactable` (must implement `interact(player)`), and `character.gd` checks `interact` before jumping so Space interacts instead of jumps. `scenes/door.tscn` has an exported `target_scene` (empty = inert door) and `door_id`.
- **Winning a level.** `orange_candle_lit.tscn` / `blue_candle_lit.tscn` use `scripts/candle.gd` (swaps `lit_texture`/`unlit_texture`). Inside a level, candles join group `level_candles`; when the last one is put out, `SceneManager.complete_level(current_scene.scene_file_path)` records it in `completed_levels` (session only, keyed by scene path), pauses, and slow-fades to the hub, where `return_from_scene` places the player at the door whose `target_scene` matches. A candle with `level_scene` set (the hub candles above each door) is non-interactive and just shows that level's completion. Levels can be replayed; candles relight on reload. Hub doors live under the `Doors` node in `main_hub.tscn`, positioned over the doors painted in `Entrance.png`; `scripts/main_hub.gd` respawns the player at the last-used door's `SpawnPoint` and shows the one-time controls prompt. There is no way back from a level to the hub yet.
- **Props are tiny reusable scenes.** Each decoration (candles, bookshelves, ladders, vines, lattices, hanging plants, fountain, etc.) is its own `.tscn` wrapping a sprite from `assets/sprites/`, then instanced many times inside a room and grouped under plain `Node2D` parents (e.g. "Large Bookshelfs", "Hanging Vines Group"). Conservatory-specific props live in `scenes/conservatory_scenes/`.
- **Player controller:** `scripts/character.gd` (`CharacterBody2D`, in group `player`; its origin is at the feet). Has a normal mode and a `climbing` mode.
- **Climbing (ladders and hanging vines).** `ladder.tscn`, `big_ladder.tscn` and `conservatory_scenes/hanging_vines.tscn` each contain a `ClimbArea` (`Area2D`, `scripts/ladder.gd`) with `Top`/`Bottom` markers defining the climbable range and center line; the area adds/removes itself from `player.ladders` and disables itself if the instance is rotated sideways. Hold `move_up` along it to grab (snaps to center, no gravity), `jump` + left/right to leap off (jump alone drops), reaching `Top` hops onto the floor above, and `move_down` while standing on a floor the climbable continues below grabs it and sets `collision_mask = 0` until the player is through. That drop only happens if a point query `DROP_CHECK_DEPTH` below the feet is empty, so solid ground is never dropped through. Floors/platforms in both levels are one-way collisions, so a climbable's `Top` should line up with a platform top.
- **Scale convention.** Art is pixel art (default texture filter is nearest, `default_texture_filter=0`) drawn small and scaled up heavily: the viewport is 1920×1080, the player is instanced at ~9.47× scale, and `character.gd` multiplies speed, jump velocity, and gravity by a `SCALE` constant (4). Floor tiles are 360×360 regions on a `TileMap` scaled 0.5. Keep these factors in mind when tuning movement or placing objects.

## Editing notes

- `.tscn` files and `*.import` / `*.uid` files are generated by the editor. Resources are referenced by `uid://...` as well as `res://` paths — if you move or rename a file outside the editor, update both the UID references and the paired `.import`/`.uid` files, or prefer doing renames in the Godot editor.
- The Godot editor is usually open while you work and does not pick up external edits to `project.godot` (autoloads, input map, settings) until **Project → Reload Current Project**. It can also overwrite them when it saves project settings. After editing `project.godot`, tell the user to reload the project, and re-check the file later if something seems to have vanished. External edits to `.gd`/`.tscn` files are picked up normally.
- `assets/` is a CC0 asset pack (repackaged by Brackeys) plus custom mansion sprites; see `assets/LICENSE & CREDITS.txt` for attribution.
