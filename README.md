# Gen 2 Dex

Adds the complete Johto Pokedex (#152-251) to Gen1Recomp as real, catchable
species — not just a sprite reskin. Real Gen 2 base stats, types (including
Dark and Steel, which don't exist in vanilla Gen 1), catch rates, growth
rates, evolutions, and Crystal-style battle sprites, placed into real Kanto
routes by theme.

**[Full species reference (POKEDEX.md)](POKEDEX.md)** — every Pokemon added,
with its sprite, type, base stats, catch rate, evolution, and exactly where
(and how likely) it is to spawn in the wild. Generated straight from
`main.lua`, so it never drifts out of sync with the actual code.

## What's in it

- **100 species**, #152 (Chikorita) through #251 (Celebi).
- **Dark and Steel types**, registered with their real Gen 2/3-era matchups
  (this engine has no Fairy type, so that's the accurate chart for the era
  this mod targets).
- **Evolutions**, adapted to this engine's real mechanics (see "Engine
  limits" below for exactly what changed and why).
- **Thematic wild placement**: new species are woven into existing Kanto
  routes based on the vanilla encounter table's own theme (Power Plant gets
  Mareep/Elekid, Viridian Forest gets Hoothoot/Ledyba/Spinarak/Pineco,
  Pokemon Tower gets Murkrow/Misdreavus, and so on) — not a flat random
  chance on every route. These are weighted additions through **Extended
  Encounter Table**, preserving native slots and composing with other mods.
  Aquatic placements use surfing tables; other placements use grass/indoor
  tables. Missing or inactive tables are skipped with a warning.
- **Gen 2 on trainer teams** (opt-in): NPC trainers can have some of their
  Gen 1 Pokemon swapped for Gen 2 counterparts. Two maps are used together —
  the Gen 2 evolutions this mod adds (a trainer's Golbat becomes Crobat, Onix
  a Steelix, Scyther a Scizor, Eevee an Espeon, and so on) plus a curated
  same-niche table for the rest (Rattata->Sentret, Pidgey->Hoothoot,
  Growlithe->Houndour, Geodude->Phanpy, Abra->Natu, ...). Which slots flip is
  **deterministic per trainer** — a given trainer always fields the same team
  across rematches instead of re-rolling every battle — and how many flip is
  set by the NPC GEN2 TEAMS option. Boss signature moves (Brock's Bide, the
  Elite Four's coverage move, the Champion's starter) still apply to whatever
  now sits in that slot.
- **EVO INFO menu**: a new entry in each Pokemon's party-menu action list
  (next to STATS / SWITCH) opens a page listing that species' evolutions and
  the exact condition for each — each with its 16x16 party icon — with Gen 1
  and Gen 2 lines shown together and tagged `[GEN1]` / `[GEN2]`, plus an
  "evolves from" section. It reads the live evolution data, so it always
  matches what the game will actually do (including this mod's added lines,
  e.g. Eevee showing Espeon/Umbreon alongside the three Gen 1 eeveelutions).
- The three Johto starters (Chikorita/Cyndaquil/Totodile) have their own
  small wild-spawn chance instead, since they have no canon wild habitat.
- The 6 legendaries/mythical (Raikou, Entei, Suicune, Lugia, Ho-Oh, Celebi)
  are **one-time static encounters** — the same mechanism the vanilla game
  already uses for Zapdos/Articuno/Moltres/Mewtwo (a scripted map object,
  walk up and interact, gone for good once you win or catch it). Real Gen 2
  splits these into two different mechanics (Lugia/Ho-Oh/Celebi are fixed
  one-time spots; Raikou/Entei/Suicune roam the whole region after a story
  trigger) — this mod gives all 6 a fixed spot instead of building a full
  roaming system:
  - Raikou — Power Plant
  - Entei — Pokemon Mansion 1F
  - Suicune — Seafoam Islands B1F
  - Lugia — Seafoam Islands B4F
  - Ho-Oh — Pokemon Tower 7F
  - Celebi — Viridian Forest

  Coordinates are placed near a confirmed-walkable vanilla object on each
  map rather than guessed blind, but aren't in-game verified yet — if one
  doesn't appear or can't be reached, that's a coordinate/range tweak to
  report, not a redesign. They're also still reachable through the DEBUG
  option below, for quick testing.

## Options (in the mod's option menu)

- **STARTER SPAWN** — OFF/RARE/COMMON/ALWAYS chance to find a wild starter.
- **ROUTE GEN2 SPAWNS** — ON/OFF for all the thematic route placements.
  Set this in the launcher before starting the game; changes require a restart.
- **NPC GEN2 TEAMS** — OFF/RARE/HALF/ALWAYS: fraction of a trainer's eligible
  Gen 1 Pokemon that are swapped for their Gen 2 counterparts (default OFF).
- **DEBUG: ANY PORTED** — forces every wild encounter to a random pick from
  all 100 species in this mod, ignoring route theme and the other two
  options. Meant for testing/checking things out, not normal play.

Route percentages in the species reference are approximate targets with no
other encounter mods and STARTER SPAWN set to OFF. The library rounds integer
weights to 256 possible rolls. Every level in the original range is retained
as a fixed-level slot, so individual levels can have slightly different odds.
Other mods adding slots change the relative shares. STARTER SPAWN remains an
override after table selection and can replace a native or added encounter.

## Engine limits (and how this mod works around them)

Gen1Recomp's evolution system only supports `LEVEL`, `ITEM`, and `TRADE` —
there's no generic friendship/happiness stat and no "trade while holding an
item" mechanic. Real Gen 2 uses both for several evolutions. This mod
substitutes:

- **Friendship evolutions** (Golbat->Crobat, Chansey->Blissey, Pichu/Cleffa/
  Igglybuff-> their Gen 1 forms) become flat `LEVEL` evolutions.
- **"Trade while holding X" evolutions** (Onix->Steelix, Scyther->Scizor,
  Seadra->Kingdra, Poliwhirl->Politoed, Slowpoke->Slowking, Porygon->
  Porygon2) become plain `TRADE` — no item requirement.
- **"Sun Stone" evolutions** (Gloom->Bellossom, Sunkern->Sunflora): the
  engine's stone recognition is a hardcoded list of the 5 real Gen 1 stones,
  not a registry a mod can extend, so a new "Sun Stone" item would silently
  never trigger. Both use `WATER_STONE` instead.
- **Eevee** already used 3 of the 5 real stones (Fire/Water/Thunder). Its
  two new evolutions take the two it didn't: `LEAF_STONE` -> Espeon,
  `MOON_STONE` -> Umbreon.
- **Tyrogue** is the one real mechanic that ported cleanly: it evolves at
  level 20 into whichever of Hitmonlee/Hitmonchan/Hitmontop its actual
  Attack/Defense stats favor, via three custom `evolution_methods` (no
  simplification needed there).
- **Unown** ships as a single form (the letter A) rather than all 26 —
  implementing the real letter-forme system wasn't worth the scope here.

## Sprites

Battle sprites are Pokemon Crystal rips (front animated-game-style,
statically used here) via [PokeAPI/sprites](https://github.com/PokeAPI/sprites)
(CC0-licensed compilation; the artwork itself is © The Pokémon Company /
Nintendo / Game Freak / Creatures, same as any Pokemon fan content). Front
sprites use the repo's pre-made transparent variant; back sprites had no
transparent source anywhere in the repo for Gen 2, so they're flood-filled
from the original opaque rips in this mod's own build step.

## Install

Install and enable [Extended Encounter Table 1.0.0 or later](https://github.com/xmiq-gen1recomp/extended_encounter_table) first (mod ID
`extended_encounter_table`). It is a required dependency, loaded before this
mod, and is distributed separately.

Import the release zip through the launcher (FIND MODS / Import), or drop
the folder into `mods/gen2_dex`. If you have the old `gen2_starters` mod,
remove it first — this mod replaces it and both claim overlapping content.

## Development checks

With Python and `lupa` installed, run the encounter integration checks against
a checkout of the dependency:

```sh
python tools/test_encounters.py --library ../extended_encounter_table/main.lua
```

Add `--game-data-root <pokemon-love2d folder>` to check imported Red, Blue and
Yellow tables instead of fixtures. The checks use Lua 5.1 and the actual
library with a simulated content registry and hook host; they do not launch
the game or alter imported data. Regenerate the species reference with
`python tools/gen_pokedex_doc.py` after editing placements.

## License

MIT (this repo's code). Sprite artwork is Nintendo/Game Freak/Creatures IP,
used the same way every sprite-based fan mod for this game already does.
