# Player vision cone — research and implementation hand-off

Date: 2026-12-07  
Status: first pass implemented — `scripts/visibility_polygon.gd`,
`entities/player/player_vision.gd`, `effects/vision/` and lit-region entity
gating (`scripts/vision_gate.gd`) now exist; see **Player vision** in
`AGENTS.md` for the behaviour that was built and its accepted limits  
Engine context: Godot 4.7.2, Forward Plus, Jolt Physics  
Primary test scene: `levels/test_level.tscn`

## 1. Requested outcome

The player currently sees the scene normally in every direction. The desired feature is a
Project Zomboid-style vision cone:

- The sector and range visible to the player remain normally rendered.
- Areas outside that sector are dimmed.
- Areas behind walls and other sight blockers are dimmed.
- Occlusion should follow the environment closely, including concave shapes and openings,
  rather than merely testing whether an object's centre is visible.

The user specifically liked the segmented visibility shape produced by
[`d-bucur/godot-vision-cone`](https://github.com/d-bucur/godot-vision-cone), but found that
[`Tattomoosa/VisionCone3D`](https://github.com/Tattomoosa/VisionCone3D) did not expose an
equivalent segmented shape.

This document is a hand-off for a future implementation agent. It is not permission to expand
the feature into a full stealth, lighting, or multi-floor simulation without further approval.

## 2. Executive recommendation

Use a **2.5D visibility polygon plus a world-space fog-of-war mask**:

1. Cast a fan of 3D physics rays from the player's eye height across the aiming direction.
2. Flatten the nearest hit points onto the XZ plane.
3. Join adjacent hit points into a triangle fan representing the currently visible region.
4. Render that fan into a visibility texture.
5. Dim the 3D scene outside the visible region.

For the final renderer, prefer sampling the visibility texture using each rendered fragment's
**world XZ position**, reconstructed from the depth buffer in a full-screen spatial
post-processing shader. This avoids the ground-versus-wall-top displacement caused by the
project's angled orthographic camera.

Keep three responsibilities separate:

- **Visibility calculation:** reusable and renderer-independent.
- **Player adaptation:** obtains player position, aim direction, physics world, and exclusions.
- **Mask presentation:** owns the debug mesh, mask viewport, and post-processing effect.

Do not start by maintaining a duplicate 2D physics world, modifying `VisionCone3D` into a
renderer, or placing vision logic inside weapon code.

## 3. Why the referenced plugins do not solve the same problem

### 3.1 `godot-vision-cone`

Its README describes exactly the relevant algorithm:

- Rays are emitted in uniform directions.
- Their results form a shape.
- The shape can be written to `Polygon2D` or `CollisionPolygon2D`.
- `calculate_vision_shape()` exposes the points for other uses.

It also documents that uniform rays are the simple algorithm, while corner-directed rays are a
possible optimisation. The addon is 2D-only, but the visibility-polygon idea transfers directly
to XZ using 3D ray queries.

Source: <https://github.com/d-bucur/godot-vision-cone>

### 3.2 `VisionCone3D`

This addon tracks whether bodies within a cone can be seen. It provides body-sighted and
body-hidden signals, centre or random-vertex visibility probes, and separate masks for visible
bodies and environment occluders.

It does **not** construct a visible-region mesh or texture. Its lack of polygon segments is a
scope difference, not merely a missing rendering setting. It may be useful later for gameplay
queries, but it is not the recommended basis for the dimming mask.

Source: <https://github.com/Tattomoosa/VisionCone3D>

### 3.3 Standard terminology

Useful search terms for further work are:

- 2D visibility polygon
- isovist
- fog-of-war mask
- 2D shadow casting
- ray-cast visibility fan

The standard algorithm and the corner-directed refinement are illustrated at
<https://www.redblobgames.com/articles/visibility/>.

Godot has no single built-in node that calculates this shape and applies the requested visual
post-processing automatically.

## 4. Relevant existing project facts

These facts were inspected in the current project and should be rechecked before editing because
the user may have the live editor open.

| Area | Current behaviour | Consequence for vision |
| --- | --- | --- |
| Player aim | `entities/player/player_controller.gd` calculates `aim_point` with `PlayerAim.plane_point()` | Flatten `aim_point - player.global_position` onto XZ for cursor-centred vision |
| Camera | `entities/player/player.tscn` has an orthographic `Camera3D`, size 9, at approximately 45-degree yaw and pitch | A ground-only overlay will not line up with wall tops and vertical faces |
| Player transform | Only `PlayerModel` yaws; the Player root and its child camera retain a fixed orientation | Do not rotate the Player root to drive the vision cone |
| Player physics | Player layer 4, movement mask 19 | Exclude the player RID from visibility rays |
| World blockers | World is layer 1 and vehicles layer 2 | Initial sight-blocker mask can be numeric 3 (`world + vehicle`) |
| Generated collision | Assets use box, trimesh, convex, or none profiles | Ray precision follows collision, not necessarily the rendered mesh |
| Occluded outlines | `scripts/occluded_outline.gd` renders obstructed contours independently of player sight | Outlines can reveal entities through otherwise dimmed areas unless explicitly gated |
| Loot interaction | Hover and pickup have their own ray/range rules | A visual mask alone does not prevent hover or pickup outside the vision sector |
| Lighting | The test level has a `DirectionalLight3D` and `WorldEnvironment` | A spotlight alone will not produce a clean subtractive fog-of-war effect |
| Weapon aim | `PlayerAim` and `PlayerWeapon` have separate raised-plane shot geometry | Do not alter aiming or projectile behaviour to implement vision |

Relevant files:

- `entities/player/player.tscn`
- `entities/player/player_controller.gd`
- `entities/player/player_model.gd`
- `entities/player/player_interaction.gd`
- `scripts/player_aim.gd`
- `scripts/occluded_outline.gd`
- `levels/test_level.tscn`
- `collision_profiles.json`

## 5. Proposed components

The first pass implements these names and paths; `AGENTS.md` is the current
behaviour reference. The text below remains the design rationale.

### 5.1 `scripts/visibility_polygon.gd`

A small `RefCounted` helper with a file-level doc comment stating that it calculates XZ
visibility but deliberately leaves physics timing and rendering to its caller.

Suggested input:

- `PhysicsDirectSpaceState3D`
- Player/observer world position
- Flattened forward direction
- Eye-height offset
- Field of view in radians
- Maximum range
- Ray count
- Sight-blocker collision mask
- Excluded RIDs

Suggested output:

- Ordered `PackedVector3Array` hit endpoints, or
- Ordered XZ `PackedVector2Array` points plus the observer's XZ origin.

The helper should not create nodes, access the mouse, rotate anything, or know about the HUD.
Keeping it independent makes it reusable for future points of interest or other observers.

### 5.2 `entities/player/player_vision.gd`

A player-owned adapter that:

- Uses exported fixed node references, following project conventions.
- Obtains the observer position and forward direction.
- Runs physics queries from `_physics_process()`.
- Excludes the Player body.
- Passes ordered points to the mask renderer.
- Exposes Inspector tuning for angle, range, eye height, ray count, and blocker mask.

For cursor-centred vision, derive the direction from the existing aim point or repeat the pure
`PlayerAim.plane_point()` calculation with the exported camera. Do not reach into `PlayerModel`
internals. If vision should instead follow the model's smoothed facing, expose that as an
explicit design choice rather than accidentally deriving it from whichever transform is handy.

### 5.3 A separate mask/presentation scene

The presentation component should own:

- A debug `MeshInstance3D` for the triangle fan.
- The top-down mask `SubViewport` and its camera.
- The visibility texture mapping.
- The full-screen dimming material.

This separation allows the ray calculation to be tested without post-processing and allows the
renderer to be replaced without rewriting visibility queries.

## 6. Visibility calculation

### 6.1 Ray fan

For `N` angular intervals, cast `N + 1` rays so both cone boundaries are included. For each ray:

1. Rotate the flattened forward vector around `Vector3.UP`.
2. Raycast from eye position to `eye + direction * vision_range`.
3. Use the first hit's `position` when the hit dictionary is non-empty.
4. Otherwise use the maximum-range endpoint.
5. Preserve angular order.

The observer XZ position plus each adjacent endpoint pair forms one triangle:

```text
(observer_xz, endpoint[i]_xz, endpoint[i + 1]_xz)
```

No general-purpose polygon triangulation is required because this radial result is star-shaped
with respect to the observer.

### 6.2 GDScript-shaped sketch

This is an algorithm sketch, not a drop-in implementation:

```gdscript
var forward := aim_point - player.global_position
forward.y = 0.0
if forward.length_squared() < 0.000001 or ray_count < 2:
	return PackedVector3Array()
forward = forward.normalized()

var eye := player.global_position + Vector3.UP * eye_height
var endpoints := PackedVector3Array()
var exclude: Array[RID] = [player.get_rid()]
var query := PhysicsRayQueryParameters3D.create(eye, eye, blocker_mask, exclude)
var space := player.get_world_3d().direct_space_state

for index in range(ray_count + 1):
	var weight := float(index) / float(ray_count)
	var angle := lerpf(-field_of_view * 0.5, field_of_view * 0.5, weight)
	var direction := forward.rotated(Vector3.UP, angle)
	query.from = eye
	query.to = eye + direction * vision_range
	var hit := space.intersect_ray(query)
	var endpoint := query.to
	if not hit.is_empty():
		endpoint = hit["position"]
	endpoints.append(endpoint)

return endpoints
```

Run direct physics-space queries during `_physics_process()`. Godot's ray-casting documentation
warns that accessing the physics space outside that callback can conflict with a locked physics
space.

Sources:

- <https://docs.godotengine.org/en/4.7/tutorials/physics/ray-casting.html>
- <https://docs.godotengine.org/en/4.7/classes/class_physicsdirectspacestate3d.html>
- <https://docs.godotengine.org/en/4.7/classes/class_physicsrayqueryparameters3d.html>

### 6.3 Collision behaviour

Start with `world + vehicle` (numeric mask 3). Items, zombies, and the critical-head hitbox
should not silently become sight blockers merely because they are physics objects.

A single horizontal eye-height fan is intentionally a 2.5D approximation:

- A tall wall blocks the rays.
- A low prop below eye height may not block them, representing sight over that prop.
- A solid window collider will block sight unless given separate vision-specific collision.
- Stairs, multiple storeys, and vertical sight through openings are not fully represented.

If these distinctions become important, introduce a deliberately designed `vision_blocker`
layer or per-floor visibility setup. Do not broaden the mask to every physics layer as a shortcut.

## 7. Rendering recommendation

### 7.1 Stage A: debug the polygon first

Render the fan as an unshaded white `ImmediateMesh` or `ArrayMesh` before adding any dimming.
`ImmediateMesh` is documented as suitable for geometry updated every frame; `ArrayMesh` is the
general procedural-mesh API.

Sources:

- <https://docs.godotengine.org/en/4.7/tutorials/3d/procedural_geometry/immediatemesh.html>
- <https://docs.godotengine.org/en/4.7/classes/class_arraymesh.html>

Disable shadow casting for this debug/presentation geometry. Verify triangle winding; Godot uses
clockwise winding for front faces. A two-sided debug material can remove winding as a variable
while diagnosing an empty mask.

### 7.2 Stage B: generate a world-XZ mask

A practical mask setup is:

1. Give a `SubViewport` its own small world containing only the fan and an orthographic camera.
2. Clear the viewport to black.
3. Render the fan white and unshaded.
4. Point the camera downward and cover a known world-space rectangle around the player.
5. Pass the mask centre and world dimensions to the compositing shader.

The mask camera can follow the player in XZ without copying the gameplay camera's pitch or yaw.
Keep its orientation fixed so the XZ-to-UV mapping remains simple. Test UV orientation with a
known asymmetric point; a top-down camera can introduce a Z/UV sign flip if the transforms are
not kept explicit.

Outside the mask rectangle, visibility should evaluate to zero.

### 7.3 Stage C: composite using reconstructed world position

For consistent opaque world geometry, use the full-screen spatial-quad technique from Godot's
advanced post-processing tutorial:

- Read the scene through `hint_screen_texture`.
- Read depth through `hint_depth_texture`.
- Reconstruct view and then world position with `INV_PROJECTION_MATRIX` and `INV_VIEW_MATRIX`.
- Sample the visibility mask at the reconstructed world XZ position.
- Mix between the original scene colour and its dimmed/desaturated variant.

The core documented reconstruction is:

```glsl
vec4 world = INV_VIEW_MATRIX * INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
vec3 world_position = world.xyz / world.w;
```

Forward Plus uses the reversed-Z/`[0, 1]` NDC path documented for Forward+ and Mobile. Follow
the current 4.7 tutorial rather than copying older pre-4.3 full-screen-quad snippets.

Source: <https://docs.godotengine.org/en/4.7/tutorials/shaders/advanced_postprocessing.html>

Conceptual mask mapping; the implementation owns this via derived axes (see `AGENTS.md`):

```glsl
vec2 rel = world_position.xz - mask_center_xz;
vec2 mask_uv = vec2(dot(rel, mask_axis_u), dot(rel, mask_axis_v)) / mask_world_size + vec2(0.5);
```

`VisionMask` derives `mask_axis_u`/`mask_axis_v` from the mask camera basis and treats
`mask_world_size` as a minimum that auto-expands to fit the fan. Confirm the rendered result
rather than re-deriving the mapping here.

### 7.4 Why not only draw the fan over the ground?

The gameplay camera looks down at an angle. A wall's top and vertical faces do not occupy the
same screen position as the wall's XZ footprint. Consequently, these simple presentations can
produce misleading results on 3D geometry:

- A transparent dark quad placed on the floor.
- A ground-only visibility mesh expected to shade walls correctly.
- Projecting ground hit points with `Camera3D.unproject_position()` and treating the resulting
  2D polygon as a universal scene mask.

Those approaches can still be useful for a deliberately floor-only prototype. They should not be
accepted as proof that walls, props, entities, and partial occlusion render correctly.

A CanvasItem-only post-process also does not provide the 3D depth reconstruction needed for the
recommended world-position lookup. See
<https://docs.godotengine.org/en/4.7/tutorials/shaders/custom_postprocessing.html>.

### 7.5 Transparency and existing outlines require rendered testing

Godot documents that the 3D screen texture is copied after opaque geometry but before
transparent geometry. Transparent objects are therefore not captured in that screen copy.
Materials reading the screen texture also have ordering constraints.

Source: <https://docs.godotengine.org/en/4.7/tutorials/shaders/screen-reading_shaders.html>

This matters because the project already has stencil/next-pass occluded outlines and transparent
weapon effects. The first post-processing prototype must inspect whether those elements:

- Are dimmed with the world,
- Render after the dimmer and remain bright, or
- Interfere with the full-screen effect.

Do not assume headless shader compilation proves the result. If the simple post-process cannot
produce the intended ordering, evaluate a separate scene viewport/composite or a material-level
world-XZ mask. `CompositorEffect` is another possible avenue, but it is experimental in the 4.7
documentation and should not be the first dependency chosen without a rendered proof of need.

## 8. Alternatives considered

### 8.1 `SpotLight3D` with shadows

A shadowed spotlight provides real 3D light occlusion, but it is primarily additive lighting.
With the existing environment and directional light, it does not directly mean “normal inside
vision, uniformly dimmed outside.” It also couples the gameplay effect to PBR lighting, shadow
resolution, attenuation, and performance.

Godot documents a significant performance cost for real-time shadow-casting lights. Light
projectors require shadows and are limited to Forward+/Mobile.

Source: <https://docs.godotengine.org/en/4.7/classes/class_light3d.html>

Recommendation: reasonable for a flashlight experiment, not the baseline fog-of-war solution.

### 8.2 Downward `Decal`

Decals are supported by the project's Forward Plus renderer and project along their AABB, down
Y by default. A world-XZ texture projected onto opaque level geometry is a plausible world-only
experiment.

However, decals modify projected material channels rather than compositing the final rendered
scene. Godot also documents that they cannot affect underlying material transparency. Entities,
transparent effects, and exact final-brightness behaviour would need separate work.

Source: <https://docs.godotengine.org/en/4.7/classes/class_decal.html>

Recommendation: keep as an alternative for level geometry, not the default universal dimmer.

### 8.3 `VisionCone3D` body signals alone

Dimming whole bodies based on visible/hidden signals cannot represent a partially visible wall,
floor region, or arbitrary room shape. It also does not produce a visible-area texture.

Recommendation: optional gameplay-detection supplement, not the rendering solution.

### 8.4 `FogVolume`, occlusion culling, and screen notifiers

These address atmospheric rendering, rendering optimisation, and camera-screen notification
respectively. They are not player line-of-sight or fog-of-war systems.

## 9. Accuracy and performance guidance

### 9.1 Uniform rays are an approximation

More rays improve angular resolution, but the polygon edges between samples remain linear
approximations. The result also cannot be more detailed than the generated physics shapes.

If corners are not crisp enough, add rays directed at relevant obstacle corners with a tiny
positive and negative angular offset. Cache static blocker geometry before attempting this.
Do not make corner extraction the first implementation milestone.

Do not base generic corner extraction on `PhysicsDirectSpaceState3D.intersect_ray()`'s
`face_index`: Godot documents a valid face index only for `ConcavePolygonShape3D`, while this
project also generates box and convex shapes.

### 9.2 Initial budget

A reasonable prototype starting point is:

- One observer only.
- 128 rays, with 256 as a quality comparison.
- Updates every physics tick.
- No corner optimisation.
- A modest mask resolution, increased only after inspecting edge quality.

These are tuning starting points, not measured performance guarantees. Profile physics query
time, mask rendering, and post-processing separately.

Reuse the query object and packed arrays where practical. The `exclude` array returned by
`PhysicsRayQueryParameters3D` is documented as copied on read, so mutating a retrieved copy does
not update the query; assign and reuse exclusion arrays deliberately.

Updating only when the player moves is insufficient: cursor direction can change while stationary,
and vehicles or future doors can change occlusion. Update every physics tick initially, then
optimise from measurements.

## 10. Gameplay and presentation decisions to make explicitly

The following should not be decided accidentally by the renderer:

1. **Cone heading:** instantaneous cursor aim or the model's smoothed facing?
   Recommended first pass: cursor aim, matching the existing twin-stick presentation.
2. **Unseen brightness:** dimmed, desaturated, completely black, or previously-seen memory?
   Recommended first pass: current visibility only, with a configurable dim factor and no memory.
3. **Blocking walls:** should the blocking wall itself remain normal while the region behind it
   dims? A floor visibility polygon does not automatically answer this for every wall surface.
4. **Entities:** are unseen zombies and loot merely dimmed with the scene, hidden entirely, or
   still outlined? Recommended first pass: visual scene dimming only, followed by an explicit
   gameplay decision.
5. **Interaction:** should loot hover/pickup require inclusion in the cone in addition to the
   existing reachability checks? The mask alone does not enforce this.
6. **Height scope:** is one floor/height band sufficient? Recommended first pass: yes.
7. **Special blockers:** should windows, rails, and low cover use dedicated sight collision?
   Recommended first pass: world and vehicles only; add special cases after inspecting results.

If entity visibility must be gated later, use an explicit point/body query: range and angle test,
then an eye-to-target physics ray. Do not infer authoritative gameplay visibility solely from a
low-resolution display texture.

The existing `occluded_outline.gd` behaviour is independent of this feature. Leaving it unchanged
may be correct for an accessibility-focused outline mode, but it will defeat any intention to
hide unseen zombies or items completely.

## 11. Suggested implementation sequence

### Milestone 1 — calculation and debug geometry

- Add the reusable visibility-polygon helper.
- Add the player adapter and exported tuning.
- Render only the debug fan; do not change scene brightness yet.
- Verify direction, range, first-hit endpoints, and collision mask.

### Milestone 2 — mask viewport

- Render the fan into the top-down mask viewport.
- Display the raw mask in a temporary UI `TextureRect` for diagnosis.
- Verify XZ scale, centre, orientation, and UV sign with asymmetric geometry.

### Milestone 3 — depth-aware dimming

- Add the full-screen spatial post-process.
- Reconstruct world position and sample the mask.
- Inspect walls, wall tops, corners, openings, props, zombies, loot, outlines, and transparent VFX.
- Keep the HUD outside the dimming effect.

### Milestone 4 — approved integration only

After the visual behaviour was accepted, the following went in as a lit-fan + radius gate
(`VisibilityPolygon.is_inside_fan` plus `VisionMask.always_visible_radius`, through
`VisionGate` under `PlayerVision.hide_outside_sector`):

- Outline gating — implemented: entities in dimmed areas are hidden with their outlines
  (including wall shadows inside the cone).
- Zombie visibility rules — implemented: lit fan (`is_inside_fan`) plus `always_visible_radius`,
  rendering only (physics, AI and audio keep running).

Still open:

- Loot hover/pickup gating.
- Corner-directed rays.
- Explored-area memory.
- Per-floor masks or dedicated sight blockers.

Each remaining item is a separate design decision, not a prerequisite for the first complete
visual prototype. The hit-indicator billboard added alongside this work is unrelated scope.

## 12. Validation and acceptance criteria

### 12.1 Script and resource checks

After adding a new `class_name`, run:

```bash
godot --headless --path . --import
```

Parse-check every new or edited script with focused commands such as:

```bash
godot --headless --path . --check-only --script res://entities/player/player_vision.gd
godot --headless --path . --check-only --script res://scripts/visibility_polygon.gd
godot --headless --path . --check-only --script res://scripts/vision_gate.gd
godot --headless --path . --check-only --script res://effects/vision/vision_mask.gd
```

Use the actual resulting paths. Re-run existing parse checks for any existing script that was
modified. Collision regeneration should not be necessary for the baseline feature; if collision
is changed, reimport affected assets and run:

```bash
godot --headless --path . --script res://addons/collision_generator/validate.gd
```

### 12.2 Required rendered checks

Headless checks cannot validate this feature's central behaviour. Inspect actual rendered frames
for at least:

1. Open ground with no blocker: full sector visible to maximum range.
2. Straight wall: area behind it dimmed, with no obvious leak through the wall.
3. Concave corner and a trimesh opening: visibility follows the collision opening.
4. Partial occlusion: visible and hidden regions coexist correctly.
5. Wall front, back, top, and vertical faces: no ground-plane/pitch-offset masking artifact.
6. Player stationary while the cursor rotates: cone updates without rotating Player root/camera.
7. Player moving and rotating simultaneously: mask remains registered to the world.
8. Outside angle and outside range: both dim as intended.
9. Zombie and loot behind a wall: verify the chosen outline/tooltip policy.
10. Muzzle/ejection effects and other transparent materials: verify pass ordering.
11. Inventory and loot UI: remain undimmed and usable.

### 12.3 Functional acceptance

- Visible sector remains normally rendered; unseen area uses the chosen dim treatment.
- Occlusion follows the designated sight-blocker collision, not zombie/item collision by accident.
- The camera retains its existing fixed aerial orientation.
- Weapon aim, firing, movement, inventory, and pickup behaviour remain unchanged unless a later
  requirement explicitly changes them.
- No duplicate 2D collision world is required.
- No unbounded node, mesh, texture, or array creation occurs every frame.
- Visual quality and frame cost are checked together before increasing ray or mask resolution.

## 13. First-pass non-goals

Unless the user asks otherwise, keep these out of the initial implementation:

- Full volumetric or arbitrary vertical visibility.
- Multi-storey visibility.
- Persistent explored-area memory.
- Soft physically accurate shadows.
- GPU shadow-map or compute-shader visibility.
- Corner-sweep optimisation.
- Hiding or changing AI behaviour for every entity type.
- A new third-party addon dependency.
- Changes to generated asset collision.

## 14. Hand-off summary

The recommended first complete implementation is intentionally small:

```text
Player cursor aim
  -> ordered eye-height 3D ray fan on XZ
  -> ordered nearest-hit endpoints
  -> triangle fan
  -> top-down white-on-black mask viewport
  -> depth-aware world-XZ post-process
  -> normal visible scene / dimmed unseen scene
```

Start with the debug fan and prove the physics shape. Then prove the mask mapping. Only then add
post-processing. Keep outlines, interaction gating, entity visibility, wall-surface policy, and
multi-floor support as explicit follow-up decisions rather than hidden side effects.

No rendered prototype was created during this research, so the shader pass ordering and exact
wall treatment remain implementation-time visual validation tasks, not established results.
