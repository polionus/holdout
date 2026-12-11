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
| Props (**done**) | [Poly Haven models](https://polyhaven.com/models) | CC0 | none |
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

## 3. Map surfaces, sky and props (done)

All downloaded from Poly Haven (CC0) and in the repository; CREDITS.md lists
every file and author.

| Material | Texture |
|---|---|
| `floor_tile.tres` | Floor Tiles 06 (4K) |
| `floor_asphalt.tres` | Asphalt 02 (4K) |
| `floor_concrete.tres`, `wall_concrete.tres` | Concrete Floor Worn 001 (4K) |
| `wall_plaster.tres` | Painted Plaster Wall (4K) |
| `wall_brick.tres` | Red Brick 03 (4K) |
| `wood.tres` | Weathered Brown Planks (2K) |
| `metal.tres` | Rusty Metal 02 (2K) |
| Sky | Moonlit Golf (2K HDRI) |

Textures are in `assets/environment/textures/`, props (46 glTF models at 2K)
in `assets/environment/props/<id>/`.

- `tools/apply_environment.gd` builds the materials from the textures
  (albedo, OpenGL normal, roughness and AO on world-aligned triplanar UVs,
  scaled to each texture's real-world size). To swap a texture, download
  another Poly Haven set into the material's folder, change its id in the
  script, and run it again.
- `tools/build_map.gd` builds `scenes/main.tscn`: walls, roofs, every prop
  placement, lights, sky, fog and the gameplay objects. To move or add a prop,
  edit the list in `_prop_list()` there and rerun it.

```bash
godot --headless --path . --script res://tools/apply_environment.gd
godot --headless --path . --script res://tools/build_map.gd
```

When you add texture files, set them to **VRAM Compressed** with **Mipmaps**
on in the Import dock (and **Normal Map: Enable** for normal maps). Otherwise
they shimmer and use a lot of memory.

## 4. Machines, the box and doors (done)

The prefabs in `scenes/prefabs/` now use Poly Haven models: the mystery box is
a Wooden Military Crate (its lid opens), the Arc Forge is built on an Old
Military Compressor, and doors are a Large Iron Gate whose halves slide
apart. Perk machines are still simple cabinets; a vending-machine model can
replace the meshes under **Model**. Keep `Model/Label`, `Model/Body`,
`Model/Light`, `InteractShape` and the perk machine's `Model/Panel`: the
scripts find them by name. `tools/bootstrap.gd` regenerates these prefabs.

## 5. More props

Add a Poly Haven model id to `_prop_list()` in `tools/build_map.gd` after
downloading it into `assets/environment/props/<id>/`; the tool adds a
collider fitted to its bounds, and the navigation mesh is rebuilt from
colliders every time the level loads.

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
