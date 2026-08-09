-- Gen 2 Dex — the full Johto dex (#152-251) as real, catchable Pokémon,
-- placed into real Kanto routes/areas by theme. Built in three batches:
-- #152-181 (starters through Ampharos), #182-211 (Bellossom through
-- Qwilfish), #212-251 (Scizor through Celebi, incl. the 6 legendaries/
-- mythical, which are dex-complete but deliberately not wild-placed).
-- ---------------------------------------------------------------------------
-- Engine seams (see the gen1recomp source, and mods/cindrake/main.lua for the
-- original proof-of-concept this is built on):
--   * mod.content.pokemon:register(id, record) -> adds a species to data.pokemon
--     (schema: src/mods/Schemas.lua R.pokemon). types/growthRate/moves must
--     already exist; evolutions.species may forward-reference a species
--     registered later in this same file (resolved after every mod loads).
--   * mod.content.pokemon:patch(id, partial) -> extends an EXISTING vanilla
--     species, e.g. adding Crobat onto Golbat's evolutions list.
--   * mod.content.type_chart:register -> DARK and STEEL don't exist in Gen 1's
--     chart; registered here with real Gen2/3-era matchups (pre-Fairy, the
--     only era this engine could ever represent). Verified against the live
--     ROM-imported chart at yellow/data/generated/type_chart.lua for exact
--     shape ({attacker,defender,multiplier}, x10 fixed point) and to confirm
--     the GHOST>PSYCHIC_TYPE Gen1 bug (0x) is already faithfully present, so
--     nothing needed there.
--   * mod.content.constants:patch("dexSize", n) -> extend the Pokédex bound
--     past vanilla's 151 so PokedexMenu's 1..dexSize loop reaches these.
--   * pokemon.sprite hook -> serve front/back art from this mod's own PNGs
--     (Crystal-style rips, transparency-fixed — see the two-step pipeline in
--     scratchpad/fix_sprites.py: front re-fetched from the crystal/transparent
--     variant + cropped to content bbox, back flood-filled from all 4 corners
--     since no transparent back variant exists anywhere in the source repo).
--   * encounter.species hook -> route-aware wild placement. Gen1's encounter
--     tables are a FIXED 10-slot bucket system (src/world/Encounter.lua,
--     constants.encounterBuckets) and EVERY vanilla route already uses all 10
--     slots (verified against the live encounters.lua — no free slots
--     anywhere), so adding species by patching slots/buckets would mean
--     hand-rebalancing probability math on every touched route: real, but
--     high blast-radius if the arithmetic is wrong. Safer + already-proven
--     (CINDRAKE): roll AFTER the vanilla pick, gated by ctx.mapId, and
--     probabilistically substitute. Doesn't touch a single byte of vanilla
--     encounter data, so vanilla encounters are provably unaffected even if
--     this hook has a bug.
--
-- Known engine gaps discovered while building this batch (see
-- [[gen1recomp-mod-dev]] memory for the full writeup):
--   * No generic friendship/happiness stat (only a Yellow-Pikachu-follower-
--     specific one) and no "trade while holding item" mechanic. Both are Gen2
--     evolution methods with no engine support yet. Simplified per-species,
--     documented at each affected evolutions{} entry below.
--   * Only 4 of Gen1's 6 growth-rate curves are used anywhere in this batch's
--     real data (MEDIUM_FAST/MEDIUM_SLOW/FAST/SLOW); this engine's other two
--     (SLIGHTLY_FAST/SLIGHTLY_SLOW) are its own approximation of the real
--     Erratic/Fluctuating curves and aren't confidently mapped, so species
--     that are canonically Erratic/Fluctuating use their nearest neighbor
--     instead (undetectable in normal play — it only changes exp-per-level
--     slightly).
-- ---------------------------------------------------------------------------

return function(mod)
  local ASSETS = mod.path .. "/assets"

  ----------------------------------------------------------------------------
  -- 0) Extend the Pokédex bound to cover this batch's highest dex (#181).
  ----------------------------------------------------------------------------
  mod.content.constants:patch("dexSize", 251)

  ----------------------------------------------------------------------------
  -- 0b) DARK and STEEL types. Real Gen2/3-era matchups (pre-Fairy). category
  -- decides Attack-vs-Special like every Gen1/2 type (this engine has no
  -- per-move split): DARK moves were Special until Gen4 (yes, Crunch too),
  -- STEEL moves were Physical. No `index` — there's no real ROM byte for a
  -- type Gen 1 never had, so leave it unset rather than invent one.
  ----------------------------------------------------------------------------
  mod.content.type_chart:register("DARK", { name = "DARK", category = "special" })
  mod.content.type_chart:register("STEEL", { name = "STEEL", category = "physical" })

  local TYPE_MATCHUPS = {
    -- Dark attacking
    { "DARK", "PSYCHIC_TYPE", 20 }, { "DARK", "GHOST", 20 },
    { "DARK", "DARK", 5 }, { "DARK", "FIGHTING", 5 },
    -- attacking Dark
    { "BUG", "DARK", 20 }, { "FIGHTING", "DARK", 20 },
    { "GHOST", "DARK", 5 }, { "PSYCHIC_TYPE", "DARK", 0 },
    -- Steel attacking (offensively weak pre-Fairy: no SE matchups at all)
    { "STEEL", "STEEL", 5 }, { "STEEL", "FIRE", 5 },
    { "STEEL", "WATER", 5 }, { "STEEL", "ELECTRIC", 5 },
    -- attacking Steel (Steel's real strength: resists almost everything)
    { "NORMAL", "STEEL", 5 }, { "GRASS", "STEEL", 5 }, { "ICE", "STEEL", 5 },
    { "FLYING", "STEEL", 5 }, { "PSYCHIC_TYPE", "STEEL", 5 }, { "BUG", "STEEL", 5 },
    { "ROCK", "STEEL", 5 }, { "DRAGON", "STEEL", 5 },
    { "FIRE", "STEEL", 20 }, { "FIGHTING", "STEEL", 20 }, { "GROUND", "STEEL", 20 },
    { "POISON", "STEEL", 0 },
  }
  for _, row in ipairs(TYPE_MATCHUPS) do
    mod.content.type_chart:register(row[1] .. ">" .. row[2], { multiplier = row[3] })
  end

  ----------------------------------------------------------------------------
  -- 0c) Tyrogue's real Gen2 mechanic: evolves at 20 into whichever of
  --     Hitmonlee/Hitmonchan/Hitmontop its ACTUAL Attack/Defense stats
  --     favour. evolutions[] rows only carry {method,level,item,species} —
  --     no room for an extra "which branch" field — so the branch lives in
  --     the METHOD id itself: three custom evolution_methods, each its own
  --     comparison, so no evolutions-row schema changes were needed. Not
  --     directly tested in-game yet (nothing else in this mod exercises a
  --     custom evolution_methods check) — flag if a Tyrogue at 20 doesn't
  --     evolve as expected.
  ----------------------------------------------------------------------------
  mod.content.evolution_methods:register("TYROGUE_ATK_GT_DEF", {
    check = function(game, mon, evo, trigger)
      return trigger.kind == "levelup" and mon.level >= (evo.level or 0)
         and mon.stats.attack > mon.stats.defense
    end,
  })
  mod.content.evolution_methods:register("TYROGUE_DEF_GT_ATK", {
    check = function(game, mon, evo, trigger)
      return trigger.kind == "levelup" and mon.level >= (evo.level or 0)
         and mon.stats.defense > mon.stats.attack
    end,
  })
  mod.content.evolution_methods:register("TYROGUE_ATK_EQ_DEF", {
    check = function(game, mon, evo, trigger)
      return trigger.kind == "levelup" and mon.level >= (evo.level or 0)
         and mon.stats.attack == mon.stats.defense
    end,
  })

  ----------------------------------------------------------------------------
  -- 1) Species data. `sprite` is the asset filename stem (assets/<sprite>_
  --    front.png / _back.png). `dex` doubles as each entry's real National
  --    Dex number. Evolution-method simplifications are called out inline.
  ----------------------------------------------------------------------------
  local SPECIES = {
    -- ================= Batch 0: Johto starters (#152-160) =================
    {
      id = "CHIKORITA", sprite = "chikorita", dex = 152, types = { "GRASS" },
      baseStats = { hp = 45, attack = 49, defense = 65, speed = 45, special = 57 },
      catchRate = 45, baseExp = 64, growthRate = "MEDIUM_SLOW",
      level1Moves = { "TACKLE", "GROWL" },
      learnset = {
        { level = 7,  move = "LEECH_SEED" },
        { level = 13, move = "RAZOR_LEAF" },
      },
      evolutions = { { method = "LEVEL", level = 16, species = "BAYLEEF" } },
      icon = "GRASS", frontSize = 7,
      dexEntry = { kind = "LEAF", heightFt = 2, heightIn = 11, weight = 14.1 },
      dexText = "A hatchling that\ncarries a leaf on\nits head. Sunlight\nkeeps it healthy.",
    },
    {
      id = "BAYLEEF", sprite = "bayleef", dex = 153, types = { "GRASS" },
      baseStats = { hp = 60, attack = 62, defense = 80, speed = 60, special = 72 },
      catchRate = 45, baseExp = 142, growthRate = "MEDIUM_SLOW",
      level1Moves = { "TACKLE", "GROWL", "LEECH_SEED", "RAZOR_LEAF" },
      learnset = {
        { level = 22, move = "POISONPOWDER" },
        { level = 29, move = "GROWTH" },
      },
      evolutions = { { method = "LEVEL", level = 32, species = "MEGANIUM" } },
      icon = "GRASS", frontSize = 7,
      dexEntry = { kind = "LEAF", heightFt = 3, heightIn = 11, weight = 34.2 },
      dexText = "The fragrance from\nits neck leaves\ncalms and soothes\nangry Pokemon.",
    },
    {
      id = "MEGANIUM", sprite = "meganium", dex = 154, types = { "GRASS" },
      baseStats = { hp = 80, attack = 82, defense = 100, speed = 80, special = 92 },
      catchRate = 45, baseExp = 208, growthRate = "MEDIUM_SLOW",
      level1Moves = { "LEECH_SEED", "RAZOR_LEAF", "POISONPOWDER", "GROWTH" },
      learnset = {
        { level = 38, move = "SOLARBEAM" },
        { level = 48, move = "HYPER_BEAM" },
      },
      evolutions = {},
      icon = "GRASS", frontSize = 7,
      dexEntry = { kind = "HERB", heightFt = 5, heightIn = 11, weight = 221.6 },
      dexText = "Its breath can\nrevive dead plants\nand grass. It can\nheal tired Pokemon.",
    },
    {
      id = "CYNDAQUIL", sprite = "cyndaquil", dex = 155, types = { "FIRE" },
      baseStats = { hp = 39, attack = 52, defense = 43, speed = 65, special = 55 },
      catchRate = 45, baseExp = 65, growthRate = "MEDIUM_SLOW",
      level1Moves = { "TACKLE", "LEER" },
      learnset = {
        { level = 6,  move = "EMBER" },
        { level = 12, move = "QUICK_ATTACK" },
      },
      evolutions = { { method = "LEVEL", level = 14, species = "QUILAVA" } },
      icon = "QUADRUPED", frontSize = 7,
      dexEntry = { kind = "FIRE MOUSE", heightFt = 1, heightIn = 8, weight = 17.4 },
      dexText = "Flames flare from\nits back when it is\nangry or startled.\nShy by nature.",
    },
    {
      id = "QUILAVA", sprite = "quilava", dex = 156, types = { "FIRE" },
      baseStats = { hp = 58, attack = 64, defense = 58, speed = 80, special = 73 },
      catchRate = 45, baseExp = 142, growthRate = "MEDIUM_SLOW",
      level1Moves = { "TACKLE", "LEER", "EMBER", "QUICK_ATTACK" },
      learnset = {
        { level = 20, move = "FIRE_SPIN" },
        { level = 30, move = "SMOKESCREEN" },
      },
      evolutions = { { method = "LEVEL", level = 36, species = "TYPHLOSION" } },
      icon = "QUADRUPED", frontSize = 7,
      dexEntry = { kind = "VOLCANO", heightFt = 2, heightIn = 11, weight = 41.9 },
      dexText = "Rubbing its flaring\nfur makes a crackle\nthat wards off\nany foe.",
    },
    {
      id = "TYPHLOSION", sprite = "typhlosion", dex = 157, types = { "FIRE" },
      baseStats = { hp = 78, attack = 84, defense = 78, speed = 100, special = 97 },
      catchRate = 45, baseExp = 209, growthRate = "MEDIUM_SLOW",
      level1Moves = { "EMBER", "QUICK_ATTACK", "FIRE_SPIN", "SMOKESCREEN" },
      learnset = {
        { level = 42, move = "FLAMETHROWER" },
        { level = 52, move = "FIRE_BLAST" },
      },
      evolutions = {},
      icon = "QUADRUPED", frontSize = 7,
      dexEntry = { kind = "VOLCANO", heightFt = 5, heightIn = 7, weight = 175.2 },
      dexText = "Its shimmering heat\nhaze can make its\nattacks seem to\nvanish from sight.",
    },
    {
      id = "TOTODILE", sprite = "totodile", dex = 158, types = { "WATER" },
      baseStats = { hp = 50, attack = 65, defense = 64, speed = 43, special = 46 },
      catchRate = 45, baseExp = 66, growthRate = "MEDIUM_SLOW",
      level1Moves = { "LEER", "SCRATCH" },
      learnset = {
        { level = 6,  move = "WATER_GUN" },
        { level = 13, move = "BITE" },
      },
      evolutions = { { method = "LEVEL", level = 18, species = "CROCONAW" } },
      icon = "WATER", frontSize = 7,
      dexEntry = { kind = "BIG JAW", heightFt = 2, heightIn = 0, weight = 20.9 },
      dexText = "Its powerful jaws\nare strong even as\na baby. Bites first,\nworries later.",
    },
    {
      id = "CROCONAW", sprite = "croconaw", dex = 159, types = { "WATER" },
      baseStats = { hp = 65, attack = 80, defense = 80, speed = 58, special = 61 },
      catchRate = 45, baseExp = 142, growthRate = "MEDIUM_SLOW",
      level1Moves = { "LEER", "SCRATCH", "WATER_GUN", "BITE" },
      learnset = {
        { level = 23, move = "SLASH" },
        { level = 29, move = "SCREECH" },
      },
      evolutions = { { method = "LEVEL", level = 30, species = "FERALIGATR" } },
      icon = "WATER", frontSize = 7,
      dexEntry = { kind = "BIG JAW", heightFt = 3, heightIn = 3, weight = 55.1 },
      dexText = "Once it locks its\njaws on its prey it\nnever lets go, no\nmatter what.",
    },
    {
      id = "FERALIGATR", sprite = "feraligatr", dex = 160, types = { "WATER" },
      baseStats = { hp = 85, attack = 105, defense = 100, speed = 78, special = 81 },
      catchRate = 45, baseExp = 210, growthRate = "MEDIUM_SLOW",
      level1Moves = { "WATER_GUN", "BITE", "SLASH", "SCREECH" },
      learnset = {
        { level = 40, move = "WATERFALL" },
        { level = 50, move = "HYDRO_PUMP" },
      },
      evolutions = {},
      icon = "WATER", frontSize = 7,
      dexEntry = { kind = "BIG JAW", heightFt = 7, heightIn = 7, weight = 195.8 },
      dexText = "Its massive jaws\ncan crush anything.\nIt roars to keep\nrivals off its turf.",
    },
    -- ================= Batch 1: #161-181, Sentret -> Ampharos =================
    {
      id = "SENTRET", sprite = "sentret", dex = 161, types = { "NORMAL" },
      baseStats = { hp = 35, attack = 46, defense = 34, speed = 20, special = 40 },
      catchRate = 255, baseExp = 43, growthRate = "MEDIUM_FAST",
      level1Moves = { "TACKLE", "DEFENSE_CURL" },
      learnset = {
        { level = 6,  move = "QUICK_ATTACK" },
        { level = 13, move = "FURY_SWIPES" },
      },
      evolutions = { { method = "LEVEL", level = 15, species = "FURRET" } },
      icon = "QUADRUPED", frontSize = 6,
      dexEntry = { kind = "SCOUT", heightFt = 2, heightIn = 7, weight = 13.2 },
      dexText = "Stands on its tail\nto watch for danger.\nA rustle in the\ngrass makes it flee.",
    },
    {
      id = "FURRET", sprite = "furret", dex = 162, types = { "NORMAL" },
      baseStats = { hp = 85, attack = 76, defense = 64, speed = 90, special = 50 },
      catchRate = 90, baseExp = 145, growthRate = "MEDIUM_FAST",
      level1Moves = { "TACKLE", "DEFENSE_CURL", "QUICK_ATTACK", "FURY_SWIPES" },
      learnset = {
        { level = 20, move = "SLAM" },
        { level = 28, move = "REST" },
      },
      evolutions = {},
      icon = "QUADRUPED", frontSize = 7,
      dexEntry = { kind = "LONG BODY", heightFt = 5, heightIn = 11, weight = 71.6 },
      dexText = "Its body is long\nand thin so it can\nsqueeze into any\nburrow to sleep.",
    },
    {
      id = "HOOTHOOT", sprite = "hoothoot", dex = 163, types = { "NORMAL", "FLYING" },
      baseStats = { hp = 60, attack = 30, defense = 30, speed = 50, special = 46 },
      catchRate = 255, baseExp = 52, growthRate = "MEDIUM_FAST",
      level1Moves = { "TACKLE", "GROWL" },
      learnset = {
        { level = 7,  move = "PECK" },
        { level = 14, move = "CONFUSION" },
      },
      evolutions = { { method = "LEVEL", level = 20, species = "NOCTOWL" } },
      icon = "BIRD", frontSize = 6,
      dexEntry = { kind = "OWL", heightFt = 2, heightIn = 4, weight = 46.7 },
      dexText = "Rocks its body to\nkeep exact time.\nNever off by more\nthan a second a year.",
    },
    {
      id = "NOCTOWL", sprite = "noctowl", dex = 164, types = { "NORMAL", "FLYING" },
      baseStats = { hp = 100, attack = 50, defense = 50, speed = 70, special = 91 },
      catchRate = 90, baseExp = 158, growthRate = "MEDIUM_FAST",
      level1Moves = { "TACKLE", "GROWL", "PECK", "CONFUSION" },
      learnset = {
        { level = 25, move = "DRILL_PECK" },
        { level = 35, move = "PSYBEAM" },
      },
      evolutions = {},
      icon = "BIRD", frontSize = 7,
      dexEntry = { kind = "OWL", heightFt = 5, heightIn = 3, weight = 89.9 },
      dexText = "Sees in complete\ndarkness. Its eyes\nglow red at night\nwhile it hunts.",
    },
    {
      id = "LEDYBA", sprite = "ledyba", dex = 165, types = { "BUG", "FLYING" },
      baseStats = { hp = 40, attack = 20, defense = 30, speed = 55, special = 60 },
      catchRate = 255, baseExp = 53, growthRate = "FAST",
      level1Moves = { "TACKLE", "SUPERSONIC" },
      learnset = {
        { level = 9,  move = "COMET_PUNCH" },
        { level = 16, move = "LEECH_LIFE" },
      },
      evolutions = { { method = "LEVEL", level = 18, species = "LEDIAN" } },
      icon = "BUG", frontSize = 5,
      dexEntry = { kind = "FIVE STAR", heightFt = 3, heightIn = 3, weight = 24.3 },
      dexText = "Never seen alone.\nHuddles with others\nwhen it is cold\nout to keep warm.",
    },
    {
      id = "LEDIAN", sprite = "ledian", dex = 166, types = { "BUG", "FLYING" },
      baseStats = { hp = 55, attack = 35, defense = 50, speed = 85, special = 83 },
      catchRate = 90, baseExp = 137, growthRate = "FAST",
      level1Moves = { "TACKLE", "SUPERSONIC", "COMET_PUNCH", "LEECH_LIFE" },
      learnset = {
        { level = 24, move = "SWIFT" },
        { level = 32, move = "DIZZY_PUNCH" },
      },
      evolutions = {},
      icon = "BUG", frontSize = 6,
      dexEntry = { kind = "FIVE STAR", heightFt = 4, heightIn = 3, weight = 78.5 },
      dexText = "Said to descend\nfrom the stars on\nclear nights when\nthey twinkle hard.",
    },
    {
      id = "SPINARAK", sprite = "spinarak", dex = 167, types = { "BUG", "POISON" },
      baseStats = { hp = 40, attack = 60, defense = 40, speed = 30, special = 40 },
      catchRate = 255, baseExp = 50, growthRate = "FAST",
      level1Moves = { "POISON_STING", "STRING_SHOT" },
      learnset = {
        { level = 10, move = "LEECH_LIFE" },
        { level = 18, move = "NIGHT_SHADE" },
      },
      evolutions = { { method = "LEVEL", level = 22, species = "ARIADOS" } },
      icon = "BUG", frontSize = 5,
      dexEntry = { kind = "STRING SPIT", heightFt = 1, heightIn = 8, weight = 18.7 },
      dexText = "Leaves a thread\nwherever it walks so\nit can always find\nits way back home.",
    },
    {
      id = "ARIADOS", sprite = "ariados", dex = 168, types = { "BUG", "POISON" },
      baseStats = { hp = 70, attack = 90, defense = 70, speed = 40, special = 65 },
      catchRate = 90, baseExp = 140, growthRate = "FAST",
      level1Moves = { "POISON_STING", "STRING_SHOT", "LEECH_LIFE", "NIGHT_SHADE" },
      learnset = {
        { level = 26, move = "SLUDGE" },
        { level = 34, move = "TWINEEDLE" },
      },
      evolutions = {},
      icon = "BUG", frontSize = 6,
      dexEntry = { kind = "LONG LEG", heightFt = 3, heightIn = 7, weight = 73.9 },
      dexText = "Marks its web with\nspecial fluid so it\nnever gets tangled\nin its own trap.",
    },
    -- CROBAT: Gen2 canon evolution is Golbat + high FRIENDSHIP (not level).
    -- No generic friendship stat exists in this engine (see file header) —
    -- substituted with a flat high LEVEL below, patched onto GOLBAT's own
    -- evolutions list (Golbat already exists as a Gen1 species). Standalone
    -- moveset since it has no wild encounter to inherit a moveset from.
    {
      id = "CROBAT", sprite = "crobat", dex = 169, types = { "POISON", "FLYING" },
      baseStats = { hp = 85, attack = 90, defense = 80, speed = 130, special = 75 },
      catchRate = 90, baseExp = 241, growthRate = "MEDIUM_FAST",
      level1Moves = { "LEECH_LIFE", "SUPERSONIC", "BITE", "WING_ATTACK" },
      learnset = {
        { level = 45, move = "TOXIC" },
        { level = 55, move = "HAZE" },
      },
      evolutions = {},
      icon = "BIRD", frontSize = 7,
      dexEntry = { kind = "BAT", heightFt = 5, heightIn = 11, weight = 165.3 },
      dexText = "Flies without a\nsound on four wings.\nAttacks from the\ndark before it is seen.",
    },
    {
      id = "CHINCHOU", sprite = "chinchou", dex = 170, types = { "WATER", "ELECTRIC" },
      baseStats = { hp = 75, attack = 38, defense = 38, speed = 67, special = 56 },
      catchRate = 190, baseExp = 66, growthRate = "SLOW",
      level1Moves = { "TACKLE", "THUNDERSHOCK" },
      learnset = {
        { level = 11, move = "SUPERSONIC" },
        { level = 20, move = "BUBBLEBEAM" },
      },
      evolutions = { { method = "LEVEL", level = 27, species = "LANTURN" } },
      icon = "WATER", frontSize = 6,
      dexEntry = { kind = "ANGLER", heightFt = 1, heightIn = 8, weight = 26.5 },
      dexText = "Its two antennas\nglow from natural\nelectricity, lighting\nthe deep sea.",
    },
    {
      id = "LANTURN", sprite = "lanturn", dex = 171, types = { "WATER", "ELECTRIC" },
      baseStats = { hp = 125, attack = 58, defense = 58, speed = 67, special = 76 },
      catchRate = 75, baseExp = 161, growthRate = "SLOW",
      level1Moves = { "TACKLE", "THUNDERSHOCK", "SUPERSONIC", "BUBBLEBEAM" },
      learnset = {
        { level = 30, move = "THUNDERBOLT" },
        { level = 40, move = "HYDRO_PUMP" },
      },
      evolutions = {},
      icon = "WATER", frontSize = 7,
      dexEntry = { kind = "LIGHT", heightFt = 3, heightIn = 11, weight = 49.6 },
      dexText = "Its blinding light\ncan stun prey solid\nat a depth sunlight\nnever reaches.",
    },
    -- PICHU: Gen2 canon evolves via friendship. Simplified to a low flat
    -- LEVEL (babies canonically start with very high friendship, so a fast
    -- level evolution is the closest one-mechanic substitute) into the
    -- existing vanilla PIKACHU — no patch needed there, it's just the target.
    {
      id = "PICHU", sprite = "pichu", dex = 172, types = { "ELECTRIC" },
      baseStats = { hp = 20, attack = 40, defense = 15, speed = 60, special = 35 },
      catchRate = 190, baseExp = 41, growthRate = "MEDIUM_FAST",
      level1Moves = { "THUNDERSHOCK", "TAIL_WHIP" },
      learnset = { { level = 8, move = "QUICK_ATTACK" } },
      evolutions = { { method = "LEVEL", level = 10, species = "PIKACHU" } },
      icon = "QUADRUPED", frontSize = 4,
      dexEntry = { kind = "TINY MOUSE", heightFt = 1, heightIn = 0, weight = 4.4 },
      dexText = "So small its\nelectric pouches are\nweak. Startles itself\nwith static shocks.",
    },
    -- CLEFFA/IGGLYBUFF: same friendship-evolution substitution as Pichu,
    -- into the existing vanilla CLEFAIRY / JIGGLYPUFF.
    {
      id = "CLEFFA", sprite = "cleffa", dex = 173, types = { "NORMAL" },
      baseStats = { hp = 50, attack = 25, defense = 28, speed = 15, special = 50 },
      catchRate = 150, baseExp = 44, growthRate = "FAST",
      level1Moves = { "POUND", "SING" },
      learnset = { { level = 8, move = "DEFENSE_CURL" } },
      evolutions = { { method = "LEVEL", level = 10, species = "CLEFAIRY" } },
      icon = "FAIRY", frontSize = 4,
      dexEntry = { kind = "STAR SHAPE", heightFt = 1, heightIn = 0, weight = 6.6 },
      dexText = "Said to fall from\nshooting stars. Its\nodd shape stumps\nresearchers.",
    },
    {
      id = "IGGLYBUFF", sprite = "igglybuff", dex = 174, types = { "NORMAL" },
      baseStats = { hp = 90, attack = 30, defense = 15, speed = 15, special = 30 },
      catchRate = 170, baseExp = 42, growthRate = "FAST",
      level1Moves = { "SING", "DEFENSE_CURL" },
      learnset = { { level = 8, move = "POUND" } },
      evolutions = { { method = "LEVEL", level = 10, species = "JIGGLYPUFF" } },
      icon = "FAIRY", frontSize = 4,
      dexEntry = { kind = "BALLOON", heightFt = 1, heightIn = 0, weight = 2.2 },
      dexText = "So light it bounces\noff the ground with\nevery step. A light\nbump makes it cry.",
    },
    -- TOGEPI/TOGETIC: friendship again, but with no existing species to
    -- inherit from (both new); flat LEVEL is enough since it's just gating
    -- one evolutions[] row like any other species here.
    {
      id = "TOGEPI", sprite = "togepi", dex = 175, types = { "NORMAL" },
      baseStats = { hp = 35, attack = 20, defense = 65, speed = 20, special = 53 },
      catchRate = 190, baseExp = 49, growthRate = "FAST",
      level1Moves = { "GROWL", "POUND" },
      learnset = { { level = 12, move = "SAND_ATTACK" } },
      evolutions = { { method = "LEVEL", level = 20, species = "TOGETIC" } },
      icon = "BALL", frontSize = 4,
      dexEntry = { kind = "SPIKE BALL", heightFt = 1, heightIn = 0, weight = 3.3 },
      dexText = "Said to bring luck\nwhen treated well.\nIts shell is packed\nwith joy, not yolk.",
    },
    {
      id = "TOGETIC", sprite = "togetic", dex = 176, types = { "NORMAL", "FLYING" },
      baseStats = { hp = 55, attack = 40, defense = 85, speed = 40, special = 93 },
      catchRate = 75, baseExp = 142, growthRate = "FAST",
      level1Moves = { "GROWL", "POUND", "SAND_ATTACK" },
      learnset = {
        { level = 28, move = "DOUBLE_EDGE" },
        { level = 38, move = "PSYBEAM" },
      },
      evolutions = {},
      icon = "BIRD", frontSize = 6,
      dexEntry = { kind = "HAPPINESS", heightFt = 2, heightIn = 0, weight = 7.1 },
      dexText = "Only flies near\npeople who are kind.\nShares good fortune\nwith them in return.",
    },
    {
      id = "NATU", sprite = "natu", dex = 177, types = { "PSYCHIC_TYPE", "FLYING" },
      baseStats = { hp = 40, attack = 50, defense = 45, speed = 70, special = 58 },
      catchRate = 190, baseExp = 64, growthRate = "MEDIUM_SLOW",
      level1Moves = { "PECK", "LEER" },
      learnset = {
        { level = 9,  move = "CONFUSION" },
        { level = 17, move = "NIGHT_SHADE" },
      },
      evolutions = { { method = "LEVEL", level = 25, species = "XATU" } },
      icon = "BIRD", frontSize = 5,
      dexEntry = { kind = "TINY BIRD", heightFt = 0, heightIn = 8, weight = 4.4 },
      dexText = "Too young to fly, so\nit hops everywhere\nand stares unblinking\nat the rising sun.",
    },
    {
      id = "XATU", sprite = "xatu", dex = 178, types = { "PSYCHIC_TYPE", "FLYING" },
      baseStats = { hp = 65, attack = 75, defense = 70, speed = 95, special = 83 },
      catchRate = 75, baseExp = 160, growthRate = "MEDIUM_SLOW",
      level1Moves = { "PECK", "LEER", "CONFUSION", "NIGHT_SHADE" },
      learnset = {
        { level = 29, move = "PSYBEAM" },
        { level = 39, move = "DRILL_PECK" },
      },
      evolutions = {},
      icon = "BIRD", frontSize = 6,
      dexEntry = { kind = "MYSTIC", heightFt = 2, heightIn = 7, weight = 33.1 },
      dexText = "Stands motionless\nfor hours, said to be\nwatching both yesterday\nand tomorrow at once.",
    },
    {
      id = "MAREEP", sprite = "mareep", dex = 179, types = { "ELECTRIC" },
      baseStats = { hp = 55, attack = 40, defense = 40, speed = 35, special = 55 },
      catchRate = 235, baseExp = 56, growthRate = "MEDIUM_SLOW",
      level1Moves = { "TACKLE", "THUNDERSHOCK" },
      learnset = { { level = 9, move = "SONICBOOM" } },
      evolutions = { { method = "LEVEL", level = 15, species = "FLAAFFY" } },
      icon = "QUADRUPED", frontSize = 5,
      dexEntry = { kind = "WOOL", heightFt = 2, heightIn = 0, weight = 17.2 },
      dexText = "Its fleece crackles\nwith static and\nsheds sparks when\nrubbed the wrong way.",
    },
    {
      id = "FLAAFFY", sprite = "flaaffy", dex = 180, types = { "ELECTRIC" },
      baseStats = { hp = 70, attack = 55, defense = 55, speed = 45, special = 70 },
      catchRate = 120, baseExp = 128, growthRate = "MEDIUM_SLOW",
      level1Moves = { "TACKLE", "THUNDERSHOCK", "SONICBOOM" },
      learnset = { { level = 17, move = "THUNDER_WAVE" }, { level = 25, move = "THUNDERBOLT" } },
      evolutions = { { method = "LEVEL", level = 30, species = "AMPHAROS" } },
      icon = "QUADRUPED", frontSize = 6,
      dexEntry = { kind = "WOOL", heightFt = 2, heightIn = 7, weight = 29.3 },
      dexText = "Patches of bare skin\nshow where its wool\nthinned out from\nall the static buildup.",
    },
    {
      id = "AMPHAROS", sprite = "ampharos", dex = 181, types = { "ELECTRIC" },
      baseStats = { hp = 90, attack = 75, defense = 85, speed = 55, special = 103 },
      catchRate = 45, baseExp = 230, growthRate = "MEDIUM_SLOW",
      level1Moves = { "THUNDERSHOCK", "SONICBOOM", "THUNDER_WAVE", "THUNDERBOLT" },
      learnset = { { level = 45, move = "THUNDER" }, { level = 55, move = "LIGHT_SCREEN" } },
      evolutions = {},
      icon = "QUADRUPED", frontSize = 7,
      dexEntry = { kind = "LIGHT", heightFt = 4, heightIn = 7, weight = 135.6 },
      dexText = "Its tail bulb shines\nso bright sailors once\nmistook it for a\nlighthouse in storms.",
    },
    -- ================= Batch 2: #182-211, Bellossom -> Qwilfish =================
    -- BELLOSSOM/ESPEON/UMBREON: Gen2 canon is Sun Stone (Bellossom) and
    -- friendship+time-of-day (Espeon/Umbreon). Neither mechanism exists here:
    -- ItemEffects.lua's stone recognition is a hardcoded local `STONES`
    -- table (FIRE/WATER/THUNDER/LEAF/MOON_STONE only, not a registry — a new
    -- "SUN_STONE" item would register fine but silently never trigger
    -- evolution, since the closed-over local table can't be extended from
    -- outside the module), so new stone-flavoured evolutions are reassigned
    -- to one of those 5 real items instead: WATER_STONE standing in for
    -- "Sun Stone" everywhere below, and Eevee's two new branches taking the
    -- two stones it doesn't already use (LEAF_STONE, MOON_STONE) rather than
    -- the fake friendship check — Eevee ends up with exactly 5 evolutions
    -- for exactly 5 stones, one each, no collisions.
    {
      id = "BELLOSSOM", sprite = "bellossom", dex = 182, types = { "GRASS" },
      baseStats = { hp = 75, attack = 80, defense = 95, speed = 50, special = 95 },
      catchRate = 45, baseExp = 153, growthRate = "MEDIUM_SLOW",
      level1Moves = { "ABSORB", "STUN_SPORE", "MEGA_DRAIN", "PETAL_DANCE" },
      learnset = {},
      evolutions = {},
      icon = "GRASS", frontSize = 6,
      dexEntry = { kind = "FLOWER", heightFt = 1, heightIn = 4, weight = 12.8 },
      dexText = "Dances with a sway\nof its petal skirt\nwhenever it senses\nwarm sunlight.",
    },
    {
      id = "MARILL", sprite = "marill", dex = 183, types = { "WATER" },
      baseStats = { hp = 70, attack = 20, defense = 50, speed = 40, special = 35 },
      catchRate = 190, baseExp = 62, growthRate = "FAST",
      level1Moves = { "TACKLE", "DEFENSE_CURL" },
      learnset = { { level = 9, move = "WATER_GUN" } },
      evolutions = { { method = "LEVEL", level = 18, species = "AZUMARILL" } },
      icon = "WATER", frontSize = 5,
      dexEntry = { kind = "AQUA MOUSE", heightFt = 1, heightIn = 4, weight = 18.7 },
      dexText = "Its tail is filled\nwith buoyant fluid.\nA ring pattern shows\nhow strong it is.",
    },
    {
      id = "AZUMARILL", sprite = "azumarill", dex = 184, types = { "WATER" },
      baseStats = { hp = 100, attack = 50, defense = 80, speed = 50, special = 65 },
      catchRate = 75, baseExp = 138, growthRate = "FAST",
      level1Moves = { "TACKLE", "DEFENSE_CURL", "WATER_GUN" },
      learnset = { { level = 25, move = "BUBBLEBEAM" }, { level = 35, move = "HYDRO_PUMP" } },
      evolutions = {},
      icon = "WATER", frontSize = 6,
      dexEntry = { kind = "AQUA RABBIT", heightFt = 2, heightIn = 4, weight = 62.4 },
      dexText = "Its long ears hear\nprey moving underwater\nfrom astonishing\ndistances away.",
    },
    {
      id = "SUDOWOODO", sprite = "sudowoodo", dex = 185, types = { "ROCK" },
      baseStats = { hp = 70, attack = 100, defense = 115, speed = 30, special = 48 },
      catchRate = 65, baseExp = 144, growthRate = "MEDIUM_FAST",
      level1Moves = { "POUND", "HARDEN" },
      learnset = { { level = 15, move = "ROCK_THROW" }, { level = 25, move = "SELFDESTRUCT" } },
      evolutions = {},
      icon = "MON", frontSize = 6,
      dexEntry = { kind = "IMITATION", heightFt = 3, heightIn = 11, weight = 82.9 },
      dexText = "Disguises itself as\na tree to avoid fights\nit knows it cannot\nwin against water.",
    },
    -- POLITOED: evolution-only (Poliwhirl + item, see header note above).
    {
      id = "POLITOED", sprite = "politoed", dex = 186, types = { "WATER" },
      baseStats = { hp = 90, attack = 75, defense = 75, speed = 70, special = 95 },
      catchRate = 45, baseExp = 153, growthRate = "MEDIUM_SLOW",
      level1Moves = { "WATER_GUN", "HYPNOSIS" },
      learnset = { { level = 30, move = "BUBBLEBEAM" }, { level = 40, move = "AMNESIA" } },
      evolutions = {},
      icon = "MON", frontSize = 6,
      dexEntry = { kind = "FROG", heightFt = 3, heightIn = 7, weight = 74.7 },
      dexText = "Its booming croak\ncarries for miles and\nis said to summon\nrain to its swamp.",
    },
    {
      id = "HOPPIP", sprite = "hoppip", dex = 187, types = { "GRASS", "FLYING" },
      baseStats = { hp = 35, attack = 35, defense = 40, speed = 50, special = 45 },
      catchRate = 255, baseExp = 50, growthRate = "MEDIUM_SLOW",
      level1Moves = { "GROWTH", "STUN_SPORE" },
      learnset = { { level = 10, move = "MEGA_DRAIN" } },
      evolutions = { { method = "LEVEL", level = 18, species = "SKIPLOOM" } },
      icon = "BALL", frontSize = 4,
      dexEntry = { kind = "COTTONWEED", heightFt = 1, heightIn = 4, weight = 1.1 },
      dexText = "So light a strong\ngust can carry it away\nfor good, so it links\nleaves with others.",
    },
    {
      id = "SKIPLOOM", sprite = "skiploom", dex = 188, types = { "GRASS", "FLYING" },
      baseStats = { hp = 55, attack = 45, defense = 50, speed = 80, special = 55 },
      catchRate = 120, baseExp = 119, growthRate = "MEDIUM_SLOW",
      level1Moves = { "GROWTH", "STUN_SPORE", "MEGA_DRAIN" },
      learnset = { { level = 20, move = "SLEEP_POWDER" } },
      evolutions = { { method = "LEVEL", level = 27, species = "JUMPLUFF" } },
      icon = "BALL", frontSize = 5,
      dexEntry = { kind = "COTTONWEED", heightFt = 2, heightIn = 0, weight = 2.2 },
      dexText = "Opens its flower to\ncheck the weather.\nBlooms wider as the\nair gets warmer.",
    },
    {
      id = "JUMPLUFF", sprite = "jumpluff", dex = 189, types = { "GRASS", "FLYING" },
      baseStats = { hp = 75, attack = 55, defense = 70, speed = 110, special = 70 },
      catchRate = 45, baseExp = 180, growthRate = "MEDIUM_SLOW",
      level1Moves = { "GROWTH", "STUN_SPORE", "MEGA_DRAIN", "SLEEP_POWDER" },
      learnset = { { level = 35, move = "SOLARBEAM" } },
      evolutions = {},
      icon = "BALL", frontSize = 6,
      dexEntry = { kind = "COTTONWEED", heightFt = 2, heightIn = 8, weight = 6.6 },
      dexText = "Rides warm air\ncurrents around the\nworld, dropping seed\npods as it drifts.",
    },
    {
      id = "AIPOM", sprite = "aipom", dex = 190, types = { "NORMAL" },
      baseStats = { hp = 55, attack = 70, defense = 55, speed = 85, special = 48 },
      catchRate = 45, baseExp = 94, growthRate = "FAST",
      level1Moves = { "SCRATCH", "TAIL_WHIP" },
      learnset = { { level = 10, move = "FURY_SWIPES" }, { level = 20, move = "DIZZY_PUNCH" } },
      evolutions = {},
      icon = "QUADRUPED", frontSize = 6,
      dexEntry = { kind = "LONG TAIL", heightFt = 2, heightIn = 7, weight = 25.4 },
      dexText = "Its tail hand is more\ndextrous than its\nreal ones and does\nmost of the work.",
    },
    -- SUNFLORA: evolution-only (Sunkern + item, see header note).
    {
      id = "SUNKERN", sprite = "sunkern", dex = 191, types = { "GRASS" },
      baseStats = { hp = 30, attack = 30, defense = 30, speed = 30, special = 30 },
      catchRate = 235, baseExp = 36, growthRate = "MEDIUM_SLOW",
      level1Moves = { "ABSORB", "GROWTH" },
      learnset = { { level = 10, move = "MEGA_DRAIN" } },
      evolutions = {},
      icon = "BALL", frontSize = 3,
      dexEntry = { kind = "SEED", heightFt = 1, heightIn = 0, weight = 4.0 },
      dexText = "Stores a whole\nsummer of sunlight\nin its small body,\nthen roots overnight.",
    },
    {
      id = "SUNFLORA", sprite = "sunflora", dex = 192, types = { "GRASS" },
      baseStats = { hp = 75, attack = 75, defense = 55, speed = 30, special = 95 },
      catchRate = 120, baseExp = 149, growthRate = "MEDIUM_SLOW",
      level1Moves = { "ABSORB", "GROWTH", "MEGA_DRAIN", "STUN_SPORE" },
      learnset = { { level = 30, move = "PETAL_DANCE" }, { level = 40, move = "SOLARBEAM" } },
      evolutions = {},
      icon = "GRASS", frontSize = 6,
      dexEntry = { kind = "SUN", heightFt = 2, heightIn = 4, weight = 18.7 },
      dexText = "Its face tracks the\nsun all day long,\nturning back to the\neast overnight.",
    },
    {
      id = "YANMA", sprite = "yanma", dex = 193, types = { "BUG", "FLYING" },
      baseStats = { hp = 65, attack = 65, defense = 45, speed = 95, special = 60 },
      catchRate = 75, baseExp = 78, growthRate = "MEDIUM_FAST",
      level1Moves = { "TACKLE", "SUPERSONIC" },
      learnset = { { level = 15, move = "QUICK_ATTACK" }, { level = 25, move = "PSYBEAM" } },
      evolutions = {},
      icon = "BUG", frontSize = 6,
      dexEntry = { kind = "CLEAR WING", heightFt = 3, heightIn = 11, weight = 83.8 },
      dexText = "Its huge eyes see\nin every direction\nat once, so nothing\nsneaks up on it.",
    },
    {
      id = "WOOPER", sprite = "wooper", dex = 194, types = { "WATER", "GROUND" },
      baseStats = { hp = 55, attack = 45, defense = 45, speed = 15, special = 25 },
      catchRate = 255, baseExp = 42, growthRate = "MEDIUM_SLOW",
      level1Moves = { "TACKLE", "TAIL_WHIP" },
      learnset = { { level = 10, move = "WATER_GUN" } },
      evolutions = { { method = "LEVEL", level = 20, species = "QUAGSIRE" } },
      icon = "WATER", frontSize = 5,
      dexEntry = { kind = "WATER FISH", heightFt = 1, heightIn = 4, weight = 18.7 },
      dexText = "Lives half in water,\nhalf on land. Its skin\ndries out and cracks\nif it stays up too long.",
    },
    {
      id = "QUAGSIRE", sprite = "quagsire", dex = 195, types = { "WATER", "GROUND" },
      baseStats = { hp = 95, attack = 85, defense = 85, speed = 35, special = 65 },
      catchRate = 90, baseExp = 151, growthRate = "MEDIUM_SLOW",
      level1Moves = { "TACKLE", "TAIL_WHIP", "WATER_GUN" },
      learnset = { { level = 28, move = "AMNESIA" }, { level = 38, move = "EARTHQUAKE" } },
      evolutions = {},
      icon = "WATER", frontSize = 6,
      dexEntry = { kind = "WATER FISH", heightFt = 4, heightIn = 7, weight = 165.3 },
      dexText = "So relaxed it barely\nnotices getting hurt.\nBumps its head on\nboats without a care.",
    },
    -- ESPEON/UMBREON: evolution-only, see header note (Eevee + LEAF/MOON stone).
    {
      id = "ESPEON", sprite = "espeon", dex = 196, types = { "PSYCHIC_TYPE" },
      baseStats = { hp = 65, attack = 65, defense = 60, speed = 110, special = 113 },
      catchRate = 45, baseExp = 167, growthRate = "MEDIUM_FAST",
      level1Moves = { "TACKLE", "CONFUSION" },
      learnset = { { level = 30, move = "PSYBEAM" }, { level = 45, move = "PSYCHIC_M" } },
      evolutions = {},
      icon = "QUADRUPED", frontSize = 6,
      dexEntry = { kind = "SUN", heightFt = 2, heightIn = 11, weight = 58.2 },
      dexText = "Its fur senses the\nair and stands on\nend to warn of danger\nbefore it strikes.",
    },
    {
      id = "UMBREON", sprite = "umbreon", dex = 197, types = { "DARK" },
      baseStats = { hp = 95, attack = 65, defense = 110, speed = 65, special = 95 },
      catchRate = 45, baseExp = 168, growthRate = "MEDIUM_FAST",
      level1Moves = { "TACKLE", "LEER" },
      learnset = { { level = 30, move = "BITE" }, { level = 45, move = "SCREECH" } },
      evolutions = {},
      icon = "QUADRUPED", frontSize = 6,
      dexEntry = { kind = "MOONLIGHT", heightFt = 3, heightIn = 3, weight = 59.5 },
      dexText = "Its rings glow only\nin darkness, said to\ndraw power from the\nmoon itself.",
    },
    {
      id = "MURKROW", sprite = "murkrow", dex = 198, types = { "DARK", "FLYING" },
      baseStats = { hp = 60, attack = 85, defense = 42, speed = 91, special = 47 },
      catchRate = 30, baseExp = 97, growthRate = "MEDIUM_SLOW",
      level1Moves = { "PECK", "SAND_ATTACK" },
      learnset = { { level = 15, move = "HAZE" }, { level = 25, move = "NIGHT_SHADE" } },
      evolutions = {},
      icon = "BIRD", frontSize = 5,
      dexEntry = { kind = "DARKNESS", heightFt = 1, heightIn = 8, weight = 4.6 },
      dexText = "Said to gather where\nsomeone is about to\nmake a bad choice.\nAn old, unlucky omen.",
    },
    -- SLOWKING: evolution-only (Slowpoke + trade, see header note).
    {
      id = "SLOWKING", sprite = "slowking", dex = 199, types = { "WATER", "PSYCHIC_TYPE" },
      baseStats = { hp = 95, attack = 75, defense = 80, speed = 30, special = 105 },
      catchRate = 70, baseExp = 172, growthRate = "MEDIUM_FAST",
      level1Moves = { "CONFUSION", "WATER_GUN" },
      learnset = { { level = 30, move = "PSYBEAM" }, { level = 40, move = "AMNESIA" } },
      evolutions = {},
      icon = "MON", frontSize = 6,
      dexEntry = { kind = "ROYAL", heightFt = 6, heightIn = 7, weight = 175.3 },
      dexText = "A bite on the head\nfrom an unfamiliar\nshellfish once made it\nunexpectedly brilliant.",
    },
    {
      id = "MISDREAVUS", sprite = "misdreavus", dex = 200, types = { "GHOST" },
      baseStats = { hp = 60, attack = 60, defense = 60, speed = 85, special = 85 },
      catchRate = 45, baseExp = 87, growthRate = "FAST",
      level1Moves = { "GROWL", "NIGHT_SHADE" },
      learnset = { { level = 15, move = "CONFUSE_RAY" }, { level = 25, move = "PSYWAVE" } },
      evolutions = {},
      icon = "BALL", frontSize = 5,
      dexEntry = { kind = "SCREECH", heightFt = 2, heightIn = 4, weight = 2.2 },
      dexText = "Startles people for\nfun with a shrill cry,\nthen laughs and slips\nback through a wall.",
    },
    -- UNOWN: real Gen2 has 26 letter forms (a "forme" system this engine
    -- has no confirmed support for); simplified to a single species using
    -- the letter-A art rather than building out 26 near-identical entries.
    {
      id = "UNOWN", sprite = "unown", dex = 201, types = { "PSYCHIC_TYPE" },
      baseStats = { hp = 48, attack = 72, defense = 48, speed = 48, special = 60 },
      catchRate = 225, baseExp = 67, growthRate = "MEDIUM_FAST",
      level1Moves = { "CONFUSION" },
      learnset = {},
      evolutions = {},
      icon = "HELIX", frontSize = 4,
      dexEntry = { kind = "SYMBOL", heightFt = 1, heightIn = 8, weight = 5.0 },
      dexText = "Its body is shaped\nlike an ancient letter.\nNo two ever seem to\nface the same way.",
    },
    {
      id = "WOBBUFFET", sprite = "wobbuffet", dex = 202, types = { "PSYCHIC_TYPE" },
      baseStats = { hp = 190, attack = 33, defense = 58, speed = 33, special = 46 },
      catchRate = 45, baseExp = 142, growthRate = "MEDIUM_FAST",
      level1Moves = { "COUNTER", "SPLASH" },
      learnset = { { level = 20, move = "MIRROR_MOVE" } },
      evolutions = {},
      icon = "BALL", frontSize = 5,
      dexEntry = { kind = "PATIENT", heightFt = 4, heightIn = 3, weight = 62.8 },
      dexText = "Endures any attack\nwithout complaint, but\nwakes up furious the\nmoment its tail is hit.",
    },
    {
      id = "GIRAFARIG", sprite = "girafarig", dex = 203, types = { "NORMAL", "PSYCHIC_TYPE" },
      baseStats = { hp = 70, attack = 80, defense = 65, speed = 85, special = 78 },
      catchRate = 60, baseExp = 159, growthRate = "MEDIUM_FAST",
      level1Moves = { "TACKLE", "CONFUSION" },
      learnset = { { level = 20, move = "LEER" }, { level = 30, move = "PSYBEAM" } },
      evolutions = {},
      icon = "QUADRUPED", frontSize = 6,
      dexEntry = { kind = "LONG NECK", heightFt = 4, heightIn = 11, weight = 91.3 },
      dexText = "Its tail head never\nsleeps, keeping watch\nfor danger while the\nfront head naps.",
    },
    {
      id = "PINECO", sprite = "pineco", dex = 204, types = { "BUG" },
      baseStats = { hp = 50, attack = 65, defense = 90, speed = 15, special = 35 },
      catchRate = 190, baseExp = 58, growthRate = "MEDIUM_FAST",
      level1Moves = { "TACKLE", "HARDEN" },
      learnset = { { level = 15, move = "SELFDESTRUCT" } },
      evolutions = { { method = "LEVEL", level = 31, species = "FORRETRESS" } },
      icon = "BALL", frontSize = 5,
      dexEntry = { kind = "BAGWORM", heightFt = 2, heightIn = 0, weight = 15.4 },
      dexText = "Hangs still from a\nbranch, watching. Drops\nand explodes if it\nsenses real danger.",
    },
    {
      id = "FORRETRESS", sprite = "forretress", dex = 205, types = { "BUG", "STEEL" },
      baseStats = { hp = 75, attack = 90, defense = 140, speed = 40, special = 60 },
      catchRate = 75, baseExp = 163, growthRate = "MEDIUM_FAST",
      level1Moves = { "TACKLE", "HARDEN", "SELFDESTRUCT" },
      learnset = { { level = 35, move = "EXPLOSION" }, { level = 45, move = "SWIFT" } },
      evolutions = {},
      icon = "BALL", frontSize = 6,
      dexEntry = { kind = "BAGWORM", heightFt = 4, heightIn = 3, weight = 277.3 },
      dexText = "Its steel shell has\nnever once been forced\nopen by a predator's\nteeth or claws.",
    },
    {
      id = "DUNSPARCE", sprite = "dunsparce", dex = 206, types = { "NORMAL" },
      baseStats = { hp = 100, attack = 70, defense = 70, speed = 45, special = 65 },
      catchRate = 190, baseExp = 72, growthRate = "MEDIUM_FAST",
      level1Moves = { "DEFENSE_CURL", "GROWL" },
      learnset = { { level = 15, move = "BIND" }, { level = 25, move = "REST" } },
      evolutions = {},
      icon = "SNAKE", frontSize = 5,
      dexEntry = { kind = "LAND SNAKE", heightFt = 4, heightIn = 11, weight = 30.9 },
      dexText = "Burrows through soft\nground with its drill\ntail, rarely surfacing\nexcept at night.",
    },
    {
      id = "GLIGAR", sprite = "gligar", dex = 207, types = { "GROUND", "FLYING" },
      baseStats = { hp = 65, attack = 75, defense = 105, speed = 85, special = 50 },
      catchRate = 60, baseExp = 86, growthRate = "MEDIUM_SLOW",
      level1Moves = { "LEER", "SAND_ATTACK" },
      learnset = { { level = 15, move = "WING_ATTACK" }, { level = 25, move = "SLASH" } },
      evolutions = {},
      icon = "BIRD", frontSize = 6,
      dexEntry = { kind = "FLYSCORPION", heightFt = 3, heightIn = 7, weight = 95.9 },
      dexText = "Glides on flaps of\nskin and clamps onto\nprey's face with its\npincers from above.",
    },
    -- STEELIX: evolution-only (Onix + trade, see header note).
    {
      id = "STEELIX", sprite = "steelix", dex = 208, types = { "STEEL", "GROUND" },
      baseStats = { hp = 75, attack = 85, defense = 200, speed = 30, special = 60 },
      catchRate = 25, baseExp = 179, growthRate = "MEDIUM_FAST",
      level1Moves = { "TACKLE", "BIND" },
      learnset = { { level = 35, move = "ROCK_SLIDE" }, { level = 45, move = "EARTHQUAKE" } },
      evolutions = {},
      icon = "SNAKE", frontSize = 7,
      dexEntry = { kind = "IRON SNAKE", heightFt = 30, heightIn = 2, weight = 881.8 },
      dexText = "Its body turned to\nsteel deep underground,\nwhere pressure crushed\nout every impurity.",
    },
    {
      id = "SNUBBULL", sprite = "snubbull", dex = 209, types = { "NORMAL" },
      baseStats = { hp = 60, attack = 80, defense = 50, speed = 30, special = 40 },
      catchRate = 190, baseExp = 60, growthRate = "FAST",
      level1Moves = { "TACKLE", "LEER" },
      learnset = { { level = 12, move = "BITE" } },
      evolutions = { { method = "LEVEL", level = 23, species = "GRANBULL" } },
      icon = "QUADRUPED", frontSize = 5,
      dexEntry = { kind = "FAIRY", heightFt = 2, heightIn = 0, weight = 17.2 },
      dexText = "Its scowl looks fierce\nbut it only wants to\nplay. Most trainers\nfigure that out too late.",
    },
    {
      id = "GRANBULL", sprite = "granbull", dex = 210, types = { "NORMAL" },
      baseStats = { hp = 90, attack = 120, defense = 75, speed = 45, special = 60 },
      catchRate = 75, baseExp = 158, growthRate = "FAST",
      level1Moves = { "TACKLE", "LEER", "BITE" },
      learnset = { { level = 30, move = "SCREECH" }, { level = 40, move = "STRENGTH" } },
      evolutions = {},
      icon = "QUADRUPED", frontSize = 6,
      dexEntry = { kind = "FAIRY", heightFt = 4, heightIn = 7, weight = 107.4 },
      dexText = "Its heavy tusks droop\nso low they get in the\nway, so it can only\nbite properly when mad.",
    },
    {
      id = "QWILFISH", sprite = "qwilfish", dex = 211, types = { "WATER", "POISON" },
      baseStats = { hp = 65, attack = 95, defense = 75, speed = 85, special = 55 },
      catchRate = 45, baseExp = 108, growthRate = "MEDIUM_FAST",
      level1Moves = { "TACKLE", "POISON_STING" },
      learnset = { { level = 20, move = "HARDEN" }, { level = 30, move = "SLUDGE" } },
      evolutions = {},
      icon = "WATER", frontSize = 5,
      dexEntry = { kind = "BALLOON", heightFt = 1, heightIn = 8, weight = 8.2 },
      dexText = "Swallows water to\npuff up with spines\noutward, then drifts\nwith the current to hide.",
    },
    -- ================= Batch 3 (final): #212-251, Scizor -> Celebi =================
    -- SCIZOR/KINGDRA/PORYGON2: evolution-only (trade, see the batch-2 header
    -- note — TRADE stands in for "trade while holding a specific item" since
    -- there's no held-item mechanic to gate on here). BLISSEY: evolution-only
    -- (friendship simplified to LEVEL, same as CROBAT/earlier). Legendaries
    -- (243-245, 249-251) are registered but deliberately left OUT of
    -- ROUTE_ADDITIONS below — no common wild spawn. They're still reachable
    -- through DEBUG: ANY PORTED for testing, and full dex/battle-ready, but
    -- this batch doesn't add a real "how do you get one" (a scripted static
    -- encounter or a Johto-style roamer would be the honest way — future
    -- work, not attempted here).
    {
      id = "SCIZOR", sprite = "scizor", dex = 212, types = { "BUG", "STEEL" },
      baseStats = { hp = 70, attack = 130, defense = 100, speed = 65, special = 68 },
      catchRate = 25, baseExp = 175, growthRate = "MEDIUM_FAST",
      level1Moves = { "SCRATCH", "LEER", "SWORDS_DANCE", "SLASH" },
      learnset = { { level = 50, move = "SUBMISSION" }, { level = 58, move = "SWIFT" } },
      evolutions = {},
      icon = "BUG", frontSize = 6,
      dexEntry = { kind = "PINCER", heightFt = 5, heightIn = 11, weight = 260.1 },
      dexText = "Its steel pincers\ncan crush a car. It\ncircles prey on wings\ntoo fast to see.",
    },
    {
      id = "SHUCKLE", sprite = "shuckle", dex = 213, types = { "BUG", "ROCK" },
      baseStats = { hp = 20, attack = 10, defense = 230, speed = 5, special = 230 },
      catchRate = 190, baseExp = 61, growthRate = "MEDIUM_FAST",
      level1Moves = { "CONSTRICT", "WITHDRAW" },
      learnset = { { level = 20, move = "ACID_ARMOR" } },
      evolutions = {},
      icon = "HELIX", frontSize = 4,
      dexEntry = { kind = "MOLD", heightFt = 2, heightIn = 0, weight = 45.2 },
      dexText = "Hides berries in its\nshell to ferment into\njuice, then barely\nmoves for months.",
    },
    {
      id = "HERACROSS", sprite = "heracross", dex = 214, types = { "BUG", "FIGHTING" },
      baseStats = { hp = 80, attack = 125, defense = 75, speed = 85, special = 68 },
      catchRate = 45, baseExp = 175, growthRate = "SLOW",
      level1Moves = { "TACKLE", "LEER" },
      learnset = { { level = 15, move = "FURY_ATTACK" }, { level = 25, move = "HORN_ATTACK" } },
      evolutions = {},
      icon = "BUG", frontSize = 6,
      dexEntry = { kind = "SINGLE HORN", heightFt = 4, heightIn = 11, weight = 119.0 },
      dexText = "Wedges its horn under\na foe and launches it\nstraight up to measure\nits own strength.",
    },
    {
      id = "SNEASEL", sprite = "sneasel", dex = 215, types = { "DARK", "ICE" },
      baseStats = { hp = 55, attack = 95, defense = 55, speed = 115, special = 55 },
      catchRate = 60, baseExp = 132, growthRate = "MEDIUM_SLOW",
      level1Moves = { "LEER", "SCRATCH" },
      learnset = { { level = 15, move = "BITE" }, { level = 25, move = "SLASH" } },
      evolutions = {},
      icon = "QUADRUPED", frontSize = 6,
      dexEntry = { kind = "SHARP CLAW", heightFt = 2, heightIn = 11, weight = 61.7 },
      dexText = "Climbs icy cliffs to\nraid nests, using its\nclaws to snatch eggs\nbefore the parent returns.",
    },
    {
      id = "TEDDIURSA", sprite = "teddiursa", dex = 216, types = { "NORMAL" },
      baseStats = { hp = 60, attack = 80, defense = 50, speed = 40, special = 50 },
      catchRate = 120, baseExp = 72, growthRate = "MEDIUM_FAST",
      level1Moves = { "SCRATCH", "LEER" },
      learnset = { { level = 10, move = "FURY_SWIPES" } },
      evolutions = { { method = "LEVEL", level = 30, species = "URSARING" } },
      icon = "QUADRUPED", frontSize = 5,
      dexEntry = { kind = "LITTLE BEAR", heightFt = 2, heightIn = 0, weight = 19.8 },
      dexText = "Licks its palms and\nrubs the honey-shaped\nmark on its face for\ngood luck finding food.",
    },
    {
      id = "URSARING", sprite = "ursaring", dex = 217, types = { "NORMAL" },
      baseStats = { hp = 90, attack = 130, defense = 75, speed = 55, special = 75 },
      catchRate = 60, baseExp = 175, growthRate = "MEDIUM_FAST",
      level1Moves = { "SCRATCH", "LEER", "FURY_SWIPES" },
      learnset = { { level = 35, move = "HYPER_BEAM" }, { level = 45, move = "THRASH" } },
      evolutions = {},
      icon = "QUADRUPED", frontSize = 6,
      dexEntry = { kind = "HIBERNATOR", heightFt = 5, heightIn = 11, weight = 277.3 },
      dexText = "Claws deep grooves\ninto trees to mark a\nterritory it patrols\nfor food from memory.",
    },
    {
      id = "SLUGMA", sprite = "slugma", dex = 218, types = { "FIRE" },
      baseStats = { hp = 40, attack = 40, defense = 40, speed = 20, special = 55 },
      catchRate = 190, baseExp = 50, growthRate = "MEDIUM_FAST",
      level1Moves = { "SMOG", "EMBER" },
      learnset = { { level = 15, move = "ACID" } },
      evolutions = { { method = "LEVEL", level = 38, species = "MAGCARGO" } },
      icon = "HELIX", frontSize = 5,
      dexEntry = { kind = "LAVA", heightFt = 2, heightIn = 4, weight = 77.2 },
      dexText = "Its molten body cools\nand cracks if it stops\nmoving, so it never\nstays in one place long.",
    },
    {
      id = "MAGCARGO", sprite = "magcargo", dex = 219, types = { "FIRE", "ROCK" },
      baseStats = { hp = 50, attack = 50, defense = 120, speed = 30, special = 80 },
      catchRate = 75, baseExp = 139, growthRate = "MEDIUM_FAST",
      level1Moves = { "SMOG", "EMBER", "ACID" },
      learnset = { { level = 42, move = "FIRE_BLAST" }, { level = 48, move = "ROCK_SLIDE" } },
      evolutions = {},
      icon = "HELIX", frontSize = 6,
      dexEntry = { kind = "LAVA", heightFt = 2, heightIn = 4, weight = 121.3 },
      dexText = "Its shell hardened\nfrom cooled magma is\nso brittle a light tap\ncrumbles it to powder.",
    },
    {
      id = "SWINUB", sprite = "swinub", dex = 220, types = { "ICE", "GROUND" },
      baseStats = { hp = 50, attack = 50, defense = 40, speed = 50, special = 30 },
      catchRate = 225, baseExp = 50, growthRate = "SLOW",
      level1Moves = { "TACKLE", "TAIL_WHIP" },
      learnset = { { level = 15, move = "ICE_PUNCH" } },
      evolutions = { { method = "LEVEL", level = 33, species = "PILOSWINE" } },
      icon = "QUADRUPED", frontSize = 5,
      dexEntry = { kind = "PIG", heightFt = 1, heightIn = 4, weight = 14.3 },
      dexText = "Snuffles the frozen\nground for buried food,\nleaving its snout\nred and sore by dusk.",
    },
    {
      id = "PILOSWINE", sprite = "piloswine", dex = 221, types = { "ICE", "GROUND" },
      baseStats = { hp = 100, attack = 100, defense = 80, speed = 50, special = 60 },
      catchRate = 75, baseExp = 158, growthRate = "SLOW",
      level1Moves = { "TACKLE", "TAIL_WHIP", "ICE_PUNCH" },
      learnset = { { level = 40, move = "BLIZZARD" }, { level = 48, move = "EARTHQUAKE" } },
      evolutions = {},
      icon = "QUADRUPED", frontSize = 6,
      dexEntry = { kind = "SWINE", heightFt = 3, heightIn = 7, weight = 123.5 },
      dexText = "Its shaggy coat traps\nso much warmth that\nold herds are said to\nmelt their own caves.",
    },
    {
      id = "CORSOLA", sprite = "corsola", dex = 222, types = { "WATER", "ROCK" },
      baseStats = { hp = 55, attack = 55, defense = 85, speed = 35, special = 75 },
      catchRate = 60, baseExp = 113, growthRate = "FAST",
      level1Moves = { "TACKLE", "HARDEN" },
      learnset = { { level = 15, move = "BUBBLEBEAM" }, { level = 25, move = "RECOVER" } },
      evolutions = {},
      icon = "WATER", frontSize = 5,
      dexEntry = { kind = "CORAL", heightFt = 2, heightIn = 0, weight = 11.0 },
      dexText = "Regrows any broken\nbranch of its coral\nbody within a single\nwarm-water tide.",
    },
    {
      id = "REMORAID", sprite = "remoraid", dex = 223, types = { "WATER" },
      baseStats = { hp = 35, attack = 65, defense = 35, speed = 65, special = 50 },
      catchRate = 190, baseExp = 60, growthRate = "MEDIUM_FAST",
      level1Moves = { "WATER_GUN", "LEER" },
      learnset = { { level = 12, move = "PSYBEAM" } },
      evolutions = { { method = "LEVEL", level = 25, species = "OCTILLERY" } },
      icon = "WATER", frontSize = 4,
      dexEntry = { kind = "JET", heightFt = 2, heightIn = 0, weight = 26.5 },
      dexText = "Can spit a jet of\nwater hard enough to\nknock prey twice its\nsize clean out of the sea.",
    },
    {
      id = "OCTILLERY", sprite = "octillery", dex = 224, types = { "WATER" },
      baseStats = { hp = 75, attack = 105, defense = 75, speed = 45, special = 90 },
      catchRate = 75, baseExp = 165, growthRate = "MEDIUM_FAST",
      level1Moves = { "WATER_GUN", "LEER", "PSYBEAM" },
      learnset = { { level = 35, move = "HYDRO_PUMP" }, { level = 45, move = "SMOKESCREEN" } },
      evolutions = {},
      icon = "WATER", frontSize = 6,
      dexEntry = { kind = "JET", heightFt = 2, heightIn = 11, weight = 62.8 },
      dexText = "Squeezes its whole\nbody into a rocky gap\nand waits, tentacles\ncoiled, for prey to pass.",
    },
    {
      id = "DELIBIRD", sprite = "delibird", dex = 225, types = { "ICE", "FLYING" },
      baseStats = { hp = 45, attack = 55, defense = 45, speed = 75, special = 55 },
      catchRate = 45, baseExp = 101, growthRate = "FAST",
      level1Moves = { "PECK", "GROWL" },
      learnset = { { level = 15, move = "FURY_ATTACK" }, { level = 25, move = "WATERFALL" } },
      evolutions = {},
      icon = "BIRD", frontSize = 5,
      dexEntry = { kind = "DELIVERY", heightFt = 2, heightIn = 11, weight = 35.3 },
      dexText = "Gives away whatever\nis packed in its tail\npouch to any traveler\nit finds lost in snow.",
    },
    {
      id = "MANTINE", sprite = "mantine", dex = 226, types = { "WATER", "FLYING" },
      baseStats = { hp = 65, attack = 40, defense = 70, speed = 70, special = 110 },
      catchRate = 25, baseExp = 165, growthRate = "SLOW",
      level1Moves = { "TACKLE", "SUPERSONIC" },
      learnset = { { level = 20, move = "BUBBLEBEAM" }, { level = 35, move = "HAZE" } },
      evolutions = {},
      icon = "WATER", frontSize = 7,
      dexEntry = { kind = "KITE", heightFt = 6, heightIn = 11, weight = 485.0 },
      dexText = "Leaps clear of the\nwaves and glides on\nits huge fins before\nsplashing down again.",
    },
    {
      id = "SKARMORY", sprite = "skarmory", dex = 227, types = { "STEEL", "FLYING" },
      baseStats = { hp = 65, attack = 80, defense = 140, speed = 70, special = 55 },
      catchRate = 25, baseExp = 163, growthRate = "SLOW",
      level1Moves = { "PECK", "SAND_ATTACK" },
      learnset = { { level = 20, move = "FURY_ATTACK" }, { level = 35, move = "SWIFT" } },
      evolutions = {},
      icon = "BIRD", frontSize = 6,
      dexEntry = { kind = "ARMOR BIRD", heightFt = 5, heightIn = 7, weight = 111.3 },
      dexText = "Its razor feathers\nare sharpened on\nrock and were once\nprized as blades.",
    },
    {
      id = "HOUNDOUR", sprite = "houndour", dex = 228, types = { "DARK", "FIRE" },
      baseStats = { hp = 45, attack = 60, defense = 30, speed = 65, special = 65 },
      catchRate = 120, baseExp = 66, growthRate = "SLOW",
      level1Moves = { "LEER", "EMBER" },
      learnset = { { level = 12, move = "BITE" } },
      evolutions = { { method = "LEVEL", level = 24, species = "HOUNDOOM" } },
      icon = "QUADRUPED", frontSize = 5,
      dexEntry = { kind = "DARK", heightFt = 2, heightIn = 0, weight = 23.8 },
      dexText = "Hunts in packs that\nyip back and forth to\nsurround prey from\nevery direction at once.",
    },
    {
      id = "HOUNDOOM", sprite = "houndoom", dex = 229, types = { "DARK", "FIRE" },
      baseStats = { hp = 75, attack = 90, defense = 50, speed = 95, special = 95 },
      catchRate = 45, baseExp = 175, growthRate = "SLOW",
      level1Moves = { "LEER", "EMBER", "BITE" },
      learnset = { { level = 30, move = "FIRE_SPIN" }, { level = 40, move = "FLAMETHROWER" } },
      evolutions = {},
      icon = "QUADRUPED", frontSize = 6,
      dexEntry = { kind = "DARK", heightFt = 4, heightIn = 11, weight = 77.2 },
      dexText = "Its howl at dusk is\nsaid to be the last\nthing seen by anyone\nwho hears it too close.",
    },
    -- KINGDRA: evolution-only (Seadra + trade, see batch header note).
    {
      id = "KINGDRA", sprite = "kingdra", dex = 230, types = { "WATER", "DRAGON" },
      baseStats = { hp = 75, attack = 95, defense = 95, speed = 85, special = 95 },
      catchRate = 25, baseExp = 160, growthRate = "MEDIUM_FAST",
      level1Moves = { "WATER_GUN", "SMOKESCREEN" },
      learnset = { { level = 40, move = "HYDRO_PUMP" }, { level = 50, move = "DRAGON_RAGE" } },
      evolutions = {},
      icon = "WATER", frontSize = 6,
      dexEntry = { kind = "DRAGON", heightFt = 4, heightIn = 3, weight = 335.1 },
      dexText = "Sleeps buried in\nseafloor sand through\nstorms too violent\nfor any ship to sail.",
    },
    {
      id = "PHANPY", sprite = "phanpy", dex = 231, types = { "GROUND" },
      baseStats = { hp = 90, attack = 60, defense = 60, speed = 40, special = 40 },
      catchRate = 120, baseExp = 66, growthRate = "MEDIUM_FAST",
      level1Moves = { "TACKLE", "DEFENSE_CURL" },
      learnset = { { level = 12, move = "GROWL" } },
      evolutions = { { method = "LEVEL", level = 25, species = "DONPHAN" } },
      icon = "QUADRUPED", frontSize = 5,
      dexEntry = { kind = "LONG NOSE", heightFt = 1, heightIn = 8, weight = 73.9 },
      dexText = "Clears a path through\nbrush with its trunk,\nplaying by knocking\nover anything in reach.",
    },
    {
      id = "DONPHAN", sprite = "donphan", dex = 232, types = { "GROUND" },
      baseStats = { hp = 90, attack = 120, defense = 120, speed = 50, special = 60 },
      catchRate = 60, baseExp = 175, growthRate = "MEDIUM_FAST",
      level1Moves = { "TACKLE", "DEFENSE_CURL", "GROWL" },
      learnset = { { level = 35, move = "EARTHQUAKE" }, { level = 45, move = "ROCK_SLIDE" } },
      evolutions = {},
      icon = "QUADRUPED", frontSize = 6,
      dexEntry = { kind = "ARMOR", heightFt = 3, heightIn = 7, weight = 264.6 },
      dexText = "Curls into a wheel\nand rolls downhill,\npicking up enough\nspeed to flatten trees.",
    },
    -- PORYGON2: evolution-only (Porygon + trade, see batch header note).
    {
      id = "PORYGON2", sprite = "porygon2", dex = 233, types = { "NORMAL" },
      baseStats = { hp = 85, attack = 80, defense = 90, speed = 60, special = 100 },
      catchRate = 45, baseExp = 180, growthRate = "MEDIUM_FAST",
      level1Moves = { "TACKLE", "CONVERSION" },
      learnset = { { level = 35, move = "PSYBEAM" }, { level = 45, move = "TRI_ATTACK" } },
      evolutions = {},
      icon = "BALL", frontSize = 5,
      dexEntry = { kind = "VIRTUAL", heightFt = 2, heightIn = 0, weight = 71.6 },
      dexText = "An upgrade let it\ncross freely between\nthe real world and\nthe data it came from.",
    },
    {
      id = "STANTLER", sprite = "stantler", dex = 234, types = { "NORMAL" },
      baseStats = { hp = 73, attack = 95, defense = 62, speed = 85, special = 75 },
      catchRate = 45, baseExp = 163, growthRate = "SLOW",
      level1Moves = { "TACKLE", "LEER" },
      learnset = { { level = 15, move = "CONFUSE_RAY" }, { level = 25, move = "STOMP" } },
      evolutions = {},
      icon = "QUADRUPED", frontSize = 6,
      dexEntry = { kind = "BIG HORN", heightFt = 4, heightIn = 7, weight = 157.0 },
      dexText = "Its antlers are said\nto warp the space\naround anyone who\nstares too long.",
    },
    {
      id = "SMEARGLE", sprite = "smeargle", dex = 235, types = { "NORMAL" },
      baseStats = { hp = 55, attack = 20, defense = 35, speed = 75, special = 33 },
      catchRate = 45, baseExp = 88, growthRate = "MEDIUM_FAST",
      level1Moves = { "POUND", "GROWL" },
      learnset = { { level = 10, move = "DEFENSE_CURL" } },
      evolutions = {},
      icon = "QUADRUPED", frontSize = 5,
      dexEntry = { kind = "PAINTER", heightFt = 3, heightIn = 11, weight = 128.0 },
      dexText = "Marks territory with\nfluid from its tail,\nand every mark comes\nout a different colour.",
    },
    -- TYROGUE/HITMONTOP: see the TYROGUE_* evolution_methods above this
    -- table for the real stat-comparison mechanic (level 20, no simplification).
    {
      id = "TYROGUE", sprite = "tyrogue", dex = 236, types = { "FIGHTING" },
      baseStats = { hp = 35, attack = 35, defense = 35, speed = 35, special = 35 },
      catchRate = 45, baseExp = 42, growthRate = "MEDIUM_FAST",
      level1Moves = { "LOW_KICK", "LEER" },
      learnset = { { level = 10, move = "ROLLING_KICK" } },
      evolutions = {
        { method = "TYROGUE_ATK_GT_DEF", level = 20, species = "HITMONLEE" },
        { method = "TYROGUE_DEF_GT_ATK", level = 20, species = "HITMONCHAN" },
        { method = "TYROGUE_ATK_EQ_DEF", level = 20, species = "HITMONTOP" },
      },
      icon = "MON", frontSize = 4,
      dexEntry = { kind = "SCUFFLE", heightFt = 2, heightIn = 3, weight = 46.3 },
      dexText = "Trains constantly,\nunsure yet whether it\nwill grow into a boxer,\na kicker, or a spinner.",
    },
    {
      id = "HITMONTOP", sprite = "hitmontop", dex = 237, types = { "FIGHTING" },
      baseStats = { hp = 50, attack = 95, defense = 95, speed = 70, special = 73 },
      catchRate = 45, baseExp = 159, growthRate = "MEDIUM_FAST",
      level1Moves = { "LOW_KICK", "ROLLING_KICK", "LEER" },
      learnset = { { level = 35, move = "SUBMISSION" }, { level = 45, move = "COUNTER" } },
      evolutions = {},
      icon = "MON", frontSize = 6,
      dexEntry = { kind = "HANDSTAND", heightFt = 4, heightIn = 7, weight = 106.0 },
      dexText = "Fights while spinning\non its head, kicking\nfaster the longer\nthe spin keeps going.",
    },
    -- SMOOCHUM/ELEKID/MAGBY: real Gen2 mechanic already IS a flat level-up
    -- (unlike Pichu/Cleffa/Igglybuff, these three are not friendship babies)
    -- into the existing vanilla JYNX/ELECTABUZZ/MAGMAR — no simplification.
    {
      id = "SMOOCHUM", sprite = "smoochum", dex = 238, types = { "ICE", "PSYCHIC_TYPE" },
      baseStats = { hp = 45, attack = 30, defense = 15, speed = 65, special = 75 },
      catchRate = 45, baseExp = 61, growthRate = "MEDIUM_FAST",
      level1Moves = { "POUND", "LICK" },
      learnset = { { level = 15, move = "CONFUSION" } },
      evolutions = { { method = "LEVEL", level = 30, species = "JYNX" } },
      icon = "MON", frontSize = 4,
      dexEntry = { kind = "STAR SHAPE", heightFt = 1, heightIn = 4, weight = 13.2 },
      dexText = "Checks its reflection\nin ice before every\nbattle, and sulks if\nit doesn't like what it sees.",
    },
    {
      id = "ELEKID", sprite = "elekid", dex = 239, types = { "ELECTRIC" },
      baseStats = { hp = 45, attack = 63, defense = 37, speed = 95, special = 60 },
      catchRate = 45, baseExp = 72, growthRate = "MEDIUM_FAST",
      level1Moves = { "QUICK_ATTACK", "LEER" },
      learnset = { { level = 15, move = "THUNDERSHOCK" } },
      evolutions = { { method = "LEVEL", level = 30, species = "ELECTABUZZ" } },
      icon = "MON", frontSize = 5,
      dexEntry = { kind = "ELECTRIC", heightFt = 2, heightIn = 0, weight = 55.1 },
      dexText = "Waves its arms to\nbuild up a static\ncharge, then grins\nright before it shocks you.",
    },
    {
      id = "MAGBY", sprite = "magby", dex = 240, types = { "FIRE" },
      baseStats = { hp = 45, attack = 75, defense = 37, speed = 83, special = 63 },
      catchRate = 45, baseExp = 73, growthRate = "MEDIUM_FAST",
      level1Moves = { "EMBER", "LEER" },
      learnset = { { level = 15, move = "SMOKESCREEN" } },
      evolutions = { { method = "LEVEL", level = 30, species = "MAGMAR" } },
      icon = "MON", frontSize = 5,
      dexEntry = { kind = "LIVE COAL", heightFt = 2, heightIn = 4, weight = 47.6 },
      dexText = "Its body burns at\nover 1000 degrees;\nthe flame at its\nmouth never quite goes out.",
    },
    {
      id = "MILTANK", sprite = "miltank", dex = 241, types = { "NORMAL" },
      baseStats = { hp = 95, attack = 80, defense = 105, speed = 100, special = 55 },
      catchRate = 45, baseExp = 172, growthRate = "SLOW",
      level1Moves = { "TACKLE", "DEFENSE_CURL" },
      learnset = { { level = 20, move = "STOMP" }, { level = 30, move = "BODY_SLAM" } },
      evolutions = {},
      icon = "QUADRUPED", frontSize = 6,
      dexEntry = { kind = "MILK COW", heightFt = 3, heightIn = 11, weight = 166.4 },
      dexText = "Its milk restores\nvigor to anyone, well\nor sick, who is lucky\nenough to be offered a cup.",
    },
    -- BLISSEY: evolution-only (Chansey + friendship simplified to LEVEL,
    -- same house rule as CROBAT/GOLBAT at the top of this file).
    {
      id = "BLISSEY", sprite = "blissey", dex = 242, types = { "NORMAL" },
      baseStats = { hp = 255, attack = 10, defense = 10, speed = 55, special = 105 },
      catchRate = 30, baseExp = 215, growthRate = "FAST",
      level1Moves = { "POUND", "GROWL" },
      learnset = { { level = 45, move = "DOUBLESLAP" }, { level = 55, move = "SOFTBOILED" } },
      evolutions = {},
      icon = "MON", frontSize = 6,
      dexEntry = { kind = "HAPPINESS", heightFt = 4, heightIn = 3, weight = 76.3 },
      dexText = "Shares an egg from\nits pouch with anyone\nhaving a bad day, and\nseems to know who needs it.",
    },
    -- RAIKOU/ENTEI/SUICUNE/LUGIA/HO_OH/CELEBI: see the batch header note —
    -- registered, dex-complete, deliberately not in ROUTE_ADDITIONS.
    {
      id = "RAIKOU", sprite = "raikou", dex = 243, types = { "ELECTRIC" },
      baseStats = { hp = 90, attack = 85, defense = 75, speed = 115, special = 108 },
      catchRate = 3, baseExp = 255, growthRate = "SLOW",
      level1Moves = { "TACKLE", "LEER", "THUNDERSHOCK", "QUICK_ATTACK" },
      learnset = { { level = 50, move = "THUNDERBOLT" }, { level = 65, move = "THUNDER" } },
      evolutions = {},
      icon = "QUADRUPED", frontSize = 7,
      dexEntry = { kind = "THUNDER", heightFt = 6, heightIn = 3, weight = 392.4 },
      dexText = "Runs faster than\nlightning itself, and\nis said to have burst\nfrom a struck tree.",
    },
    {
      id = "ENTEI", sprite = "entei", dex = 244, types = { "FIRE" },
      baseStats = { hp = 115, attack = 115, defense = 85, speed = 100, special = 83 },
      catchRate = 3, baseExp = 255, growthRate = "SLOW",
      level1Moves = { "TACKLE", "LEER", "EMBER", "ROAR" },
      learnset = { { level = 50, move = "FLAMETHROWER" }, { level = 65, move = "FIRE_BLAST" } },
      evolutions = {},
      icon = "QUADRUPED", frontSize = 7,
      dexEntry = { kind = "VOLCANO", heightFt = 6, heightIn = 11, weight = 436.5 },
      dexText = "Its roar is said to\nbe a mountain erupting.\nEmbers trail behind\nit with every stride.",
    },
    {
      id = "SUICUNE", sprite = "suicune", dex = 245, types = { "WATER" },
      baseStats = { hp = 100, attack = 75, defense = 115, speed = 85, special = 103 },
      catchRate = 3, baseExp = 255, growthRate = "SLOW",
      level1Moves = { "TACKLE", "LEER", "WATER_GUN", "MIST" },
      learnset = { { level = 50, move = "ICE_BEAM" }, { level = 65, move = "HYDRO_PUMP" } },
      evolutions = {},
      icon = "QUADRUPED", frontSize = 7,
      dexEntry = { kind = "AURORA", heightFt = 6, heightIn = 7, weight = 412.3 },
      dexText = "Runs the coastline\npurifying water as it\ngoes, never resting\nlong enough to be seen twice.",
    },
    {
      id = "LARVITAR", sprite = "larvitar", dex = 246, types = { "ROCK", "GROUND" },
      baseStats = { hp = 50, attack = 64, defense = 50, speed = 41, special = 48 },
      catchRate = 45, baseExp = 60, growthRate = "SLOW",
      level1Moves = { "TACKLE", "SCREECH" },
      learnset = { { level = 15, move = "BITE" } },
      evolutions = { { method = "LEVEL", level = 30, species = "PUPITAR" } },
      icon = "QUADRUPED", frontSize = 5,
      dexEntry = { kind = "ROCK SKIN", heightFt = 2, heightIn = 0, weight = 158.7 },
      dexText = "Born already knowing\nhow to eat a mountain\nhollow for a nest by\nthe time it wakes up.",
    },
    {
      id = "PUPITAR", sprite = "pupitar", dex = 247, types = { "ROCK", "GROUND" },
      baseStats = { hp = 70, attack = 84, defense = 70, speed = 51, special = 68 },
      catchRate = 45, baseExp = 144, growthRate = "SLOW",
      level1Moves = { "TACKLE", "SCREECH", "BITE" },
      learnset = { { level = 40, move = "ROCK_SLIDE" } },
      evolutions = { { method = "LEVEL", level = 55, species = "TYRANITAR" } },
      icon = "HELIX", frontSize = 6,
      dexEntry = { kind = "HARD SHELL", heightFt = 3, heightIn = 11, weight = 335.1 },
      dexText = "Vents building\npressure through gaps\nin its shell as it\nreshapes what's inside.",
    },
    {
      id = "TYRANITAR", sprite = "tyranitar", dex = 248, types = { "ROCK", "DARK" },
      baseStats = { hp = 100, attack = 134, defense = 110, speed = 61, special = 98 },
      catchRate = 45, baseExp = 243, growthRate = "SLOW",
      level1Moves = { "TACKLE", "SCREECH", "BITE", "ROCK_SLIDE" },
      learnset = { { level = 60, move = "EARTHQUAKE" }, { level = 70, move = "HYPER_BEAM" } },
      evolutions = {},
      icon = "QUADRUPED", frontSize = 7,
      dexEntry = { kind = "ARMOR", heightFt = 6, heightIn = 7, weight = 445.3 },
      dexText = "Levels whatever\nstands in its path,\nsaid to keep growing\nfor as long as it lives.",
    },
    {
      id = "LUGIA", sprite = "lugia", dex = 249, types = { "PSYCHIC_TYPE", "FLYING" },
      baseStats = { hp = 106, attack = 90, defense = 130, speed = 110, special = 122 },
      catchRate = 3, baseExp = 255, growthRate = "SLOW",
      level1Moves = { "TACKLE", "CONFUSION", "WHIRLWIND", "RECOVER" },
      learnset = { { level = 60, move = "PSYCHIC_M" }, { level = 70, move = "HYDRO_PUMP" } },
      evolutions = {},
      icon = "BIRD", frontSize = 7,
      dexEntry = { kind = "DIVING", heightFt = 17, heightIn = 1, weight = 476.2 },
      dexText = "A single wingbeat is\nsaid to fell buildings,\nso it sleeps deep\nunderwater out of caution.",
    },
    {
      id = "HO_OH", sprite = "hooh", dex = 250, types = { "FIRE", "FLYING" },
      baseStats = { hp = 106, attack = 130, defense = 90, speed = 90, special = 132 },
      catchRate = 3, baseExp = 255, growthRate = "SLOW",
      level1Moves = { "TACKLE", "LEER", "EMBER", "SKY_ATTACK" },
      learnset = { { level = 60, move = "FIRE_BLAST" }, { level = 70, move = "RECOVER" } },
      evolutions = {},
      icon = "BIRD", frontSize = 7,
      dexEntry = { kind = "RAINBOW", heightFt = 12, heightIn = 6, weight = 438.7 },
      dexText = "Said to bring the\nrainbow that follows a\nstorm, and to grant\neternal life to whoever sees it.",
    },
    {
      id = "CELEBI", sprite = "celebi", dex = 251, types = { "PSYCHIC_TYPE", "GRASS" },
      baseStats = { hp = 100, attack = 100, defense = 100, speed = 100, special = 100 },
      catchRate = 45, baseExp = 250, growthRate = "MEDIUM_SLOW",
      level1Moves = { "CONFUSION", "GROWTH", "LEECH_SEED", "PSYBEAM" },
      learnset = { { level = 50, move = "SOLARBEAM" }, { level = 60, move = "PSYCHIC_M" } },
      evolutions = {},
      icon = "FAIRY", frontSize = 4,
      dexEntry = { kind = "TIME TRAVEL", heightFt = 2, heightIn = 0, weight = 11.0 },
      dexText = "Said to visit from\nanother time whenever\na forest is in danger,\nthen vanish before it's thanked.",
    },
  }

  ----------------------------------------------------------------------------
  -- 2) Register dex text, then each species.
  ----------------------------------------------------------------------------
  local BY_ID = {}

  for _, def in ipairs(SPECIES) do
    local textId = "_" .. def.id .. "_DexText"
    mod.content.text:register(textId, def.dexText)

    mod.content.pokemon:register(def.id, {
      id = def.id, name = def.id, dex = def.dex, types = def.types,
      baseStats = def.baseStats,
      catchRate = def.catchRate, baseExp = def.baseExp,
      growthRate = def.growthRate,
      level1Moves = def.level1Moves, learnset = def.learnset,
      evolutions = def.evolutions,
      spriteFront = "assets/" .. def.sprite .. "_front.png",
      spriteBack  = "assets/" .. def.sprite .. "_back.png",
      frontSize = def.frontSize, icon = def.icon, trueColor = true,
      dexEntry = {
        kind = def.dexEntry.kind,
        heightFt = def.dexEntry.heightFt, heightIn = def.dexEntry.heightIn,
        weight = def.dexEntry.weight,
        text = textId,
      },
    })

    BY_ID[def.id] = def
  end

  ----------------------------------------------------------------------------
  -- 2b) Extend an EXISTING vanilla species' evolution list (Golbat -> Crobat,
  -- see the CROBAT species comment above for the friendship simplification).
  ----------------------------------------------------------------------------
  mod.content.pokemon:patch("GOLBAT", {
    evolutions = { __append = { { method = "LEVEL", level = 45, species = "CROBAT" } } },
  })
  mod.content.pokemon:patch("GLOOM", {
    evolutions = { __append = { { method = "ITEM", item = "WATER_STONE", species = "BELLOSSOM" } } },
  })
  mod.content.pokemon:patch("EEVEE", {
    evolutions = { __append = {
      { method = "ITEM", item = "LEAF_STONE", species = "ESPEON" },
      { method = "ITEM", item = "MOON_STONE", species = "UMBREON" },
    } },
  })
  mod.content.pokemon:patch("POLIWHIRL", {
    evolutions = { __append = { { method = "TRADE", species = "POLITOED" } } },
  })
  mod.content.pokemon:patch("SLOWPOKE", {
    evolutions = { __append = { { method = "TRADE", species = "SLOWKING" } } },
  })
  mod.content.pokemon:patch("ONIX", {
    evolutions = { __append = { { method = "TRADE", species = "STEELIX" } } },
  })
  mod.content.pokemon:patch("SCYTHER", {
    evolutions = { __append = { { method = "TRADE", species = "SCIZOR" } } },
  })
  mod.content.pokemon:patch("SEADRA", {
    evolutions = { __append = { { method = "TRADE", species = "KINGDRA" } } },
  })
  mod.content.pokemon:patch("PORYGON", {
    evolutions = { __append = { { method = "TRADE", species = "PORYGON2" } } },
  })
  mod.content.pokemon:patch("CHANSEY", {
    evolutions = { __append = { { method = "LEVEL", level = 45, species = "BLISSEY" } } },
  })

  ----------------------------------------------------------------------------
  -- 3) Serve sprites from the mod's own PNGs (in colour).
  ----------------------------------------------------------------------------
  mod.hooks:wrap("pokemon.sprite", function(next, originalPath, ctx)
    local def = ctx and BY_ID[ctx.species]
    if def then
      ctx.trueColor = true
      local side = ctx.side == "back" and "back" or "front"
      return ASSETS .. "/" .. def.sprite .. "_" .. side .. ".png"
    end
    return next(originalPath, ctx)
  end, 950)

  ----------------------------------------------------------------------------
  -- 4) Starter wild spawn (base forms only), unchanged from the original
  --    gen2_starters mod — user-confirmed working, left as its own simple
  --    anywhere-chance since starters have no canon wild habitat to place
  --    them in thematically.
  ----------------------------------------------------------------------------
  local WILD_BASES = { "CHIKORITA", "CYNDAQUIL", "TOTODILE" }

  mod.options:define({
    { key = "spawn", label = "STARTER SPAWN", type = "choice", default = "common",
      choices = { { "OFF", "off" }, { "RARE", "rare" },
                  { "COMMON", "common" }, { "ALWAYS", "always" } } },
    { key = "routemons", label = "ROUTE GEN2 SPAWNS", type = "choice", default = "on",
      choices = { { "ON", "on" }, { "OFF", "off" } } },
    { key = "trainermons", label = "NPC GEN2 TEAMS", type = "choice", default = "off",
      choices = { { "OFF", "off" }, { "RARE", "rare" },
                  { "HALF", "half" }, { "ALWAYS", "always" } } },
    -- TEMP test aid, not meant to ship: forces every wild encounter to one
    -- of the species this mod has registered so far, ignoring route theming
    -- entirely — lets you check sprites/stats/evolutions without walking to
    -- each specific route. Remove this option once batch 2 is stable.
    { key = "debugall", label = "DEBUG: ANY PORTED", type = "choice", default = "off",
      choices = { { "OFF", "off" }, { "ON", "on" } } },
  })
  local RATE = { off = 0, rare = 0.15, common = 0.5, always = 1.0 }
  local TRAINER_RATE = { off = 0, rare = 0.25, half = 0.5, always = 1.0 }
  local starterRate = RATE.common
  local routeMonsOn = true
  local debugAllOn = false
  local trainerRate = 0

  local ALL_IDS = {}
  for _, def in ipairs(SPECIES) do ALL_IDS[#ALL_IDS + 1] = def.id end

  local function optionValue(game, key)
    local opts = game and game.save and game.save.options
    local bucket = opts and opts.modOptions and opts.modOptions[mod.id]
    local v = bucket and bucket[key]
    if v == nil then v = mod.options:get(key) end
    return v
  end

  mod.hooks:wrap("input.step", function(next, game)
    starterRate = RATE[optionValue(game, "spawn")] or RATE.common
    routeMonsOn = optionValue(game, "routemons") ~= "off"
    debugAllOn = optionValue(game, "debugall") == "on"
    trainerRate = TRAINER_RATE[optionValue(game, "trainermons")] or 0
    return next()
  end)

  ----------------------------------------------------------------------------
  -- 5) Thematic per-route wild placement for the #161-181 batch, based on
  --    the REAL Kanto encounter tables (yellow/data/generated/encounters.lua)
  --    — every vanilla route/area already uses all 10 of Gen1's fixed
  --    encounter-bucket slots, so this rolls AFTER the vanilla pick and
  --    substitutes by ctx.mapId instead of touching the encounter data
  --    itself (see the file header for why). `chance` is checked once per
  --    step that already resolved to a vanilla encounter on that route;
  --    `options` picks uniformly among that route's new residents.
  ----------------------------------------------------------------------------
  local ROUTE_ADDITIONS = {
    ROUTE_1          = { chance = 0.16, options = {
      { "SENTRET", 2, 4 }, { "SUNKERN", 2, 4 }, { "MILTANK", 8, 12 },
    } },
    ROUTE_2          = { chance = 0.14, options = {
      { "SENTRET", 3, 5 }, { "PICHU", 2, 4 }, { "SNUBBULL", 3, 5 },
    } },
    VIRIDIAN_FOREST  = { chance = 0.18, options = {
      { "HOOTHOOT", 4, 7 }, { "LEDYBA", 3, 6 }, { "SPINARAK", 3, 6 }, { "PINECO", 4, 7 },
    } },
    MT_MOON_1F       = { chance = 0.10, options = { { "CLEFFA", 8, 10 } } },
    MT_MOON_B1F      = { chance = 0.10, options = { { "CLEFFA", 9, 11 } } },
    MT_MOON_B2F      = { chance = 0.10, options = { { "CLEFFA", 9, 11 }, { "SHUCKLE", 10, 13 } } },
    ROUTE_5          = { chance = 0.10, options = { { "IGGLYBUFF", 14, 16 } } },
    ROUTE_6          = { chance = 0.10, options = { { "MARILL", 15, 17 } } },
    ROUTE_9          = { chance = 0.12, options = { { "NATU", 16, 18 }, { "PHANPY", 16, 19 } } },
    ROUTE_10         = { chance = 0.10, options = { { "SUDOWOODO", 18, 21 } } },
    ROUTE_11         = { chance = 0.12, options = { { "HOPPIP", 15, 17 }, { "SMEARGLE", 15, 18 } } },
    ROUTE_12         = { chance = 0.10, options = { { "WOOPER", 15, 17 } } },
    ROCK_TUNNEL_1F   = { chance = 0.12, options = { { "NATU", 16, 19 }, { "TYROGUE", 17, 20 } } },
    ROCK_TUNNEL_B1F  = { chance = 0.10, options = { { "HOUNDOUR", 20, 23 } } },
    ROUTE_19         = { chance = 0.14, options = { { "CHINCHOU", 15, 30 }, { "CORSOLA", 15, 20 } } },
    ROUTE_20         = { chance = 0.14, options = {
      { "CHINCHOU", 15, 25 }, { "LANTURN", 25, 35 }, { "REMORAID", 15, 20 }, { "MANTINE", 20, 25 },
    } },
    ROUTE_22         = { chance = 0.10, options = { { "GIRAFARIG", 3, 6 } } },
    ROUTE_23         = { chance = 0.10, options = { { "SKARMORY", 40, 44 } } },
    SEAFOAM_ISLANDS_1F = { chance = 0.10, options = { { "QWILFISH", 25, 28 } } },
    SEAFOAM_ISLANDS_B1F = { chance = 0.12, options = { { "SWINUB", 20, 24 }, { "SMOOCHUM", 20, 24 } } },
    SEAFOAM_ISLANDS_B2F = { chance = 0.10, options = { { "DELIBIRD", 24, 28 } } },
    SEAFOAM_ISLANDS_B3F = { chance = 0.10, options = { { "LANTURN", 27, 31 } } },
    SEAFOAM_ISLANDS_B4F = { chance = 0.10, options = { { "LANTURN", 29, 33 } } },
    POWER_PLANT      = { chance = 0.14, options = { { "MAREEP", 28, 32 }, { "ELEKID", 28, 33 } } },
    POKEMON_MANSION_1F = { chance = 0.12, options = { { "SLUGMA", 24, 28 }, { "MAGBY", 24, 28 } } },
    SAFARI_ZONE_NORTH = { chance = 0.08, options = { { "TOGEPI", 20, 20 } } },
    SAFARI_ZONE_EAST = { chance = 0.10, options = { { "YANMA", 20, 25 }, { "HERACROSS", 20, 25 } } },
    SAFARI_ZONE_WEST = { chance = 0.08, options = { { "WOBBUFFET", 20, 25 } } },
    ROUTE_24         = { chance = 0.12, options = {
      { "LEDIAN", 17, 19 }, { "ARIADOS", 17, 19 }, { "AIPOM", 15, 18 },
    } },
    ROUTE_25         = { chance = 0.12, options = {
      { "LEDIAN", 17, 19 }, { "ARIADOS", 17, 19 }, { "TEDDIURSA", 15, 18 }, { "STANTLER", 20, 24 },
    } },
    DIGLETTS_CAVE    = { chance = 0.10, options = { { "DUNSPARCE", 18, 22 } } },
    POKEMON_TOWER_3F = { chance = 0.10, options = { { "MURKROW", 18, 22 } } },
    POKEMON_TOWER_4F = { chance = 0.10, options = { { "MURKROW", 18, 22 } } },
    POKEMON_TOWER_5F = { chance = 0.10, options = { { "MISDREAVUS", 20, 24 } } },
    POKEMON_TOWER_6F = { chance = 0.10, options = { { "MISDREAVUS", 20, 24 } } },
    VICTORY_ROAD_1F  = { chance = 0.10, options = { { "GLIGAR", 38, 42 } } },
    VICTORY_ROAD_2F  = { chance = 0.10, options = { { "SNEASEL", 40, 44 } } },
    VICTORY_ROAD_3F  = { chance = 0.08, options = { { "LARVITAR", 40, 45 } } },
    CERULEAN_CAVE_1F = { chance = 0.06, options = { { "UNOWN", 45, 50 } } },
  }

  mod.hooks:wrap("encounter.species", function(next, enc, ctx)
    enc = next(enc, ctx)
    if type(enc) == "table" and debugAllOn and ctx and ctx.rng then
      enc.species = ALL_IDS[math.floor(ctx.rng() * #ALL_IDS) + 1]
      return enc
    end
    if type(enc) == "table" and starterRate > 0
       and ctx and ctx.rng and ctx.rng() < starterRate then
      enc.species = WILD_BASES[math.floor(ctx.rng() * #WILD_BASES) + 1]
      if not enc.level or enc.level < 5 then enc.level = 5 end
      return enc
    end
    if type(enc) == "table" and routeMonsOn and ctx and ctx.mapId and ctx.rng then
      local add = ROUTE_ADDITIONS[ctx.mapId]
      if add and ctx.rng() < add.chance then
        local opt = add.options[math.floor(ctx.rng() * #add.options) + 1]
        local lo, hi = opt[2], opt[3]
        enc.species = opt[1]
        enc.level = lo + math.floor(ctx.rng() * (hi - lo + 1))
      end
    end
    return enc
  end)

  ----------------------------------------------------------------------------
  -- 5b) Swap some of a trainer's Gen1 team for their Gen2 counterparts.
  --   BattleState.newTrainer fires the `trainer.party` hook with
  --   (oppClass, partyIndex, partyDef) BEFORE instantiating the mons, and uses
  --   whatever party list we return. Every vanilla trainer slot is exactly
  --   {species, level} (checked the ROM cache: 995 slots, zero custom movesets),
  --   and the engine rebuilds stats + the natural level-up moveset from the
  --   species — so a swapped slot just needs the new id. The boss special-move
  --   tables (Brock's BIDE, the E4's 5th-mon move, the Champion's starter) are
  --   applied LATER by slot index, so they still land on a swapped species.
  --
  --   SWAP_EVO = the Gen2 evolutions THIS mod already teaches each Gen1 line
  --   (a trainer's mon "becomes" what it'd evolve into in Gen2). SWAP_THEME =
  --   curated same-niche Gen2 analogues for the rest. EVO wins when a species
  --   is in both. Every target id is one this mod registers (validated).
  --
  --   The flip is DETERMINISTIC per (class, party, slot) via a stable string
  --   hash — a given trainer always fields the same team across rematches
  --   instead of re-rolling every battle. `trainerRate` (the NPC GEN2 TEAMS
  --   option) is the fraction of eligible slots that flip. Shared trainer data
  --   is never mutated: swapped slots are NEW tables, others pass by reference.
  ----------------------------------------------------------------------------
  local SWAP_EVO = {
    GOLBAT = "CROBAT", ONIX = "STEELIX", SCYTHER = "SCIZOR",
    SEADRA = "KINGDRA", PORYGON = "PORYGON2", POLIWHIRL = "POLITOED",
    SLOWPOKE = "SLOWKING", CHANSEY = "BLISSEY", GLOOM = "BELLOSSOM",
    EEVEE = "ESPEON",
  }
  local SWAP_THEME = {
    RATTATA = "SENTRET", RATICATE = "FURRET",
    PIDGEY = "HOOTHOOT", PIDGEOTTO = "NOCTOWL", PIDGEOT = "NOCTOWL",
    SPEAROW = "MURKROW", FEAROW = "SKARMORY",
    MEOWTH = "AIPOM", PERSIAN = "GRANBULL",
    MANKEY = "TYROGUE", PRIMEAPE = "HITMONTOP",
    MACHOP = "TYROGUE", MACHOKE = "HITMONTOP", MACHAMP = "URSARING",
    GROWLITHE = "HOUNDOUR", ARCANINE = "HOUNDOOM",
    VULPIX = "HOUNDOUR", NINETALES = "HOUNDOOM",
    PONYTA = "MAGBY", RAPIDASH = "MAGCARGO",
    ODDISH = "HOPPIP", VILEPLUME = "JUMPLUFF",
    BELLSPROUT = "SUNKERN", WEEPINBELL = "SKIPLOOM", VICTREEBEL = "SUNFLORA",
    EXEGGCUTE = "SUNKERN", EXEGGUTOR = "SUNFLORA",
    POLIWAG = "WOOPER", POLIWRATH = "QUAGSIRE",
    TENTACOOL = "CHINCHOU", TENTACRUEL = "LANTURN",
    GOLDEEN = "REMORAID", SEAKING = "OCTILLERY",
    HORSEA = "REMORAID", KRABBY = "CORSOLA",
    STARYU = "CORSOLA", STARMIE = "CORSOLA",
    SHELLDER = "QWILFISH", LAPRAS = "MANTINE",
    GEODUDE = "PHANPY", GRAVELER = "PHANPY", GOLEM = "DONPHAN",
    SANDSHREW = "PHANPY", SANDSLASH = "DONPHAN",
    RHYHORN = "PHANPY", RHYDON = "DONPHAN",
    ABRA = "NATU", KADABRA = "XATU", ALAKAZAM = "XATU",
    DROWZEE = "NATU", HYPNO = "XATU",
    GASTLY = "MISDREAVUS", HAUNTER = "MISDREAVUS", GENGAR = "MISDREAVUS",
    VOLTORB = "MAREEP", ELECTRODE = "FLAAFFY",
    MAGNEMITE = "MAREEP", MAGNETON = "AMPHAROS",
    CATERPIE = "LEDYBA", METAPOD = "PINECO", BUTTERFREE = "LEDIAN",
    WEEDLE = "SPINARAK", KAKUNA = "PINECO", BEEDRILL = "ARIADOS",
    VENONAT = "SPINARAK", VENOMOTH = "YANMA",
    PARAS = "PINECO", PARASECT = "FORRETRESS",
    TAUROS = "STANTLER", DODUO = "NATU", DODRIO = "XATU",
    AERODACTYL = "GLIGAR",
  }

  local function swapTarget(species)
    return SWAP_EVO[species] or SWAP_THEME[species]
  end

  -- stable [0,1) hash (djb2-style, kept exact within double precision; no bit
  -- lib and no love.math.random, so the roll is identical every battle & save).
  local function hash01(s)
    local h = 5381
    for i = 1, #s do
      h = (h * 33 + s:byte(i)) % 2147483647
    end
    return h / 2147483647
  end

  mod.hooks:wrap("trainer.party", function(next, oppClass, partyIndex, party)
    party = next(oppClass, partyIndex, party) or party
    if trainerRate <= 0 or type(party) ~= "table" then return party end
    local out = {}
    for i, slot in ipairs(party) do
      local target = slot and slot.species and swapTarget(slot.species)
      local key = tostring(oppClass) .. ":" .. tostring(partyIndex)
                  .. ":" .. i .. ":" .. tostring(slot and slot.species)
      if target and hash01(key) < trainerRate then
        out[i] = { species = target, level = slot.level }
      else
        out[i] = slot
      end
    end
    return out
  end)

  ----------------------------------------------------------------------------
  -- 5c) "EVO INFO" — a new entry in the party menu's per-Pokemon action
  --   submenu (STATS / SWITCH / ...) that opens a page listing that species'
  --   evolutions and their conditions, Gen 1 AND Gen 2 together. Because this
  --   mod PATCHES the Gen 2 lines onto the vanilla species (Eevee gains
  --   Espeon/Umbreon, Golbat gains Crobat, ...), `data.pokemon[sp].evolutions`
  --   already holds the merged list — reading it is all that's needed; each
  --   entry is tagged [GEN1]/[GEN2] by the target's dex number (>=152 = Gen2).
  --
  --   Seams used (both zero-guesswork, read from the engine source):
  --     * ui.party.submenu hook (PartyMenu.lua:648) hands us the action list +
  --       the chosen mon; we append an entry via mod.ui.insertAfter("STATS").
  --     * a hook-injected entry carries `onSelect(mon, game)` instead of an
  --       action id (PartyMenu.lua:347) — we push our own screen state there.
  --   Font/Theme/stack are engine internals (hence the manifest permission),
  --   reached through the stable `mod.ui` facade.
  ----------------------------------------------------------------------------
  local UI = mod.ui
  local PartyMenu = require("src.ui.PartyMenu") -- for the 16x16 party icon

  local function prettyId(id)
    return (tostring(id):gsub("_", " "))
  end

  -- Gen tag by the RESULT species' dex: this mod's own species are #152-251.
  local function genTag(data, species)
    local d = data.pokemon[species]
    return (d and d.dex and d.dex >= 152) and "GEN2" or "GEN1"
  end

  -- Human-readable trigger for one evolution row ({method, level?, item?}).
  local function condText(evo)
    local m = evo.method
    if m == "LEVEL" then
      return (evo.level and evo.level > 1) and ("Lv. " .. evo.level) or "Level up"
    elseif m == "ITEM" then
      return "Use " .. prettyId(evo.item or "?")
    elseif m == "TRADE" then
      return evo.item and ("Trade w/ " .. prettyId(evo.item)) or "Trade"
    elseif m == "TYROGUE_ATK_GT_DEF" then
      return "Lv." .. (evo.level or 20) .. " ATK>DEF"
    elseif m == "TYROGUE_DEF_GT_ATK" then
      return "Lv." .. (evo.level or 20) .. " DEF>ATK"
    elseif m == "TYROGUE_ATK_EQ_DEF" then
      return "Lv." .. (evo.level or 20) .. " ATK=DEF"
    elseif m == "FRIENDSHIP" then
      return "Friendship"
    else
      local s = prettyId(m or "?")
      if evo.level and evo.level > 1 then s = s .. " Lv." .. evo.level end
      return s
    end
  end

  local function speciesName(data, sp)
    local d = data.pokemon[sp]
    return (d and d.name) or sp
  end

  -- Build a structured item list once, at open time. Each item is either a
  -- flush-left header/text line (8px tall) or an evolution block (16px tall:
  -- a 16x16 party icon on the left + a name/tag line over a condition line).
  local function evoItem(data, sp, evo)
    return { kind = "evo", species = sp,
             name = speciesName(data, sp) .. "[" .. genTag(data, sp) .. "]",
             cond = condText(evo) }
  end

  local function buildItems(data, species)
    local items = {}
    local def = data.pokemon[species]
    local evos = (def and def.evolutions) or {}
    if #evos == 0 then
      items[#items + 1] = { kind = "text", text = "This POKeMON does" }
      items[#items + 1] = { kind = "text", text = "not evolve." }
    else
      items[#items + 1] = { kind = "text", text = "EVOLVES INTO:" }
      for _, evo in ipairs(evos) do
        items[#items + 1] = evoItem(data, evo.species, evo)
      end
    end
    -- reverse lookup: what evolves INTO this species (shows Gen2 babies too)
    local from = {}
    for sp, d in pairs(data.pokemon) do
      for _, evo in ipairs(d.evolutions or {}) do
        if evo.species == species then from[#from + 1] = { sp = sp, evo = evo } end
      end
    end
    if #from > 0 then
      items[#items + 1] = { kind = "text", text = "" }
      items[#items + 1] = { kind = "text", text = "EVOLVES FROM:" }
      for _, f in ipairs(from) do
        items[#items + 1] = evoItem(data, f.sp, f.evo)
      end
    end
    return items
  end

  local EvoInfo = {}
  EvoInfo.__index = EvoInfo
  EvoInfo.isOpaque = true
  EvoInfo.TOP = 18   -- first content row (under title + divider)
  EvoInfo.BOTTOM = 132 -- last usable y before the A/B:BACK footer

  local function itemHeight(it) return it.kind == "evo" and 16 or 8 end

  function EvoInfo.new(g, mon)
    local self = setmetatable({}, EvoInfo)
    self.game = g
    local species = (type(mon) == "table" and mon.species) or mon
    self.title = speciesName(g.data, species)
    self.items = buildItems(g.data, species)
    self.scroll = 0
    -- max scroll = how far down we can go and still bottom-align the last item
    local budget, fit = EvoInfo.BOTTOM - EvoInfo.TOP, 0
    for i = #self.items, 1, -1 do
      budget = budget - itemHeight(self.items[i])
      if budget < 0 then break end
      fit = fit + 1
    end
    self.maxScroll = math.max(0, #self.items - fit)
    return self
  end

  function EvoInfo:update()
    local input = self.game.input
    if input:wasPressed("a") or input:wasPressed("b") then
      if self.game.stack:top() == self then self.game.stack:pop() end
      return
    end
    if input:wasPressed("down") then
      self.scroll = math.min(self.maxScroll, self.scroll + 1)
    elseif input:wasPressed("up") then
      self.scroll = math.max(0, self.scroll - 1)
    end
  end

  function EvoInfo:draw()
    local Font = UI.Font
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.rectangle("fill", 0, 0, 160, 144)
    love.graphics.setColor(0, 0, 0, 1)
    Font.draw(self.title, 8, 4)
    Font.draw("EVO INFO", 96, 4)
    love.graphics.rectangle("fill", 0, 14, 160, 1)
    local y = EvoInfo.TOP
    local last = self.scroll
    for i = self.scroll + 1, #self.items do
      local it = self.items[i]
      local h = itemHeight(it)
      if y + h > EvoInfo.BOTTOM then break end
      if it.kind == "evo" then
        love.graphics.setColor(1, 1, 1, 1) -- baked icon grays draw true on white
        PartyMenu.drawIcon(self.game, { species = it.species }, 8, y, false, 0)
        love.graphics.setColor(0, 0, 0, 1)
        Font.draw(it.name, 28, y)
        Font.draw(it.cond, 28, y + 8)
      else
        Font.draw(it.text, 8, y)
      end
      y = y + h
      last = i
    end
    -- standard GB "more below" marker (Theme.moreArrow, charmap $EE) when the
    -- list runs past the visible window; DOWN scrolls
    if last < #self.items then Font.drawCode(UI.Theme.moreArrow, 150, 124) end
    Font.draw("A/B:BACK", 8, 136)
    love.graphics.setColor(1, 1, 1, 1)
  end

  mod.hooks:wrap("ui.party.submenu", function(next, g, items, mon, ctx)
    items = next(g, items, mon, ctx) or items
    if type(items) ~= "table" or not (mon and mon.species) then return items end
    UI.insertAfter(items, "STATS", {
      label = "EVO INFO",
      onSelect = function(chosen)
        g.stack:push(EvoInfo.new(g, chosen or mon))
      end,
    })
    return items
  end)

  ----------------------------------------------------------------------------
  -- 6) Legendary static encounters — one-time walk-up-and-battle objects,
  --    the SAME mechanism the vanilla game already uses for Zapdos/Articuno/
  --    Moltres/Mewtwo (confirmed from the live map data + OverworldController
  --    source, not guessed): a legendary is just an entry in a map's
  --    `objects` list carrying a `pokemon` field. OverworldState:talkTo
  --    starts the wild battle; objectVisible() hides the object forever once
  --    `save.defeatedTrainers[mapId.."_obj_"..index]` is set, which the
  --    engine's OWN talkTo:onFinish already does on any non-lose/non-run
  --    result (win OR catch) — no mod.save flag needed, the vanilla
  --    "beat a legendary once" gate just works on a mod-added one too.
  --    `range` is the direction the PLAYER must approach from; picked to
  --    match a real vanilla legendary's convention (mostly DOWN, like
  --    Articuno/Mewtwo) since none of these rooms' exact walkable tiles are
  --    known ahead of time. `sprite` is only the overworld standing pose
  --    before battle starts (battle art comes from THIS mod's own sprites
  --    via the pokemon.sprite hook, same as every other species above) —
  --    SPRITE_BIRD for the two avian ones, SPRITE_MONSTER otherwise, both
  --    confirmed-valid from the vanilla legendary objects themselves.
  --
  --    Coordinates are a best-effort placement near an existing, confirmed-
  --    walkable object on each target map (not guessed blind), but NOT
  --    verified in-game yet — if one doesn't appear or can't be reached,
  --    that's the thing to report back; it's a coordinate/range tweak, not
  --    a redesign.
  ----------------------------------------------------------------------------
  local LEGENDARY_SPOTS = {
    { map = "POWER_PLANT", label = "PowerPlant", species = "RAIKOU",
      level = 45, x = 6, y = 9, range = "DOWN", sprite = "SPRITE_MONSTER" },
    { map = "POKEMON_MANSION_1F", label = "PokemonMansion1F", species = "ENTEI",
      level = 45, x = 18, y = 18, range = "DOWN", sprite = "SPRITE_MONSTER" },
    { map = "SEAFOAM_ISLANDS_B1F", label = "SeafoamIslandsB1F", species = "SUICUNE",
      level = 45, x = 19, y = 6, range = "DOWN", sprite = "SPRITE_MONSTER" },
    { map = "SEAFOAM_ISLANDS_B4F", label = "SeafoamIslandsB4F", species = "LUGIA",
      level = 55, x = 7, y = 15, range = "DOWN", sprite = "SPRITE_BIRD" },
    { map = "VICTORY_ROAD_2F", label = "VictoryRoad2F", species = "HO_OH",
      level = 55, x = 4, y = 8, range = "LEFT", sprite = "SPRITE_BIRD" },
    { map = "VIRIDIAN_FOREST", label = "ViridianForest", species = "CELEBI",
      level = 40, x = 14, y = 17, range = "DOWN", sprite = "SPRITE_MONSTER" },
  }

  local LEGENDARY_FLAVOR = {
    RAIKOU = "RAIKOU crackles\nwith static, daring\nyou closer!",
    ENTEI = "ENTEI's mane\nburns like a\nlit fuse!",
    SUICUNE = "SUICUNE's eyes\nask if you are\nworthy!",
    LUGIA = "The deep goes\nquiet as LUGIA\nrises to meet you!",
    HO_OH = "HO-OH's wings\nscatter light like\na shattered rainbow!",
    CELEBI = "CELEBI blinks\nin from nowhere,\ncurious about you!",
  }

  -- Stable, unique NUMBER per legendary. NPC.new formats objDef.index with
  -- %d (engine 0.1.75+), so a STRING index crashes the game on map load
  -- ("bad argument #3 to 'format'"). Fixed numeric values keep the vanilla
  -- "defeated once" gate (save.defeatedTrainers[mapId.."_obj_"..index]) stable
  -- across saves. Each legendary sits on its own map, so any value clear of
  -- that map's real objects works; these are kept unique for safety.
  local LEGENDARY_OBJ_INDEX = {
    RAIKOU = 901, ENTEI = 902, SUICUNE = 903,
    LUGIA = 904, HO_OH = 905, CELEBI = 906,
  }

  for _, spot in ipairs(LEGENDARY_SPOTS) do
    local textId = "_GEN2_" .. spot.species .. "_ENCOUNTER"
    mod.content.text:register(textId, LEGENDARY_FLAVOR[spot.species])
    mod.content.text_pointers:patch(spot.label, { [textId] = { text = textId } })
    mod.content.maps:patch(spot.map, {
      objects = { __append = { {
        index = LEGENDARY_OBJ_INDEX[spot.species] or 900,
        name = spot.map .. "_" .. spot.species,
        pokemon = spot.species,
        level = spot.level,
        movement = "STAY",
        range = spot.range,
        sprite = spot.sprite,
        text = textId,
        x = spot.x,
        y = spot.y,
      } } },
    })
  end

  if mod.log and mod.log.info then
    mod.log:info("Gen 2 Dex loaded: #152-251 (100 species), route-placed wild spawns, 6 legendary static encounters")
  end
end
