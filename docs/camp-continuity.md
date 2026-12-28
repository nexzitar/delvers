# Campfire continuity

The first night leaves Garrick exposed on the edge of the Darkwood. A raised standard, light on canvas and a second occupied seat mark the first victory. The fallen cart stays in the same place. Both views use the roster's actual equipment.

## Where to resume

The baseline for this pass is `fbef42e`. The playable changes through `7e8c4f9` live on `feat/campfire-continuity`. Each step can be checked out independently. No save migration is needed.

- `scripts/ui/menu.gd` preloads the destination and fades the sign during the glide. `scripts/camp/camp.gd` takes the living stage before `SceneFlow.change_to` mounts the camp. Enter twice must still produce one camp.
- `scripts/camp/campfire_stage_3d.gd` owns framing, seats and picking. A return from a delve builds a fresh stage because the roster may have changed.
- `hearth.gd` owns the coals, moving flame, sparks, warm light and helmet reflection. Both shaders use the same stage and light across Enter.
- `clearing.gd` builds the ground, seats and tree line. `guild_site.gd` places the cart, standard, tent and lanterns. `camp_mesh.gd` batches the geometry. `camp_lettering.gd` styles the existing controls.

## Repeat the checks

From the project root on Linux, use a disposable user directory. The first import needs the project assets.

```sh
export XDG_DATA_HOME="$(mktemp -d)"
godot --headless --path . --import
godot --headless --path . res://capture/test_camp_transition.tscn
godot --path . --fixed-fps 30 res://capture/camp_history_shot.tscn -- --local
```

The transition test checks the same camera, rig, hearth, spark and clock, the first companion's arrival, selection at every seat, zoom, and reopening the stage after a roster change. The last command needs a graphical display. It prints the paths of two stills under the disposable user directory. Keep `--local` to leave the tracked reference images alone.

## What was measured

Godot 4.8 Compatibility on Mesa llvmpipe rendered both game states at 1600 × 900. A temporary capture sampled every frame with a fixed 30 Hz simulation. At the handoff, the old code replaced the stage and jumped to a new flame phase. The new clock advanced by 1/30 s per frame through the transition. A full orbit was checked at 16 angles along with both zoom limits.

A separate 960 × 540 run with Garrick alone sampled 98 frames per version without writing images. The handoff frame took 376 ms before and 91 ms after. The median rose from 51 to 61 ms. These are wall times on a software renderer. Measure again with the project's Godot 4.6 Forward+ configuration on the target GPU. The capture used only the relevant project assets and silent audio substitutes. Check the original audio and lighting in the full project before release.
