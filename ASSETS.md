# Realistic assets: what to download and where it goes

Everything in the game currently uses graybox placeholders. Each one has a
slot for a real asset, so you can swap them in one at a time. The game keeps
working throughout.

Log every asset you add in `CREDITS.md` (name, author, URL and license).
CC-BY licenses require attribution.

| What | Source | License | Account |
|---|---|---|---|
| Zombie characters and animations | [Mixamo](https://www.mixamo.com) | Free for use in games; you can't redistribute the raw files | Adobe (free) |
| Guns | [Sketchfab](https://sketchfab.com), filtered to *Downloadable* + CC-BY or CC0 | per model | Sketchfab (free) |
| Wall/floor textures (**done**) | [Poly Haven](https://polyhaven.com/textures), [ambientCG](https://ambientcg.com) | CC0 | none |
| Night sky HDRI (**done**) | [Poly Haven HDRIs](https://polyhaven.com/hdris) | CC0 | none |
| Props (barrels, crates, furniture) | [Poly Haven models](https://polyhaven.com/models), Sketchfab | CC0 / per model | none / Sketchfab |
| Sounds | [Freesound](https://freesound.org) (check each file's license), [Sonniss GDC bundles](https://sonniss.com/gameaudiogdc) | per file / royalty-free | Freesound (free) |

---

## 1. Zombies (Mixamo)

**Download** (Mixamo → sign in):

1. **Characters** tab → search `zombie` → pick 2–3 characters.
   Download each one as **FBX Binary, With Skin, T-pose**.
2. **Animations** tab, with one of those characters selected, search for and download:
   - `Zombie Walk` (tick **In Place**)
   - `Zombie Running` (tick **In Place**)
   - `Zombie Attack` (or `Zombie Punching`)
   - `Zombie Death`
   - `Zombie Idle` (optional)

   Download each one as **FBX Binary, Without Skin, 30 fps**.

**Put them in** `assets/zombies/`: characters in `assets/zombies/characters/`,
animations in `assets/zombies/anims/`.

**Hook them up in Godot:**

1. For each animation FBX: double-click it in the FileSystem dock to open
   **Advanced Import Settings** → expand **Animation** → select the animation
   (`mixamo_com`) → tick **Save to File** → choose a path such as
   `assets/zombies/anims/walk.res` → **Reimport**.
2. Open `scenes/zombie.tscn`, select the root `Zombie` node and, in the Inspector:
   - **Model → Model Variants**: add each character `.fbx`.
   - **Animations → Walk/Run/Attack/Death/Idle Animation**: drag in the
     `.res` files from step 1.
   - If the feet slide, adjust **Walk Animation Speed** / **Run Animation
     Speed** (the speeds, in m/s, that the animations were authored at).
3. Run the game. The zombie code finds the model's `AnimationPlayer`, or adds
   one, and installs these animations. Faster zombies use the run animation.

If an animation doesn't play (the character stays in a T-pose), the animation
and the character were imported with different node paths. Download the
animations from the same character you're using, or use the Blender route
below.

*Blender alternative:* import the character and all the animation FBXs into one
Blender file, push each action to the NLA, and export a single `.glb`. Name the
actions `walk`, `run`, `attack` and `death`; the zombie matches names by
substring, so `Zombie Walk` also works. Add that `.glb` to Model Variants and
leave the Animation resource slots empty.

## 2. Weapons (Sketchfab)

For each weapon in `data/weapons/` (p9, ranger, hornet, sentinel, longbow,
reaper, howler, thrasher, raptor):

1. On Sketchfab, search for something similar (for example "pistol", "pump
   shotgun", "smg", "assault rifle", "dmr", "lmg", "revolver", "auto shotgun",
   "bolt action sniper"). Filter to **Downloadable** and the **CC-BY** or
   **CC0** license, and prefer models under ~20k triangles.
2. Download the **glTF** version and unzip it into `assets/weapons/<id>/`.
3. Open `data/weapons/<id>.tres` in the Inspector → **Presentation**:
   - **View Model** and **World Model**: drag in the `.gltf`/`.glb`.
   - Tune **View Model Offset / Rotation Degrees / Scale** until it sits
     right in first person. The barrel should point down **-Z**.
4. Add the author and URL to `CREDITS.md`.

Optional: free first-person arms are rare. Search Sketchfab for "fps arms
rigged" (CC-BY). Without arms the floating guns look fine for a prototype.

## 3. Map surfaces and sky (done)

These are already downloaded from Poly Haven (CC0) and applied:

| Material | Texture |
|---|---|
| `floor_tile.tres` | Floor Tiles 06 |
| `floor_asphalt.tres` | Asphalt 02 |
| `floor_concrete.tres` | Concrete Floor Worn 001 |
| `wall_plaster.tres` | Painted Plaster Wall |
| `wall_brick.tres` | Red Brick 03 |
| `wall_concrete.tres` | Cracked Concrete Wall |
| `wood.tres` | Weathered Brown Planks |
| `metal.tres` | Rusty Metal 02 |
| Sky | Moonlit Golf (2K HDRI) |

The files are in `assets/environment/`. `tools/apply_environment.gd` wired them
in: albedo, OpenGL normal, roughness and AO maps on world-aligned triplanar
materials, scaled to each texture's real-world size. It also put the HDRI on
the sky, lighting the scene. To swap one, download another Poly Haven texture
into the same folder, change its id in that script, and run it again:

```bash
godot --headless --path . --script res://tools/apply_environment.gd
```

To tune the look by hand, open `scenes/main.tscn` → **WorldEnvironment**: sky
brightness is the Sky material's **Energy Multiplier**, overall night light
is **Ambient Light → Energy**, and fog is **Fog → Density**.

When you add new texture files, set them to **VRAM Compressed** with
**Mipmaps** on in the Import dock (and **Normal Map: Enable** for normal maps).
Otherwise they shimmer and use a lot of memory.

## 4. Machines, the box and doors

Each machine is a prefab in `scenes/prefabs/`. Open one and replace the meshes
under the **Model** node with a real model: a vending machine for the perks, a
wooden weapon crate for the mystery box, industrial machinery for the forge,
boarded-up planks for the doors. **Keep** `Model/Label`, `Model/Body` (the
collider; resize its shape to fit), `Model/Light` and `InteractShape`. The
scripts find those by name. The perk machine recolours `Model/Panel` per perk,
so either keep a mesh named `Panel` or skip the colour.

## 5. Props

Drag `.glb` props from Poly Haven into `scenes/main.tscn` under
**Level/Geometry**. For anything zombies should walk around, select its mesh →
**Mesh** menu → **Create Collision Shape** (static body). The navigation mesh
is rebuilt from static colliders every time the level loads.

## 6. Sounds

- Guns: set **Fire Sound** / **Reload Sound** in each `data/weapons/<id>.tres`.
- Zombies: add groans to **Audio → Groan Sounds** in `scenes/zombie.tscn`.

`.wav` and `.ogg` files both work. Keep gunshots short.

## Licensing notes

- **Mixamo:** free to use in a game you release, including commercially, but
  you may not share the raw downloaded files as assets. If the project goes on
  a public Git host, keep `assets/zombies/` out of it. Add it to `.gitignore`.
- **CC-BY** (much of Sketchfab): credit the author in-game or in your credits.
- **CC0** (Poly Haven, ambientCG): no requirements.
