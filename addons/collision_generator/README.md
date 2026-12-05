# Collision Generator

Generates physics collision for every imported model in `models/` automatically,
using an `EditorScenePostImport` script driven by `res://collision_profiles.json`.

## How it works

- Every `models/*.glb.import` has `import_script/path` pointing at
  `collision_import.gd`. On each (re)import, the script matches the asset's
  filename against the ordered rules in `collision_profiles.json` (first match
  wins, case-insensitive globs) and attaches a `StaticBody3D` + `CollisionShape3D`
  under every `MeshInstance3D` (skipping `(_ignore)`-marked nodes).
- Shapes are built in mesh-local space, so instancing/rotation in levels stays correct.
- Generated nodes are named `CollisionBody` / `CollisionShape`; re-running is
  idempotent (old generated bodies are replaced).

## Profiles

| Profile   | Shape                          | Used for                                        |
|-----------|--------------------------------|-------------------------------------------------|
| `box`     | `BoxShape3D` from mesh AABB    | Straight walls, floors, flat track pieces       |
| `trimesh` | `ConcavePolygonShape3D`        | Corners, ramps, stairs, walls with openings     |
| `convex`  | `ConvexPolygonShape3D` (clean+simplified) | Vehicles, props (default)             |
| `none`    | no collision                   | Characters, weapons, bullets, VFX               |

Layers: `1 = world`, `2 = vehicle` (see `[layer_names]` in `project.godot`).
Vehicles use layer 2 / mask 3; everything else layer 1 / mask 1.
Concave (trimesh) shapes are static-only in Jolt. Vehicle shapes are convex, so a
vehicle body can be switched to `RigidBody3D`/`AnimatableBody3D` later without
regenerating shapes.

## Changing rules

1. Edit `collision_profiles.json` (add/reorder rules; `match` is a glob array).
2. Reimport: **Project > Tools > Collision Generator: Reimport All Models**
   (or right-click `models/` in the FileSystem dock > Reimport).

## Tools menu (Project > Tools)

- **Assign Import Script to All Models** — (re)sets `import_script/path` in every
  `models/*.glb.import` and reimports changed files. Run this after adding new assets.
- **Reimport All Models** — regenerates collision for everything.
- **Validate Collisions** — audits all imported models and reports assets whose
  meshes lack collision.

Headless / CI validation:

```sh
godot --headless --path . --script res://addons/collision_generator/validate.gd
```

Exit code 1 if any asset is missing collision or fails to load.
