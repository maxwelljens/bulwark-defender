# Credits

All 3D models in `models/` are from [Kenney](https://www.kenney.nl) and are
released under [CC0 1.0 Universal](https://creativecommons.org/publicdomain/zero/1.0/).
Attribution is not required, but is given here as a matter of courtesy.

| Kit | Version | Release date | Notes |
| --- | --- | --- | --- |
| Blaster Kit | 2.1 | 2025-07-31 | |
| Building Kit | 1.0 | 2025-03-29 | |
| Car Kit | 3.1 | 2026-04-02 | |
| Furniture Kit | 2.0 | 2018-10-20 | Vertex-colored, no textures |
| Mini Characters | 2.0 | 2026-11-07 | |
| Train Kit | 1.1 | 2024-09-22 | Additional credits: Guus Vermeulen, Tony Schaer |

## Shaders

`shaders/glow_dissolve.gdshader` is [Mesh Dissolve with Glowing Edge for Godot
4](https://gennai.itch.io) by gennai, released under the [MIT
License](https://opensource.org/licenses/MIT). Copyright (c) 2026 gennai. The
project's material for it is `shaders/glow_dissolve.tres`.

The project added an optional `albedo_texture` channel to the shader (white by
default, so behaviour is unchanged when unset), so textured bodies keep their
look while dissolving. The rest of the shader is unmodified and its MIT header
is preserved.

## Preview images

`previews/` mirrors the original kit layout and holds the PNG preview renders.
A `.gdignore` there keeps Godot from importing them as game textures; delete it
if you want them visible in the editor's FileSystem dock.

Support Kenney: [donate](https://www.kenney.nl/donate) ·
[Patreon](https://www.patreon.com/kenney)
