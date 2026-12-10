# Gen 2 Dex — species reference

Every species this mod adds: sprite, type(s), base stats (HP/Atk/Def/Spe/Spc), catch rate, growth rate, evolution, and where it spawns in the wild (route/area, the approximate target share per encounter step on that route, and the level range) — generated straight from `main.lua`'s `SPECIES`, `ROUTE_ADDITIONS`, `LEGENDARY_SPOTS`, and `:patch(...)` calls, so it can't drift out of sync with the code. Regenerate with `python tools/gen_pokedex_doc.py`.

Wild percentages are approximate targets for the weighted extended tables, with STARTER SPAWN set to OFF and no other encounter mods. Native slots remain present; integer weights and 256-roll rounding affect actual odds. Aquatic placements use surfing tables; other placements use grass/indoor tables. Missing or inactive tables are skipped. The starter override can replace any table result. See the main README for details.

| # | Sprite | Name | Type | HP/Atk/Def/Spe/Spc | Catch | Growth | Evolves | Wild location (chance, level) |
|---|---|---|---|---|---|---|---|---|
| 152 | ![Chikorita](assets/chikorita_front.png) | Chikorita | Grass | 45/49/65/45/57 | 45 | MEDIUM_SLOW | Lv16 -> BAYLEEF | *Any route, low chance — STARTER SPAWN option* |
| 153 | ![Bayleef](assets/bayleef_front.png) | Bayleef | Grass | 60/62/80/60/72 | 45 | MEDIUM_SLOW | Lv32 -> MEGANIUM | *Evolution only — from CHIKORITA at Lv16* |
| 154 | ![Meganium](assets/meganium_front.png) | Meganium | Grass | 80/82/100/80/92 | 45 | MEDIUM_SLOW | - | *Evolution only — from BAYLEEF at Lv32* |
| 155 | ![Cyndaquil](assets/cyndaquil_front.png) | Cyndaquil | Fire | 39/52/43/65/55 | 45 | MEDIUM_SLOW | Lv14 -> QUILAVA | *Any route, low chance — STARTER SPAWN option* |
| 156 | ![Quilava](assets/quilava_front.png) | Quilava | Fire | 58/64/58/80/73 | 45 | MEDIUM_SLOW | Lv36 -> TYPHLOSION | *Evolution only — from CYNDAQUIL at Lv14* |
| 157 | ![Typhlosion](assets/typhlosion_front.png) | Typhlosion | Fire | 78/84/78/100/97 | 45 | MEDIUM_SLOW | - | *Evolution only — from QUILAVA at Lv36* |
| 158 | ![Totodile](assets/totodile_front.png) | Totodile | Water | 50/65/64/43/46 | 45 | MEDIUM_SLOW | Lv18 -> CROCONAW | *Any route, low chance — STARTER SPAWN option* |
| 159 | ![Croconaw](assets/croconaw_front.png) | Croconaw | Water | 65/80/80/58/61 | 45 | MEDIUM_SLOW | Lv30 -> FERALIGATR | *Evolution only — from TOTODILE at Lv18* |
| 160 | ![Feraligatr](assets/feraligatr_front.png) | Feraligatr | Water | 85/105/100/78/81 | 45 | MEDIUM_SLOW | - | *Evolution only — from CROCONAW at Lv30* |
| 161 | ![Sentret](assets/sentret_front.png) | Sentret | Normal | 35/46/34/20/40 | 255 | MEDIUM_FAST | Lv15 -> FURRET | ROUTE_1 (~5.3%, Lv2-4)<br>ROUTE_2 (~4.7%, Lv3-5) |
| 162 | ![Furret](assets/furret_front.png) | Furret | Normal | 85/76/64/90/50 | 90 | MEDIUM_FAST | - | *Evolution only — from SENTRET at Lv15* |
| 163 | ![Hoothoot](assets/hoothoot_front.png) | Hoothoot | Normal/Flying | 60/30/30/50/46 | 255 | MEDIUM_FAST | Lv20 -> NOCTOWL | VIRIDIAN_FOREST (~4.5%, Lv4-7) |
| 164 | ![Noctowl](assets/noctowl_front.png) | Noctowl | Normal/Flying | 100/50/50/70/91 | 90 | MEDIUM_FAST | - | *Evolution only — from HOOTHOOT at Lv20* |
| 165 | ![Ledyba](assets/ledyba_front.png) | Ledyba | Bug/Flying | 40/20/30/55/60 | 255 | FAST | Lv18 -> LEDIAN | VIRIDIAN_FOREST (~4.5%, Lv3-6) |
| 166 | ![Ledian](assets/ledian_front.png) | Ledian | Bug/Flying | 55/35/50/85/83 | 90 | FAST | - | ROUTE_24 (~4.0%, Lv17-19)<br>ROUTE_25 (~3.0%, Lv17-19) |
| 167 | ![Spinarak](assets/spinarak_front.png) | Spinarak | Bug/Poison | 40/60/40/30/40 | 255 | FAST | Lv22 -> ARIADOS | VIRIDIAN_FOREST (~4.5%, Lv3-6) |
| 168 | ![Ariados](assets/ariados_front.png) | Ariados | Bug/Poison | 70/90/70/40/65 | 90 | FAST | - | ROUTE_24 (~4.0%, Lv17-19)<br>ROUTE_25 (~3.0%, Lv17-19) |
| 169 | ![Crobat](assets/crobat_front.png) | Crobat | Poison/Flying | 85/90/80/130/75 | 90 | MEDIUM_FAST | - | *Evolution only — from GOLBAT at Lv45* |
| 170 | ![Chinchou](assets/chinchou_front.png) | Chinchou | Water/Electric | 75/38/38/67/56 | 190 | SLOW | Lv27 -> LANTURN | ROUTE_19 (~7.0%, Lv15-30)<br>ROUTE_20 (~3.5%, Lv15-25) |
| 171 | ![Lanturn](assets/lanturn_front.png) | Lanturn | Water/Electric | 125/58/58/67/76 | 75 | SLOW | - | ROUTE_20 (~3.5%, Lv25-35)<br>SEAFOAM_ISLANDS_B3F (~10.0%, Lv27-31)<br>SEAFOAM_ISLANDS_B4F (~10.0%, Lv29-33) |
| 172 | ![Pichu](assets/pichu_front.png) | Pichu | Electric | 20/40/15/60/35 | 190 | MEDIUM_FAST | Lv10 -> PIKACHU | ROUTE_2 (~4.7%, Lv2-4) |
| 173 | ![Cleffa](assets/cleffa_front.png) | Cleffa | Normal | 50/25/28/15/50 | 150 | FAST | Lv10 -> CLEFAIRY | MT_MOON_1F (~10.0%, Lv8-10)<br>MT_MOON_B1F (~10.0%, Lv9-11)<br>MT_MOON_B2F (~5.0%, Lv9-11) |
| 174 | ![Igglybuff](assets/igglybuff_front.png) | Igglybuff | Normal | 90/30/15/15/30 | 170 | FAST | Lv10 -> JIGGLYPUFF | ROUTE_5 (~10.0%, Lv14-16) |
| 175 | ![Togepi](assets/togepi_front.png) | Togepi | Normal | 35/20/65/20/53 | 190 | FAST | Lv20 -> TOGETIC | SAFARI_ZONE_NORTH (~8.0%, Lv20) |
| 176 | ![Togetic](assets/togetic_front.png) | Togetic | Normal/Flying | 55/40/85/40/93 | 75 | FAST | - | *Evolution only — from TOGEPI at Lv20* |
| 177 | ![Natu](assets/natu_front.png) | Natu | PSYCHIC/Flying | 40/50/45/70/58 | 190 | MEDIUM_SLOW | Lv25 -> XATU | ROUTE_9 (~6.0%, Lv16-18)<br>ROCK_TUNNEL_1F (~6.0%, Lv16-19) |
| 178 | ![Xatu](assets/xatu_front.png) | Xatu | PSYCHIC/Flying | 65/75/70/95/83 | 75 | MEDIUM_SLOW | - | *Evolution only — from NATU at Lv25* |
| 179 | ![Mareep](assets/mareep_front.png) | Mareep | Electric | 55/40/40/35/55 | 235 | MEDIUM_SLOW | Lv15 -> FLAAFFY | POWER_PLANT (~7.0%, Lv28-32) |
| 180 | ![Flaaffy](assets/flaaffy_front.png) | Flaaffy | Electric | 70/55/55/45/70 | 120 | MEDIUM_SLOW | Lv30 -> AMPHAROS | *Evolution only — from MAREEP at Lv15* |
| 181 | ![Ampharos](assets/ampharos_front.png) | Ampharos | Electric | 90/75/85/55/103 | 45 | MEDIUM_SLOW | - | *Evolution only — from FLAAFFY at Lv30* |
| 182 | ![Bellossom](assets/bellossom_front.png) | Bellossom | Grass | 75/80/95/50/95 | 45 | MEDIUM_SLOW | - | *Evolution only — from GLOOM + WaterStone* |
| 183 | ![Marill](assets/marill_front.png) | Marill | Water | 70/20/50/40/35 | 190 | FAST | Lv18 -> AZUMARILL | ROUTE_6 (~10.0%, Lv15-17) |
| 184 | ![Azumarill](assets/azumarill_front.png) | Azumarill | Water | 100/50/80/50/65 | 75 | FAST | - | *Evolution only — from MARILL at Lv18* |
| 185 | ![Sudowoodo](assets/sudowoodo_front.png) | Sudowoodo | Rock | 70/100/115/30/48 | 65 | MEDIUM_FAST | - | ROUTE_10 (~10.0%, Lv18-21) |
| 186 | ![Politoed](assets/politoed_front.png) | Politoed | Water | 90/75/75/70/95 | 45 | MEDIUM_SLOW | - | *Evolution only — from POLIWHIRL (trade)* |
| 187 | ![Hoppip](assets/hoppip_front.png) | Hoppip | Grass/Flying | 35/35/40/50/45 | 255 | MEDIUM_SLOW | Lv18 -> SKIPLOOM | ROUTE_11 (~6.0%, Lv15-17) |
| 188 | ![Skiploom](assets/skiploom_front.png) | Skiploom | Grass/Flying | 55/45/50/80/55 | 120 | MEDIUM_SLOW | Lv27 -> JUMPLUFF | *Evolution only — from HOPPIP at Lv18* |
| 189 | ![Jumpluff](assets/jumpluff_front.png) | Jumpluff | Grass/Flying | 75/55/70/110/70 | 45 | MEDIUM_SLOW | - | *Evolution only — from SKIPLOOM at Lv27* |
| 190 | ![Aipom](assets/aipom_front.png) | Aipom | Normal | 55/70/55/85/48 | 45 | FAST | - | ROUTE_24 (~4.0%, Lv15-18) |
| 191 | ![Sunkern](assets/sunkern_front.png) | Sunkern | Grass | 30/30/30/30/30 | 235 | MEDIUM_SLOW | - | ROUTE_1 (~5.3%, Lv2-4) |
| 192 | ![Sunflora](assets/sunflora_front.png) | Sunflora | Grass | 75/75/55/30/95 | 120 | MEDIUM_SLOW | - | *Evolution only* |
| 193 | ![Yanma](assets/yanma_front.png) | Yanma | Bug/Flying | 65/65/45/95/60 | 75 | MEDIUM_FAST | - | SAFARI_ZONE_EAST (~5.0%, Lv20-25) |
| 194 | ![Wooper](assets/wooper_front.png) | Wooper | Water/Ground | 55/45/45/15/25 | 255 | MEDIUM_SLOW | Lv20 -> QUAGSIRE | ROUTE_12 (~10.0%, Lv15-17) |
| 195 | ![Quagsire](assets/quagsire_front.png) | Quagsire | Water/Ground | 95/85/85/35/65 | 90 | MEDIUM_SLOW | - | *Evolution only — from WOOPER at Lv20* |
| 196 | ![Espeon](assets/espeon_front.png) | Espeon | PSYCHIC | 65/65/60/110/113 | 45 | MEDIUM_FAST | - | *Evolution only — from EEVEE + LeafStone* |
| 197 | ![Umbreon](assets/umbreon_front.png) | Umbreon | Dark | 95/65/110/65/95 | 45 | MEDIUM_FAST | - | *Evolution only — from EEVEE + MoonStone* |
| 198 | ![Murkrow](assets/murkrow_front.png) | Murkrow | Dark/Flying | 60/85/42/91/47 | 30 | MEDIUM_SLOW | - | POKEMON_TOWER_3F (~10.0%, Lv18-22)<br>POKEMON_TOWER_4F (~10.0%, Lv18-22) |
| 199 | ![Slowking](assets/slowking_front.png) | Slowking | Water/PSYCHIC | 95/75/80/30/105 | 70 | MEDIUM_FAST | - | *Evolution only — from SLOWPOKE (trade)* |
| 200 | ![Misdreavus](assets/misdreavus_front.png) | Misdreavus | Ghost | 60/60/60/85/85 | 45 | FAST | - | POKEMON_TOWER_5F (~10.0%, Lv20-24)<br>POKEMON_TOWER_6F (~10.0%, Lv20-24) |
| 201 | ![Unown](assets/unown_front.png) | Unown | PSYCHIC | 48/72/48/48/60 | 225 | MEDIUM_FAST | - | CERULEAN_CAVE_1F (~6.0%, Lv45-50) |
| 202 | ![Wobbuffet](assets/wobbuffet_front.png) | Wobbuffet | PSYCHIC | 190/33/58/33/46 | 45 | MEDIUM_FAST | - | SAFARI_ZONE_WEST (~8.0%, Lv20-25) |
| 203 | ![Girafarig](assets/girafarig_front.png) | Girafarig | Normal/PSYCHIC | 70/80/65/85/78 | 60 | MEDIUM_FAST | - | ROUTE_22 (~10.0%, Lv3-6) |
| 204 | ![Pineco](assets/pineco_front.png) | Pineco | Bug | 50/65/90/15/35 | 190 | MEDIUM_FAST | Lv31 -> FORRETRESS | VIRIDIAN_FOREST (~4.5%, Lv4-7) |
| 205 | ![Forretress](assets/forretress_front.png) | Forretress | Bug/Steel | 75/90/140/40/60 | 75 | MEDIUM_FAST | - | *Evolution only — from PINECO at Lv31* |
| 206 | ![Dunsparce](assets/dunsparce_front.png) | Dunsparce | Normal | 100/70/70/45/65 | 190 | MEDIUM_FAST | - | DIGLETTS_CAVE (~10.0%, Lv18-22) |
| 207 | ![Gligar](assets/gligar_front.png) | Gligar | Ground/Flying | 65/75/105/85/50 | 60 | MEDIUM_SLOW | - | VICTORY_ROAD_1F (~10.0%, Lv38-42) |
| 208 | ![Steelix](assets/steelix_front.png) | Steelix | Steel/Ground | 75/85/200/30/60 | 25 | MEDIUM_FAST | - | *Evolution only — from ONIX (trade)* |
| 209 | ![Snubbull](assets/snubbull_front.png) | Snubbull | Normal | 60/80/50/30/40 | 190 | FAST | Lv23 -> GRANBULL | ROUTE_2 (~4.7%, Lv3-5) |
| 210 | ![Granbull](assets/granbull_front.png) | Granbull | Normal | 90/120/75/45/60 | 75 | FAST | - | *Evolution only — from SNUBBULL at Lv23* |
| 211 | ![Qwilfish](assets/qwilfish_front.png) | Qwilfish | Water/Poison | 65/95/75/85/55 | 45 | MEDIUM_FAST | - | SEAFOAM_ISLANDS_1F (~10.0%, Lv25-28) |
| 212 | ![Scizor](assets/scizor_front.png) | Scizor | Bug/Steel | 70/130/100/65/68 | 25 | MEDIUM_FAST | - | *Evolution only — from SCYTHER (trade)* |
| 213 | ![Shuckle](assets/shuckle_front.png) | Shuckle | Bug/Rock | 20/10/230/5/230 | 190 | MEDIUM_FAST | - | MT_MOON_B2F (~5.0%, Lv10-13) |
| 214 | ![Heracross](assets/heracross_front.png) | Heracross | Bug/Fighting | 80/125/75/85/68 | 45 | SLOW | - | SAFARI_ZONE_EAST (~5.0%, Lv20-25) |
| 215 | ![Sneasel](assets/sneasel_front.png) | Sneasel | Dark/Ice | 55/95/55/115/55 | 60 | MEDIUM_SLOW | - | VICTORY_ROAD_2F (~10.0%, Lv40-44) |
| 216 | ![Teddiursa](assets/teddiursa_front.png) | Teddiursa | Normal | 60/80/50/40/50 | 120 | MEDIUM_FAST | Lv30 -> URSARING | ROUTE_25 (~3.0%, Lv15-18) |
| 217 | ![Ursaring](assets/ursaring_front.png) | Ursaring | Normal | 90/130/75/55/75 | 60 | MEDIUM_FAST | - | *Evolution only — from TEDDIURSA at Lv30* |
| 218 | ![Slugma](assets/slugma_front.png) | Slugma | Fire | 40/40/40/20/55 | 190 | MEDIUM_FAST | Lv38 -> MAGCARGO | POKEMON_MANSION_1F (~6.0%, Lv24-28) |
| 219 | ![Magcargo](assets/magcargo_front.png) | Magcargo | Fire/Rock | 50/50/120/30/80 | 75 | MEDIUM_FAST | - | *Evolution only — from SLUGMA at Lv38* |
| 220 | ![Swinub](assets/swinub_front.png) | Swinub | Ice/Ground | 50/50/40/50/30 | 225 | SLOW | Lv33 -> PILOSWINE | SEAFOAM_ISLANDS_B1F (~6.0%, Lv20-24) |
| 221 | ![Piloswine](assets/piloswine_front.png) | Piloswine | Ice/Ground | 100/100/80/50/60 | 75 | SLOW | - | *Evolution only — from SWINUB at Lv33* |
| 222 | ![Corsola](assets/corsola_front.png) | Corsola | Water/Rock | 55/55/85/35/75 | 60 | FAST | - | ROUTE_19 (~7.0%, Lv15-20) |
| 223 | ![Remoraid](assets/remoraid_front.png) | Remoraid | Water | 35/65/35/65/50 | 190 | MEDIUM_FAST | Lv25 -> OCTILLERY | ROUTE_20 (~3.5%, Lv15-20) |
| 224 | ![Octillery](assets/octillery_front.png) | Octillery | Water | 75/105/75/45/90 | 75 | MEDIUM_FAST | - | *Evolution only — from REMORAID at Lv25* |
| 225 | ![Delibird](assets/delibird_front.png) | Delibird | Ice/Flying | 45/55/45/75/55 | 45 | FAST | - | SEAFOAM_ISLANDS_B2F (~10.0%, Lv24-28) |
| 226 | ![Mantine](assets/mantine_front.png) | Mantine | Water/Flying | 65/40/70/70/110 | 25 | SLOW | - | ROUTE_20 (~3.5%, Lv20-25) |
| 227 | ![Skarmory](assets/skarmory_front.png) | Skarmory | Steel/Flying | 65/80/140/70/55 | 25 | SLOW | - | ROUTE_23 (~10.0%, Lv40-44) |
| 228 | ![Houndour](assets/houndour_front.png) | Houndour | Dark/Fire | 45/60/30/65/65 | 120 | SLOW | Lv24 -> HOUNDOOM | ROCK_TUNNEL_B1F (~10.0%, Lv20-23) |
| 229 | ![Houndoom](assets/houndoom_front.png) | Houndoom | Dark/Fire | 75/90/50/95/95 | 45 | SLOW | - | *Evolution only — from HOUNDOUR at Lv24* |
| 230 | ![Kingdra](assets/kingdra_front.png) | Kingdra | Water/Dragon | 75/95/95/85/95 | 25 | MEDIUM_FAST | - | *Evolution only — from SEADRA (trade)* |
| 231 | ![Phanpy](assets/phanpy_front.png) | Phanpy | Ground | 90/60/60/40/40 | 120 | MEDIUM_FAST | Lv25 -> DONPHAN | ROUTE_9 (~6.0%, Lv16-19) |
| 232 | ![Donphan](assets/donphan_front.png) | Donphan | Ground | 90/120/120/50/60 | 60 | MEDIUM_FAST | - | *Evolution only — from PHANPY at Lv25* |
| 233 | ![Porygon2](assets/porygon2_front.png) | Porygon2 | Normal | 85/80/90/60/100 | 45 | MEDIUM_FAST | - | *Evolution only — from PORYGON (trade)* |
| 234 | ![Stantler](assets/stantler_front.png) | Stantler | Normal | 73/95/62/85/75 | 45 | SLOW | - | ROUTE_25 (~3.0%, Lv20-24) |
| 235 | ![Smeargle](assets/smeargle_front.png) | Smeargle | Normal | 55/20/35/75/33 | 45 | MEDIUM_FAST | - | ROUTE_11 (~6.0%, Lv15-18) |
| 236 | ![Tyrogue](assets/tyrogue_front.png) | Tyrogue | Fighting | 35/35/35/35/35 | 45 | MEDIUM_FAST | Lv20 (Atk>Def) -> HITMONLEE<br>Lv20 (Def>Atk) -> HITMONCHAN<br>Lv20 (Atk=Def) -> HITMONTOP | ROCK_TUNNEL_1F (~6.0%, Lv17-20) |
| 237 | ![Hitmontop](assets/hitmontop_front.png) | Hitmontop | Fighting | 50/95/95/70/73 | 45 | MEDIUM_FAST | - | *Evolution only — from TYROGUE at Lv20 (Atk=Def)* |
| 238 | ![Smoochum](assets/smoochum_front.png) | Smoochum | Ice/PSYCHIC | 45/30/15/65/75 | 45 | MEDIUM_FAST | Lv30 -> JYNX | SEAFOAM_ISLANDS_B1F (~6.0%, Lv20-24) |
| 239 | ![Elekid](assets/elekid_front.png) | Elekid | Electric | 45/63/37/95/60 | 45 | MEDIUM_FAST | Lv30 -> ELECTABUZZ | POWER_PLANT (~7.0%, Lv28-33) |
| 240 | ![Magby](assets/magby_front.png) | Magby | Fire | 45/75/37/83/63 | 45 | MEDIUM_FAST | Lv30 -> MAGMAR | POKEMON_MANSION_1F (~6.0%, Lv24-28) |
| 241 | ![Miltank](assets/miltank_front.png) | Miltank | Normal | 95/80/105/100/55 | 45 | SLOW | - | ROUTE_1 (~5.3%, Lv8-12) |
| 242 | ![Blissey](assets/blissey_front.png) | Blissey | Normal | 255/10/10/55/105 | 30 | FAST | - | *Evolution only — from CHANSEY at Lv45* |
| 243 | ![Raikou](assets/raikou_front.png) | Raikou | Electric | 90/85/75/115/108 | 3 | SLOW | - | *Static encounter: POWER_PLANT (Lv45, one-time)* |
| 244 | ![Entei](assets/entei_front.png) | Entei | Fire | 115/115/85/100/83 | 3 | SLOW | - | *Static encounter: POKEMON_MANSION_1F (Lv45, one-time)* |
| 245 | ![Suicune](assets/suicune_front.png) | Suicune | Water | 100/75/115/85/103 | 3 | SLOW | - | *Static encounter: SEAFOAM_ISLANDS_B1F (Lv45, one-time)* |
| 246 | ![Larvitar](assets/larvitar_front.png) | Larvitar | Rock/Ground | 50/64/50/41/48 | 45 | SLOW | Lv30 -> PUPITAR | VICTORY_ROAD_3F (~8.0%, Lv40-45) |
| 247 | ![Pupitar](assets/pupitar_front.png) | Pupitar | Rock/Ground | 70/84/70/51/68 | 45 | SLOW | Lv55 -> TYRANITAR | *Evolution only — from LARVITAR at Lv30* |
| 248 | ![Tyranitar](assets/tyranitar_front.png) | Tyranitar | Rock/Dark | 100/134/110/61/98 | 45 | SLOW | - | *Evolution only — from PUPITAR at Lv55* |
| 249 | ![Lugia](assets/lugia_front.png) | Lugia | PSYCHIC/Flying | 106/90/130/110/122 | 3 | SLOW | - | *Static encounter: SEAFOAM_ISLANDS_B4F (Lv55, one-time)* |
| 250 | ![Ho-Oh](assets/hooh_front.png) | Ho-Oh | Fire/Flying | 106/130/90/90/132 | 3 | SLOW | - | *Static encounter: VICTORY_ROAD_2F (Lv55, one-time)* |
| 251 | ![Celebi](assets/celebi_front.png) | Celebi | PSYCHIC/Grass | 100/100/100/100/100 | 45 | MEDIUM_SLOW | - | *Static encounter: VIRIDIAN_FOREST (Lv40, one-time)* |
