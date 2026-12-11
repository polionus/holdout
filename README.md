# Holdout

![Holdout start room](docs/screenshot.png)

A round-based zombie survival game in Godot 4.7: wall weapons, a mystery box,
perk machines, a weapon upgrade machine, buyable doors, and zombies that get
more numerous, tougher and faster every round.

## Run it

Open Godot, click **Import**, choose this folder's `project.godot`, then press
**F5**. Or, from this folder:

```bash
godot --path .
```

## Controls

| Key | Action |
|---|---|
| WASD / Space / Shift | Move / jump / sprint |
| Left / right mouse | Fire / aim down sights |
| R | Reload (restart after dying) |
| E | Buy or use what you're looking at |
| V | Melee |
| 1 2 3, Q, mouse wheel | Switch weapon |
| Esc | Release the mouse (click to recapture) |

## How it plays

- **Points:** 10 per hit, 60 per kill, 100 per headshot kill, 130 per melee
  kill. You start with 500.
- **Rounds** (`scripts/world/round_manager.gd`): zombie count is
  `4 + 2.5r + 0.18r²` (6 → 47 → 126 at rounds 1/10/20). Health is
  `150 + 100(r−1)` up to round 9, then ×1.1 per round. From round 3 on, a
  growing share of zombies run. At most 24 are alive at once.
- **Map:** the start room, a courtyard (door 1000) and a workshop (door 1250,
  reachable from either side). Opening a door activates that area's zombie
  spawns.
- **Wall weapons:** Ranger 12 (500) and Hornet SMG (1000) in the start room;
  Sentinel Rifle (1200) and Longbow DMR (1500) in the courtyard. Buying again
  refills ammo for half price (3000 once upgraded).
- **Mystery box** (courtyard, 950): a random weapon you don't already have,
  including box-only weapons: Reaper LMG, Howler .50, Thrasher Auto-Shotgun,
  Raptor Bolt Sniper.
- **Perks** (at most 4):

  | Perk | Price | Effect |
  |---|---|---|
  | Iron Hide | 2500 | 250 health |
  | Quick Hands | 3000 | 2× reload speed |
  | Rapid Fire | 2000 | +33% fire rate |
  | Second Wind | 1500 | Get back up once; you lose your perks |
  | Fleet Foot | 2000 | +15% speed |
  | Pack Mule | 4000 | A third weapon slot |

- **Arc Forge** (workshop, 5000): hand over the weapon you're holding and
  collect it 4 s later, upgraded (2.5× damage, 1.5× magazine, 2× reserve,
  new name). Collect it within 15 s or the forge keeps it.

## Where things are

```
scenes/main.tscn            the level (edit the map here)
scenes/player.tscn          player (tune speeds and health in the Inspector)
scenes/zombie.tscn          zombie (assign realistic models here)
scenes/prefabs/             wall buy, mystery box, perk machine, forge, door
data/weapons/*.tres         one file per weapon: stats, price, models, sounds
materials/*.tres            shared map materials (add textures here)
scripts/autoload/game.gd    points, rounds, zones, perk table, input map
scripts/world/round_manager.gd   round scaling formulas
tools/smoke_test.gd         automated check of every system
tools/bootstrap.gd          generated the content above (see warning below)
```

To add a perk, add an entry to `perk_info` in `game.gd` and give the effect a
`has_perk("...")` check in `player.gd`. To add a weapon, duplicate a `.tres`
in `data/weapons/` and give it a new `id`; it joins the mystery box pool
automatically.

## Realistic assets

See **[ASSETS.md](ASSETS.md)** for which free assets to download (Mixamo
zombies, Sketchfab guns, Poly Haven textures and HDRIs, Freesound audio) and
exactly where each one plugs in.

## Tools

Check that everything still works after a change:

```bash
godot --headless --path . --fixed-fps 60 --quit-after 4000 --script res://tools/smoke_test.gd
```

`tools/bootstrap.gd` generated the scenes, weapon files and materials.
**Don't re-run it** after editing those files in the editor: it overwrites
them.

## License

The code is under the [MIT License](LICENSE). Third-party assets keep their
own licenses; [CREDITS.md](CREDITS.md) lists each one. Mixamo zombie files
are not in this repository because Mixamo's terms don't allow redistributing
them; [ASSETS.md](ASSETS.md) explains how to download them yourself.
