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
  outlines, terrain-aware player footsteps, a cursor-directed player vision
  cone with fog-of-war dimming, and a first-pass loot, inventory, HUD,
  shooting, and weapon-effects flow.
- The asset pipeline was applied to **455 GLB assets** during initial setup.
  Revalidate after relevant changes rather than treating that count as a test.

## Project map

| Path | Purpose |
| --- | --- |
| `project.godot` | Renderer, Jolt, input actions, plugin enablement, physics layer names |
| `entities/player/player.tscn` | Player body, collision, camera, model, HUD, inventory, interaction, weapon, and vision nodes |
| `entities/player/player_controller.gd` | Movement, mouse aim, and locomotion clip selection |
| `entities/player/player_model.gd` | `PlayerModel` scene API, animation playback, facing, and weapon mounting |
| `entities/player/player_model.tscn` | Imported soldier wrapper, occluded-outline component, and right-arm weapon socket |
| `entities/player/player_footsteps.gd` | Non-positional player footsteps: audio stream, surface pools and playback |
| `entities/player/player_inventory.gd` | Compact grid, equipment slots, weight, and retained-item pickup/drop/move |
| `entities/player/player_interaction.gd` | Hover raycast, pickup input, and active weapon synchronization |
| `entities/player/player_weapon.gd` | Hold-to-fire controller: magazine rounds, cooldown, physical projectiles, headshot crosshair lock |
| `entities/player/player_vision.gd` | `PlayerVision`: cursor-aim heading, eye-height physics ray fan, `VisionMask` updates, and lit-region gating of `VisionGate` entities |
| `entities/projectiles/projectile.gd` / `projectile.tscn` | Physical bullet body: +X-nose flight orientation, impact damage, nearest-ancestor `take_damage` resolution, impact-time `critical_check` authorisation, lifetime |
| `entities/hostile/zombie.gd` / `zombie.tscn` | Zombie AI: sensing, navigation, melee presentation, damage, death and death dissolve |
| `entities/hostile/zombie_hitbox.gd` | Critical head hurtbox on the hostile_head layer, read by crosshair rays only |
| `entities/hostile/footsteps_3d.gd` | Positional zombie footsteps: audio stream, surface pools and playback |
| `entities/hostile/speech_3d.gd` / `sound_effects_3d.gd` | Chance/delay-gated zombie speech and combat sound effects |
| `entities/item.gd` / `entities/item.tscn` | World loot `RigidBody3D`; builds its model from `ItemData` and retains magazine state |
| `data/schema/item_data.gd` / `weapon_data.gd` | Data-driven item and firearm definitions |
| `entities/weapon_visual.gd` | `WeaponVisual` wrapper API: muzzle/ejection sockets, stored weapon data, and shot presentation |
| `data/items/` | Item definition resources, currently `xm_90.tres` |
| `effects/weapons/` | Muzzle and ejection effect scenes |
| `effects/vision/vision_mask.gd` / `vision_mask.tscn` | `VisionMask` presenter: debug fan, top-down mask `SubViewport`, world-XZ dimming quad |
| `effects/vision/vision_dim.gdshader` | Depth-reconstructing world-XZ fog-of-war compositor |
| `ui/hud.gd` / `ui/hud.tscn` | Equipment readout, inventory window, loot tooltip, and crosshair |
| `ui/inventory_window.gd` | Inventory grid, equipment rows, and native drag/drop |
| `ui/loot_description.gd` / `ui/loot_description.tscn` | Cursor-following item tooltip |
| `ui/img/items/` | Item icon textures, currently `xm_90.png` |
| `scripts/occluded_outline.gd` | Reusable occluded-only outline component; per-type colour via its `outline_material` export |
| `scripts/glow_dissolve.gd` | `GlowDissolve`: death dissolve of a visual root via per-mesh `glow_dissolve.tres` overrides; emits `finished` |
| `scripts/one_shot_effect_3d.gd` | `OneShotEffect3D` self-freeing root for transient effects |
| `scripts/combat_contract.gd` | `CombatContract`: shared damage-target and critical-hitbox conventions |
| `scripts/player_aim.gd` | `PlayerAim`: cursor-ray, aim-plane and aim-target geometry for player code |
| `scripts/surface_footstep_tracker.gd` | `SurfaceFootstepTracker`: stride cadence and floor-surface lookup shared by the footstep adapters |
| `scripts/ui_control_utils.gd` | `UIControlUtils`: mouse-transparent Control subtrees and neutral empty-slot textures |
| `scripts/visibility_polygon.gd` | `VisibilityPolygon`: ordered XZ ray-fan endpoints and `is_inside_fan`; physics timing and rendering left to callers |
| `scripts/vision_gate.gd` | `VisionGate`: toggles an entity's visual root from the `vision_gated` group; rendering only |
| `shaders/outline.gdshader` | Stencil/depth-tested inverted-hull outline |
| `shaders/outline.tres` | Default red outline material and size; `outline_green.tres` and `outline_orange.tres` are colour variants |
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

Shared code in `scripts/` is either a `RefCounted` helper (`CombatContract`,
`PlayerAim`, `SurfaceFootstepTracker`, `UIControlUtils`, `VisibilityPolygon`) or
a reusable node component (`occluded_outline.gd`, `GlowDissolve`,
`OneShotEffect3D`, `VisionGate`). Each opens with a file-level doc comment
stating its responsibility and what it deliberately leaves to the caller; the
footstep adapters, for example, keep their audio player and name
`SurfaceFootstepTracker` as the owner of cadence. Entity and UI scripts call
these helpers rather than reimplementing the same geometry or bookkeeping.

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
  the Player root's Y level** (`PlayerAim.plane_point`). It deliberately does
  **not** raycast against walls, props, or other visual geometry.
- Shots do not reuse that body-height point. `PlayerAim.aim_target` intersects
  the cursor ray with the plane at `body_y + aim_height_offset`, so the hit
  already sits on the raised plane; raising a body-height hit afterwards would
  shift its XZ under the angled orthographic camera.
- Do not yaw the Player root to face the cursor: the camera is its child and
  must retain a fixed view. Only the model rotates.
- `PlayerModel.forward_yaw_offset = PI` accounts for the soldier's native +Z
  facing and baked 180° yaw. Recheck this if replacing the character asset.
- The controller chooses idle/walk/sprint; `PlayerModel` owns the
  `AnimationPlayer`, looping, crossfades, playback speed, and smooth facing.
- The Player uses `collision_layer = 4` (numeric; physical layer 3, `player`)
  and `collision_mask = 19` (world, vehicles, and hostiles) so movement detects
  world geometry and hostiles. Check the actual scene before changing this;
  layer/mask mismatches previously made vehicles non-colliding.

## Items, inventory and HUD

Loot is data-driven. `ItemData` (`Resource`) holds the display name,
description, rarity, weight, icon, model scene, and equipment slot;
`WeaponData` extends it with caliber, magazine size, the attachment transform,
weapon effects, and combat tuning (damage, critical multiplier, fire interval,
projectile scene and speed, noise radius). Definitions live in `data/items/` —
currently `xm_90.tres` (XM-90, `blaster-d` wrapped by `xm_90_visual.tscn`,
Common, 4 kg, PRIMARY, 6.5mm, 25 rounds).

- `Item` (`entities/item.tscn`) is a `RigidBody3D` in the `items` group. It
  instantiates `ItemData.model_scene` under its `Model` node and owns runtime
  state such as `rounds_in_magazine`.
- Item nodes are retained, never copied or recreated. Pickup reparents the
  existing `Item` into `PlayerInventory`; moving between grid and equipment only
  changes tracking; drop returns the same node to the world. Magazine state
  therefore survives pickup, storage, equipping, and dropping.
- `PlayerInventory.grid_capacity` (default **16**, i.e. 4x4) is authoritative:
  it bounds storage, valid drop tiles and the inventory window's tile count.
  `max_weight` defaults to **25 kg**. One item occupies one tile: there is no
  multi-tile footprint and no gear stat bonus.
- `can_move_to_grid` / `move_to_grid` and `can_move_to_equipment` /
  `move_to_equipment` are the typed drag/drop API. They validate ownership,
  tile bounds and slot fit, and the `move_*` calls report whether anything
  actually moved; the UI asks the inventory to validate and perform each move
  instead of deciding it from internal state.
- **Tab** toggles the inventory without pausing. **E** picks up the hovered
  item. A second **E** within 0.3 s picks up the nearest item within 2.5 m when
  the sequence began with nothing hovered; a hovered item still takes priority.
  **1** and **2** switch between primary and secondary weapons.
- The inventory window uses Godot's native drag-and-drop. It rebuilds its tiles
  from `grid_capacity` when bound to an inventory, duplicating the authored
  first tile, so the visible grid follows the data instead of a hardcoded
  layout. Dropping on a valid grid tile or equipment slot moves the item.
  Releasing outside the window drops it into the world; a rejected drop inside
  the panel keeps it.
- The loot tooltip follows the cursor (damped and clamped to the viewport) and
  shows icon, rarity, type, description, and weight for the hovered world or
  inventory item. The camera's item-only hover ray can see through geometry,
  but hover feedback and pickup both require a clear player-to-item ray against
  world and vehicle obstacles. Occluded outlines remain visible independently;
  blocked items show no tooltip or yellow crosshair. Double-tap chooses the
  nearest reachable item. Range checks apply to both hover and pickup.
- `InventoryWindow` and `LootDescription` share `UIControlUtils`:
  `ignore_mouse()` makes a panel's Control descendants mouse-transparent so the
  panel is the only drag source and drop target, and `neutral_texture()` builds
  the translucent empty-slot placeholder at the authored icon size.
- The crosshair follows the cursor. It turns yellow while an item is hovered
  and becomes translucent when no weapon is active or its magazine is empty.

`Item.set_carried` hides and freezes carried items, sets `PROCESS_MODE_DISABLED`
so they leave physics, zeroes their velocities and moves them to collision
layer 0 so they cannot intercept weapon or crosshair rays; dropping restores
visibility, physics processing, input picking, and the saved world collision
layer. Only `PlayerInventory` pickup and drop call it.

`PlayerModel` mounts the active weapon under a `BoneAttachment3D` bound to the
`arm-right` bone (`WeaponAttachment/WeaponSocket`). While a weapon is shown, a
fixed one-handed aim rotation is applied to that bone each frame; locomotion
clips keep playing. The imported `holding-right-shoot` clip is full-body, so
`PlayerModel` builds a runtime upper-body-only overlay `AnimationPlayer`
(no `root`/leg tracks) that processes after locomotion (`LOCOMOTION_PRIORITY`
< `AIM_PRIORITY` < `FIRE_OVERLAY_PRIORITY`) and restarts on every shot; it
ends the aim-pose suppression on `animation_finished`, so the aim pose returns
the frame the clip completes. Firing,
projectile damage, and the headshot crosshair lock are handled by
`PlayerWeapon`; there is still no reload.

### Weapon effects

Weapon effects are data-driven. Firing spends ammunition, applies a fire
interval, and damages through physical projectiles rather than hitscan; there
is no reload.

- `WeaponData` adds `muzzle_effect_scene`, `ejection_effect_scene`,
  `fire_sound`, `fire_volume_db`, and `fire_max_distance`.
- A weapon's `model_scene` should be a scene rooted at `WeaponVisual`
  (`entities/weapon_visual.gd`). The wrapper owns the `Muzzle` and
  `EjectionPort` `Marker3D` sockets and stores the mounted `WeaponData` on
  equip; `WeaponVisual.configure()` stores it for the whole presentation
  (effects and audio). Socket getters fall back to the wrapper transform when a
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
- The `Weapon` node (`entities/player/player_weapon.gd`, class
  `PlayerWeapon`) holds the `fire` action to fire. It spends one
  `rounds_in_magazine`, paces shots with `WeaponData.fire_interval`, plays the
  fire clip and effects, spawns `projectile_scene` at an offset above the body
  centre aimed at `PlayerAim.aim_target()` — the cursor's XZ point on the plane
  `aim_height_offset` above the body — and calls `notify_noise` on the `zombies`
  group. The plane is raised before intersecting rather than the hit being
  raised afterwards, which would shift its XZ under the angled camera.
  `aim_height_offset` (default 0.5) keeps centre-of-mass cursor hits from
  sending shots sideways in the orthographic view. The projectile resolves its
  target with `CombatContract.find_damage_target`, the same nearest
  `take_damage(amount, critical)` ancestor the crit check compares against.
  Critical hits are authorised when the crosshair is over that zombie's head
  hitbox at impact time (`PlayerWeapon.is_critical_hit_allowed` through the
  projectile's `critical_check`), using the head-only cursor ray. Walls,
  vehicles or other bodies between the camera and the head do not invalidate
  the lock or the critical rule; the physical projectile must still reach the
  zombie, so a shot stopped by an obstacle deals no damage. There is still no
  reload.

## Zombies

- `entities/hostile/zombie.tscn` is a `CharacterBody3D` in the `zombies` group
  with `NavigationAgent3D`, authored `VisionArea`/`HearingArea`, audio players,
  and the `Zombie` root script.
- STRAGGLERs start unaware. Sight is a periodic `VisionArea` overlap plus an
  unobstructed world/vehicle ray from head height. `notify_noise(position,
  radius)` through the `zombies` group alerts by distance using the larger of
  the weapon radius and the radius of the exported `hearing_shape` inside
  `HearingArea`, as does damage.
  HUNTERs start aware.
- Aware zombies navigate to the player, stop inside `attack_range`, and play
  `attack-melee-right`. The attack is presentation only: it deals no player
  damage, health loss, or knockback.
- Death disables collision, sensors and the head hitbox, zeroes velocity, plays
  `die` with the death vocal and effects, and calls
  `ZombieFootsteps3D.deactivate()` to stop stepping for good. The gate matters:
  after death `move_and_slide()` never runs again, so
  `CharacterBody3D.get_real_velocity()` freezes at its last walking value and
  the stride tracker would keep emitting phantom steps. Speech and sound
  effects need no gate; their call sites are already `dead`-gated and the death
  vocal/sfx finish naturally.
- The corpse lingers for `DEATH_CLEANUP_DELAY` (3 s), then `GlowDissolve`
  dissolves the `ZombieModel` visual root and the zombie frees itself on
  `finished`; without that export it frees when the delay expires.
- `GlowDissolve` (`scripts/glow_dissolve.gd`) is reusable: `start()` gives every
  mesh under `target` a duplicate of `shaders/glow_dissolve.tres` as
  `material_override`, preserves the source material's albedo texture and
  colour plus roughness/metallic (the vendored shader's optional
  `albedo_texture` channel defaults to white; without it textured bodies
  dissolved to flat grey), sizes `front_extent` to about half each mesh's local
  AABB extent along the shader's `direction` (times 1.2), randomises `seed`,
  then animates `dissolve_amount` 0→1 over `dissolve_duration` (default 1 s) and
  emits `finished`. The override replaces `next_pass`, so no occluded outline
  contour lingers on a dissolving body; the shared user-provided MIT shader
  resource is never mutated.
- `HeadAttachment` binds the external `head` bone and holds `HeadHitbox`, a
  `ZombieHitbox` with `critical = true` on layer 32 (hostile_head). It is
  collidable only by crosshair rays; projectiles do not touch it. Damage goes
  to the zombie body's `Zombie.take_damage(amount, critical)`.
- `HitIndicator` (`entities/hostile/hit_indicator.gd`) pops the floating
  damage number from `Zombie.take_damage`. It duplicates its `TextMesh` and
  `StandardMaterial3D` per zombie and sets `BILLBOARD_ENABLED` on the copy so
  numbers face the aerial camera; the authored shared material is never
  mutated.
- The three audio components export `AudioStreamRandomizer` pools only. No
  zombie audio assets exist yet; each method no-ops until a pool is assigned.

## Footsteps and terrain metadata

The player's `Footsteps` node uses `entities/player/player_footsteps.gd` and
extends `AudioStreamPlayer`. It is **non-positional**: sound does not attenuate
with camera distance or fall off behind walls.

Both footstep nodes are thin adapters. `PlayerFootsteps` and
`ZombieFootsteps3D` (positional `AudioStreamPlayer3D`) keep only their audio
stream, their surface pools and the play call; `SurfaceFootstepTracker`
(`scripts/surface_footstep_tracker.gd`) owns the travelled-distance accumulator
and the downward floor ray for both. Zombie pools are empty until assets are
assigned, so zombie steps are silent.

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
- **3 — `player`:** the Player uses numeric layer **4**, mask **19** (world,
  vehicles, and hostiles).
- **4 — `item`:** world Items use numeric layer **8**, mask **1** (world only).
- **5 — `hostile`:** zombies use numeric layer **16**, mask **19** (world,
  vehicles, hostiles). The critical head hitbox is layer 16, mask 0.

Changing `collision_profiles.json` does not update already-imported assets by
itself; reimport the affected assets and rerun validation.

## Occluded-entity outlines

The current first-pass solution for seeing entities behind walls is an
**occluded-only outline**, not wall fading or a character-visibility simulation.
It works for partially obstructed entities without per-frame raycasts.

- Attach `scripts/occluded_outline.gd` to a child node of an entity.
- Assign its exported **Target** to the entity's visual/model root.
- `shaders/outline.tres` supplies the default red appearance; the exported
  `outline_material` selects a variant. `player_model.tscn` assigns
  `shaders/outline_green.tres` (0.2, 1.0, 0.25), `item.tscn` assigns
  `shaders/outline_orange.tres` (1.0, 0.55, 0.1), and zombies keep the red
  default. The variants differ only in `shader_parameter/color`, so per-type
  colour is a scene assignment rather than code.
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

## Player vision

The player sees a cursor-directed cone; the world outside it, or behind a
sight blocker, is dimmed. The lit fan is the 2.5D line-of-sight area: entities
in dimmed areas are hidden with the scene while their gameplay keeps running.
This is a **2.5D visibility fan plus a world-XZ fog-of-war mask**, not a stealth
system.

- Three responsibilities are separate: `VisibilityPolygon`
  (`scripts/visibility_polygon.gd`) owns the ordered XZ ray fan and the
  lit-region test over it; `PlayerVision` (`entities/player/player_vision.gd`)
  supplies the eye, heading, margin and exclusions and runs the queries;
  `VisionMask` (`effects/vision/`) owns the debug fan, the top-down mask
  `SubViewport` and the dimming quad.
- The cone heading follows the **instantaneous cursor aim** (twin-stick),
  derived from `PlayerAim.plane_point` at the Player root's Y. The Player root
  and its child camera never rotate for it; only the model turns.
- `PlayerVision` queries in `_physics_process` and excludes the player RID. A
  cursor sitting on the body keeps the previous polygon and gate state rather
  than thrashing. Exports: `field_of_view_degrees` (110), `vision_range` (12),
  `eye_height` (1.5, above the Player root), `ray_count` (128), `sight_margin`
  (0.35), `blocker_mask`, and `hide_outside_sector` (default true; entity
  gating below). `sight_margin` is passed to `VisibilityPolygon.calculate`, so
  the same extended endpoints drive both the mask and the gates.
- The fan is horizontal at eye height: `ray_count + 1` rays sweep the field of
  view and stop at their first hit or the maximum-range point. It is a single
  height band, so low cover can be seen over and vertical sight through
  openings is approximate.
- Sight blockers are **world + vehicle only** (numeric mask **3**). Items,
  zombies and the critical head hitbox must never block sight; do not widen the
  mask to every physics layer as a shortcut.
- `VisionMask` renders the fan white-on-black through a fixed top-down
  orthographic camera into a square 512×512 `SubViewport`. Only the camera's X
  and Z follow the observer; its height belongs to `vision_mask.tscn`.
  `mask_world_size` (default 32) is a **minimum** coverage: each update expands
  it to the larger of that export and 2.2× the fan's furthest endpoint, so the
  cone can never clip at the mask edge. `update_visibility` consumes endpoints
  that `PlayerVision` already extended by `sight_margin`, which keeps obstacle
  footprints inside the lit region and stops the mask edge shimmering across
  obstacle pixels as the cone moves. The `SubViewport` must stay square — one
  size drives both UV axes, and `VisionMask` logs a one-time error otherwise.
  The mask texture is assigned at runtime in `_ready`, because a serialized
  `ViewportTexture` does not survive scene reloads.
- `VisionMask` also owns the world→UV mapping: in `_ready` it derives
  `mask_axis_u` and `mask_axis_v` from the mask camera basis and pushes them as
  shader uniforms. `vision_dim.gdshader` reconstructs each fragment's world XZ
  from the depth buffer and projects it onto those axes,
  `mask_uv = vec2(dot(rel, axis_u), dot(rel, axis_v)) / mask_world_size + 0.5`,
  so the shader holds no orientation of its own and a mask-camera edit cannot
  silently mirror the cone. `dim_strength` and `desaturation` are exported on
  `VisionMask`.
- Mask failure policy has one failure mode: degenerate or empty polygons keep
  the previous fan instead of clearing the screen. A misconfigured `VisionMask`
  (`fan_mesh` without an `ImmediateMesh`, `dim_quad` without a
  `ShaderMaterial`) logs one error in `_ready` and then never updates.
- `always_visible_radius` (2.5) is pushed as the `min_visible_radius` uniform:
  a soft-edged disc around the observer in XZ that is never dimmed, so the
  player is not darkened at the cone apex. It is evaluated only inside the
  shader's `depth > 0` branch, so the disc cannot brighten the sky. Entity
  gating reads the same export, keeping one radius for the disc and the gate
  rule.
- Draw ordering is a load-bearing invariant: the dim `ShaderMaterial` has
  `render_priority = -128` (authored in `vision_mask.tscn`) so the dim pass
  draws first in the transparent queue; occluded outline hulls and transparent
  VFX then draw on top and stay bright. Raising that priority silently erases
  the outlines.
- The shader treats sky/far-plane depth as unseen. Because materials reading
  `hint_screen_texture` are transparent-queue, transparent VFX (muzzle and
  ejection effects) are not captured by the dimming pass and stay undimmed.
- Entity gating is separate from dimming. `VisionGate`
  (`scripts/vision_gate.gd`) joins the `vision_gated` group and flips only its
  exported `target` visual subtree. `PlayerVision` drives every member from
  `_update_gates` right after `mask.update_visibility`, using the same
  endpoints, so gates and fan cannot disagree and are skipped together on a
  degenerate aim tick. An entity is visible when `hide_outside_sector` is off,
  when it is within `always_visible_radius` of the observer, or when
  `VisibilityPolygon.is_inside_fan` finds its XZ position in the lit polygon
  (one triangle per adjacent endpoint pair). That is the whole 2.5D
  line-of-sight rule: entities hide where the scene dims — outside the cone and
  in wall shadows inside it — and there are no separate rays. Hiding is
  rendering only: physics, AI, navigation and audio keep running, so a hidden
  zombie still advances and attacks. Carried loot stays hidden because the gate
  toggles the model node while pickup hides the item root.
- `zombie.tscn` targets `../ZombieModel` and `item.tscn` targets `../Model`,
  the same roots their `OccludedOutline` uses.
- Debug aids live on the `VisionMask` node: `show_debug_fan` draws the fan in
  the world, and `show_mask_preview` adds a 256 px `TextureRect` of the raw
  mask.
- In `player.tscn`, the `VisionMask` instance and the `Vision` node are
  appended after `Weapon`; `Vision` points at the Player body, the `Camera3D`
  and `VisionMask` through its node exports.
- The HUD is a `Control` drawn on the default 2D canvas, not in the 3D pass,
  so the dimming shader cannot affect it.

Known first-pass limits, kept as explicit non-goals:

- No explored-area memory: only currently visible geometry is bright.
- No corner-directed rays; the polygon cannot be sharper than uniform sampling
  and the generated collision shapes.
- No interaction, hover or pickup gating: loot outside the cone remains
  reachable.
- Entities whose position is in a dimmed area are fully hidden, models and
  outlines included: full occlusion hides an entity entirely. A partially
  visible entity whose position is lit still renders with its occluded outline.
  Hiding zombies behind walls is intentional; hidden still does not mean idle.
- Single height band only: no multi-storey, volumetric or per-floor visibility.

## Validation commands

Run focused checks from the project root. Use timeouts for ad hoc integration
scripts so a failed probe cannot hang indefinitely.

```bash
# Parse-check current project scripts.
godot --headless --path . --check-only --script res://entities/player/player_controller.gd
godot --headless --path . --check-only --script res://entities/player/player_model.gd
godot --headless --path . --check-only --script res://entities/player/player_footsteps.gd
godot --headless --path . --check-only --script res://scripts/occluded_outline.gd
godot --headless --path . --check-only --script res://scripts/glow_dissolve.gd
godot --headless --path . --check-only --script res://scripts/combat_contract.gd
godot --headless --path . --check-only --script res://scripts/player_aim.gd
godot --headless --path . --check-only --script res://scripts/surface_footstep_tracker.gd
godot --headless --path . --check-only --script res://scripts/ui_control_utils.gd

# Parse-check item, inventory, HUD, and weapon-effect scripts.
godot --headless --path . --check-only --script res://data/schema/item_data.gd
godot --headless --path . --check-only --script res://data/schema/weapon_data.gd
godot --headless --path . --check-only --script res://entities/weapon_visual.gd
godot --headless --path . --check-only --script res://entities/item.gd
godot --headless --path . --check-only --script res://entities/player/player_inventory.gd
godot --headless --path . --check-only --script res://entities/player/player_interaction.gd
godot --headless --path . --check-only --script res://entities/player/player_weapon.gd
godot --headless --path . --check-only --script res://entities/projectiles/projectile.gd
godot --headless --path . --check-only --script res://entities/hostile/zombie.gd
godot --headless --path . --check-only --script res://entities/hostile/zombie_hitbox.gd
godot --headless --path . --check-only --script res://entities/hostile/footsteps_3d.gd
godot --headless --path . --check-only --script res://entities/hostile/speech_3d.gd
godot --headless --path . --check-only --script res://entities/hostile/sound_effects_3d.gd
godot --headless --path . --check-only --script res://scripts/one_shot_effect_3d.gd
godot --headless --path . --check-only --script res://ui/hud.gd
godot --headless --path . --check-only --script res://ui/inventory_window.gd
godot --headless --path . --check-only --script res://ui/loot_description.gd

# Parse-check player vision scripts.
godot --headless --path . --check-only --script res://scripts/visibility_polygon.gd
godot --headless --path . --check-only --script res://entities/player/player_vision.gd
godot --headless --path . --check-only --script res://scripts/vision_gate.gd
godot --headless --path . --check-only --script res://effects/vision/vision_mask.gd

# Validate generated collision; exits nonzero on failures.
godot --headless --path . --script res://addons/collision_generator/validate.gd
```

For shader work, also render an unobstructed, fully obstructed, and partially
obstructed entity and inspect the results. A useful outline regression check
is: no outline when visible, contour when hidden, and no filled silhouette.

The player vision cone is in the same category: parse checks cover its scripts,
but the fan registration, mask mapping, dimming and pass ordering only exist on
rendered frames. Confirm with a playtest that the cone follows the cursor
without rotating the Player root or camera, that walls dim the area behind
them, that the player is never dimmed at the apex, and that obstacle edges do
not shimmer as the cone moves. Check that outlines and transparent VFX draw
above the dimming, that entities hide wherever the scene dims — behind walls
inside the cone as well as outside it — and reappear as the cone sweeps. Nearby
entities inside the always-visible radius should stay visible, and hidden
zombies should still advance and attack. Damage numbers should face the camera,
and the HUD stays undimmed. Also check that zombies stop stepping the moment
they die, that corpses dissolve before freeing, and that occluded outlines read
green for the player, orange for items and red for zombies.

Parse-checking does not validate prose. Doc comments carry the behaviour
contracts for shared modules, so keep each file-level `##` block naming the
real owner of shared behaviour (for example `SurfaceFootstepTracker` for
cadence) instead of describing a copy that no longer exists.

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
