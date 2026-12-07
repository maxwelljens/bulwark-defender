# Bulwark Defender — Agent Guide

## Game vision

**Bulwark Defender** is a top-down/isometric shooter named after **Bulwark**, an
ArmA 3 map the project owner enjoyed. The connection is inspirational, not a
requirement to recreate ArmA or its military-simulation complexity.

The design distils the synergy the owner found most fun in that map:

1. **Wave defence** against enemies.
2. **Base-building** as part of preparing and surviving those waves.
3. **Battle Royale-like looting**, especially searching houses, being confined
   to a relatively small area of the map, and starting with nothing on the
   first wave.

Zombie characters will be part of the game. Being able to see and understand
threats inside buildings is important. Some form of **inventory system** is
also expected. The moment-to-moment design will likely blend **arcade and
tactical gameplay** rather than sitting entirely in either camp.

The exact feature set is intentionally unresolved. Treat the points above as
design pillars, not as a rigid roadmap or permission to invent a large feature
matrix. The goal is to extract the fun of Bulwark into a dramatically smaller,
focused game.

### Scope guidance for agents

- Prefer the smallest complete, playable implementation over broad frameworks.
- Prove first-pass mechanics with simple systems before adding sophistication.
- Do not add ArmA-like simulation depth merely because of the inspiration.
- Keep wave defence, building, looting, and inventory considerations compatible
  with one another; their synergy is the reason for the project.
- Reuse entity-independent systems for the player, zombies, loot, and future
  points of interest instead of building one-off equivalents.

## Technology and current state

- **Engine:** Godot **4.7.2**, available at `/usr/bin/godot`.
- **Language:** GDScript; scenes are `.tscn` resources.
- **Renderer:** Forward Plus.
- **Physics:** Jolt Physics.
- **Main test scene:** `levels/test_level.tscn`.
- The project currently has a working player controller, animated model,
  orthographic aerial camera, generated asset collision, occluded-entity
  outlines, terrain-aware player footsteps, and a first-pass loot, inventory,
  HUD, and weapon-effects flow.
- The asset pipeline was applied to **455 GLB assets** during initial setup.
  Revalidate after relevant changes rather than treating that count as a test.

## Project map

| Path | Purpose |
| --- | --- |
| `project.godot` | Renderer, Jolt, input actions, plugin enablement, physics layer names |
| `entities/player/player.tscn` | Player body, collision, camera, model, HUD, inventory, interaction, and weapon-effects nodes |
| `entities/player/player_controller.gd` | Movement, mouse aim, and locomotion clip selection |
| `entities/player/player_model.gd` | `PlayerModel` scene API, animation playback, facing, and weapon mounting |
| `entities/player/player_model.tscn` | Imported soldier wrapper, occluded-outline component, and right-arm weapon socket |
| `entities/player/player_footsteps.gd` | Footstep cadence and terrain-aware surface audio |
| `entities/player/player_inventory.gd` | Compact grid, equipment slots, weight, and retained-item pickup/drop/move |
| `entities/player/player_interaction.gd` | Hover raycast, pickup input, and active weapon synchronization |
| `entities/player/player_weapon_effects.gd` | Temporary left-click `fire` trigger that previews weapon effects |
| `entities/item.gd` / `entities/item.tscn` | World loot `RigidBody3D`; builds its model from `ItemData` and retains magazine state |
| `entities/item_data.gd` / `entities/weapon_data.gd` | Data-driven item and firearm definitions |
| `entities/weapon_visual.gd` | `WeaponVisual` wrapper API: muzzle/ejection sockets, stored weapon data, and shot presentation |
| `data/items/` | Item definition resources, currently `xm_90.tres` |
| `effects/weapons/` | Muzzle and ejection effect scenes plus the effects authoring guide |
| `ui/hud.gd` / `ui/hud.tscn` | Equipment readout, inventory window, loot tooltip, and crosshair |
| `ui/inventory_window.gd` | Inventory grid, equipment rows, and native drag/drop |
| `ui/loot_description.gd` / `ui/loot_description.tscn` | Cursor-following item tooltip |
| `ui/img/items/` | Item icon textures, currently `xm_90.png` |
| `scripts/occluded_outline.gd` | Reusable occluded-only outline component |
| `scripts/one_shot_effect_3d.gd` | `OneShotEffect3D` self-freeing root for transient effects |
| `shaders/outline.gdshader` | Stencil/depth-tested inverted-hull outline |
| `shaders/outline.tres` | Default outline material, color, and size |
| `audio/footsteps/` | Footstep sample pools per surface |
| `audio/shots/` | Weapon fire sample pools, currently `xm_90_fire.tres` |
| `models/` | Imported GLB assets and their `.import` settings |
| `models/weapons/` | `WeaponVisual` wrappers around imported weapon GLBs, currently `xm_90_visual.tscn` |
| `levels/test_level.tscn` | Current integration/test level |
| `collision_profiles.json` | Ordered asset-to-collision profile rules |
| `addons/collision_generator/` | Project-owned import pipeline and validation tooling |
| `CREDITS.md` | Asset attribution and credits |

`addons/asset_placer/`, `addons/at-icons/`, and `addons/csg_blockout/` are
third-party/editor tooling. Avoid changing them for project-code conventions.
`addons/collision_generator/` is project-owned tooling, but remains under the
user's `addons/` exemption for style migrations such as replacing `$` lookups.

## GDScript and scene conventions

### Node references

- Use `@export` node references for fixed relationships in **project code**,
  not `$...` lookups. This makes relationships visible in the Inspector.
- The user explicitly exempts `addons/` from that rule.
- Keep packed scenes encapsulated. A parent should reference an instance root
  and use its script API rather than reaching into its internal node hierarchy.
- Internal references belong to the scene that owns those internals. For
  example, `PlayerModel` owns its `AnimationPlayer`; the player controller only
  references `PlayerModel` and calls `play_clip()` and `face_toward()`.
- Runtime discovery can still be appropriate for genuinely dynamic work, such
  as enumerating imported meshes in `occluded_outline.gd`. Do not use that as a
  substitute for ordinary fixed scene references.

### Inspector organization

- Use `@export_category` for common or frequently adjusted variables so they
  remain immediately visible.
- Use `@export_group` for niche settings or discrete subsystems. Groups are
  furled by default and therefore require an extra click.
- Follow the official GDScript style guide: tabs, snake_case members, typed
  APIs and variables where practical, and focused documentation comments.

### Hand-editing `.tscn` files: critical serialization detail

In this Godot build, serialized node exports require the `node_paths` marker on
the node declaration. For example:

```text
[node name="Example" type="Node3D" node_paths=PackedStringArray("target")]
script = ExtResource("1_script")
target = NodePath("TargetRoot")
```

Without `node_paths=PackedStringArray(...)`, a hand-written `NodePath` property
can parse successfully yet silently resolve to `null`. The editor writes this
marker automatically. Prefer editor assignment when practical, and preserve
these markers during textual edits.

After adding a new `class_name`, trigger a project scan before relying on the
type in another script:

```bash
godot --headless --path . --import
```

Headless scripts do not reliably discover a new global class without that scan.

## Player controller invariants

- Movement is **WASD**, camera/screen-relative, with **Shift** to sprint.
- The camera is orthographic and uses a fixed aerial CRPG/twin-stick view,
  currently approximately 45° yaw and pitch with orthographic size 9.
- Mouse aim is the cursor ray intersected mathematically with the **XZ plane at
  the Player root's Y level**. It deliberately does **not** raycast against
  walls, props, or other visual geometry.
- Do not yaw the Player root to face the cursor: the camera is its child and
  must retain a fixed view. Only the model rotates.
- `PlayerModel.forward_yaw_offset = PI` accounts for the soldier's native +Z
  facing and baked 180° yaw. Recheck this if replacing the character asset.
- The controller chooses idle/walk/sprint; `PlayerModel` owns the
  `AnimationPlayer`, looping, crossfades, playback speed, and smooth facing.
- The Player uses `collision_layer = 4` (numeric; physical layer 3, `player`)
  and `collision_mask = 3` (layers 1 and 2) so movement detects world geometry
  and vehicles. Check the actual scene before changing this; layer/mask
  mismatches previously made vehicles non-colliding.

## Items, inventory and HUD

Loot is data-driven. `ItemData` (`Resource`) holds the display name,
description, rarity, weight, icon, model scene, and equipment slot;
`WeaponData` extends it with caliber, magazine size, the attachment transform,
and weapon effects. Definitions live in `data/items/` — currently `xm_90.tres`
(XM-90, `blaster-d` wrapped by `xm_90_visual.tscn`, Common, 4 kg, PRIMARY,
6.5mm, 25 rounds).

- `Item` (`entities/item.tscn`) is a `RigidBody3D` in the `items` group. It
  instantiates `ItemData.model_scene` under its `Model` node and owns runtime
  state such as `rounds_in_magazine`.
- Item nodes are retained, never copied or recreated. Pickup reparents the
  existing `Item` into `PlayerInventory`; moving between grid and equipment only
  changes tracking; drop returns the same node to the world. Magazine state
  therefore survives pickup, storage, equipping, and dropping.
- `PlayerInventory` starts with a **4x4 = 16 tile** compact grid and **25 kg**
  capacity. One item occupies one tile: there is no multi-tile footprint and
  no gear stat bonus.
- **Tab** toggles the inventory without pausing. **E** picks up the hovered
  item. A second **E** within 0.3 s picks up the nearest item within 2.5 m when
  the sequence began with nothing hovered; a hovered item still takes priority.
  **1** and **2** switch between primary and secondary weapons.
- The inventory window uses Godot's native drag-and-drop. Dropping on a valid
  grid tile or equipment slot moves the item. Releasing outside the window
  drops it into the world; a rejected drop inside the panel keeps it.
- The loot tooltip follows the cursor (damped and clamped to the viewport) and
  shows icon, rarity, type, description, and weight for the hovered world or
  inventory item. The camera's item-only hover ray can see through geometry,
  but hover feedback and pickup both require a clear player-to-item ray against
  world and vehicle obstacles. Occluded outlines remain visible independently;
  blocked items show no tooltip or yellow crosshair. Double-tap chooses the
  nearest reachable item. Range checks apply to both hover and pickup.
- The crosshair follows the cursor. It turns yellow while an item is hovered
  and becomes translucent when no weapon is active or its magazine is empty.

Carried items are hidden, frozen, and set to `PROCESS_MODE_DISABLED` so they
leave physics; dropping restores visibility, physics processing, and input
picking.

`PlayerModel` mounts the active weapon under a `BoneAttachment3D` bound to the
`arm-right` bone (`WeaponAttachment/WeaponSocket`). While a weapon is shown, a
fixed one-handed aim rotation is applied to that bone each frame; locomotion
clips keep playing. There is no firing, reloading, or target-locking logic yet.

### Weapon effects

Weapon effects are data-driven and effects-only: no ammo use, cooldown,
hitscan, damage, or reload exists.

- `WeaponData` adds `muzzle_effect_scene`, `ejection_effect_scene`,
  `fire_sound`, `fire_volume_db`, and `fire_max_distance`.
- A weapon's `model_scene` should be a scene rooted at `WeaponVisual`
  (`entities/weapon_visual.gd`). The wrapper owns the `Muzzle` and
  `EjectionPort` `Marker3D` sockets and stores the mounted `WeaponData` on
  equip; `configure_fire_audio()` is kept for compatibility but configures the
  whole presentation. Socket getters fall back to the wrapper transform when a
  marker is unassigned.
- `WeaponVisual.play_fire_effects()` is the only effect-composition code. It
  spawns both effect scenes under the current scene at the socket transforms,
  plus a transient world-parented `AudioStreamPlayer3D` at the muzzle
  (`max_polyphony = 1`, freed on `finished`), so a shot's audio and visuals
  share one world lifetime and survive weapon switching.
- `PlayerModel.play_fire_effects()` takes no arguments and delegates to the
  mounted wrapper. Equipping a model scene that is not a `WeaponVisual` warns
  once and produces no effects.
- `OneShotEffect3D` (`scripts/one_shot_effect_3d.gd`) is the self-freeing root
  used by `effects/weapons/`. It frees once `lifetime` has elapsed and every
  tracked one-shot emitter has finished, plus an optional `cleanup_delay`.
  `particle_nodes` is the only tracked array; one-shot emitters are restarted
  in `_ready()`, so saved `emitting = true` is only for Editor preview. A
  non-one-shot emitter is started but not waited on.
- The temporary `WeaponEffects` node
  (`entities/player/player_weapon_effects.gd`) calls `play_fire_effects()` on
  the `fire` action (left mouse button). It does not check ammo or rate-limit
  itself; replace it when real firing arrives.
- Authoring steps — duplicating scenes, cleanup expectations, marker
  placement, and audio tuning — are in `effects/weapons/README.md`.

## Footsteps and terrain metadata

The player's `Footsteps` node uses `entities/player/player_footsteps.gd` and
extends `AudioStreamPlayer`. It is **non-positional**: sound does not attenuate
with camera distance or fall off behind walls.

- `audio/footsteps/` holds `AudioStreamRandomizer` pools for `default`, `grass`,
  `tile`, `water`, and `wood`.
- Step cadence follows actual horizontal travel, with separate walk and sprint
  strides. It is not driven by animation events.
- The surface is resolved only when a step is due: a downward floor query finds
  the collider, then reads its `footstep_surface` metadata.
- Set `footstep_surface` to one of those five pool names on the floor collider
  **or any parent of it**. Walking the parents matters for imported instance
  roots, where the query hits the generated child `StaticBody3D` but the
  authored metadata sits on the root.
- A missing or unknown surface falls back to `default`.
- `levels/test_level.tscn` currently sets `metadata/footstep_surface =
  "default"` on `Geometry/Block`; floors without metadata use the fallback.
- Adding surface metadata needs no new collision profiles, generated nodes, or
  physics layers.

```text
# On a floor node, in the editor or in text:
metadata/footstep_surface = "grass"
```

```gdscript
floor_node.set_meta(&"footstep_surface", &"grass")
```

## Collision generation

Collision uses an **import-time `EditorScenePostImport` pipeline**, not ad hoc
runtime creation:

1. `collision_profiles.json` supplies ordered, case-insensitive glob rules;
   **first match wins**.
2. `addons/collision_generator/collision_import.gd` processes the source GLB.
3. `addons/collision_generator/collision_lib.gd` creates and audits the shapes.
4. The plugin's Tools menu can assign import scripts, reimport assets, and run
   validation.

Profiles:

- `box`: AABB collision for straight walls, floors, and flat track pieces.
- `trimesh`: concave collision for corners, ramps, stairs, and openings;
  static geometry only under Jolt.
- `convex`: vehicles and the default prop fallback.
- `none`: characters, weapons, bullets, and VFX.

Generated structure is normally a `CollisionBody` (`StaticBody3D`) with a
`CollisionShape` below each applicable `MeshInstance3D`. Nodes marked
`(_ignore)` are skipped. Generated nodes must have their `owner` set to the
scene root or they disappear when the imported scene is saved.

Physics layers currently in use (names match `project.godot`):

- **1 — `world`:** ordinary architecture and props.
- **2 — `vehicle`:** vehicles use convex collision; numeric layer 2, mask 3.
- **3 — `player`:** the Player uses numeric layer **4**, mask **3** (world and
  vehicles).
- **4 — `item`:** world Items use numeric layer **8**, mask **1** (world only).

Changing `collision_profiles.json` does not update already-imported assets by
itself; reimport the affected assets and rerun validation.

## Occluded-entity outlines

The current first-pass solution for seeing entities behind walls is an
**occluded-only outline**, not wall fading or a character-visibility simulation.
It works for partially obstructed entities without per-frame raycasts.

- Attach `scripts/occluded_outline.gd` to a child node of an entity.
- Assign its exported **Target** to the entity's visual/model root.
- `shaders/outline.tres` supplies the default appearance.
- The component finds descendant `MeshInstance3D` nodes, duplicates their
  materials, configures stencil writes, and appends the outline to their
  `next_pass` chains without mutating shared GLB materials.
- Base materials write the stencil on both depth pass and depth failure. This
  masks the entity interior; the expanded hull's inverted depth test leaves
  only the obstructed contour.
- Do not replace this casually with `depth_test_disabled`: that commonly draws
  an always-visible outline or a filled x-ray silhouette instead.

Automatic setup currently supports `BaseMaterial3D` materials. Custom base
`ShaderMaterial`s are skipped with a warning. Godot 4.7 labels stencil support
experimental, and shader changes require real rendered verification—headless
resource checks alone cannot establish the visual result.

## Validation commands

Run focused checks from the project root. Use timeouts for ad hoc integration
scripts so a failed probe cannot hang indefinitely.

```bash
# Parse-check current project scripts.
godot --headless --path . --check-only --script res://entities/player/player_controller.gd
godot --headless --path . --check-only --script res://entities/player/player_model.gd
godot --headless --path . --check-only --script res://entities/player/player_footsteps.gd
godot --headless --path . --check-only --script res://scripts/occluded_outline.gd

# Parse-check item, inventory, HUD, and weapon-effect scripts.
godot --headless --path . --check-only --script res://entities/item_data.gd
godot --headless --path . --check-only --script res://entities/weapon_data.gd
godot --headless --path . --check-only --script res://entities/weapon_visual.gd
godot --headless --path . --check-only --script res://entities/item.gd
godot --headless --path . --check-only --script res://entities/player/player_inventory.gd
godot --headless --path . --check-only --script res://entities/player/player_interaction.gd
godot --headless --path . --check-only --script res://entities/player/player_weapon_effects.gd
godot --headless --path . --check-only --script res://scripts/one_shot_effect_3d.gd
godot --headless --path . --check-only --script res://ui/hud.gd
godot --headless --path . --check-only --script res://ui/inventory_window.gd
godot --headless --path . --check-only --script res://ui/loot_description.gd

# Validate generated collision; exits nonzero on failures.
godot --headless --path . --script res://addons/collision_generator/validate.gd
```

For shader work, also render an unobstructed, fully obstructed, and partially
obstructed entity and inspect the results. A useful outline regression check
is: no outline when visible, contour when hidden, and no filled silhouette.

Godot may print benign teardown noise such as `resources still in use at
exit`, `ObjectDB instances leaked`, or `Pages in use exist at exit` in headless
probe runs. Do not confuse those with parse errors or failed assertions, and
do not ignore actual `SCRIPT ERROR` output.

## Working with the user's live editor

The user often has the Godot editor open and may be adjusting scenes at the
same time as an agent. Editor saves have previously overwritten external edits.

- Read the current file immediately before editing; do not rely on an older
  snapshot or conversation summary.
- Make focused edits and preserve user changes to camera transforms, spawn
  positions, layers, scene organization, and resource locations.
- If a scene was open during external edits, tell the user to use **Scene →
  Reload Saved Scene** so the editor picks up the disk version.
- If file contents unexpectedly revert or paths move, inspect the current
  project instead of repeatedly applying the same stale edit.
