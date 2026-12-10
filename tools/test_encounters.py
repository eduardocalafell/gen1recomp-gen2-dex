"""Exercise the complete mod with the real encounter library in Lua 5.1.

pip install lupa
python tools/test_encounters.py --library ../extended_encounter_table/main.lua
Add --game-data-root <pokemon-love2d> to check imported Red/Blue/Yellow tables.
Only the content registry and hook host are simulated; no game files are changed.
"""
import argparse
from pathlib import Path

from lupa.lua51 import LuaRuntime

ROOT = Path(__file__).resolve().parents[1]
BOOTSTRAP = r'''
package.preload["src.ui.PartyMenu"] = function() return {} end
function merge(target, patch)
  for key, value in pairs(patch) do
    if type(value) == "table" and value.__append then
      target[key] = target[key] or {}
      for _, entry in ipairs(value.__append) do
        table.insert(target[key], entry)
      end
    elseif type(value) == "table" and not value[1] then
      target[key] = target[key] or {}
      merge(target[key], value)
    else
      target[key] = value
    end
  end
end
function registry(data)
  return {
    get = function(_, key) return data[key] end,
    register = function(_, key, value) data[key] = value end,
    patch = function(_, key, value)
      if type(value) == "table" then
        data[key] = data[key] or {}
        merge(data[key], value)
      else data[key] = value end
    end,
  }
end
function setup(rows, routeOption)
  local constants = {encounterBuckets = {51, 102, 141, 166, 191, 216, 229, 242, 253, 256}}
  local content = {
    encounters = registry(rows), constants = registry(constants),
    pokemon = registry(setmetatable({}, {__index = function() return {} end})),
  }
  setmetatable(content, {__index = function(self, key)
    local value = registry({}); rawset(self, key, value); return value
  end})
  local hooks, warnings, calls = {}, {}, {}
  local function host()
    return {content = content, exports = {}, hooks = {
      wrap = function(_, name, callback) hooks[name] = callback end,
    }}
  end
  local library = host()
  initLibrary(library)
  local append = library.exports.append
  library.exports.append = function(caller, map, terrain, entries)
    calls[#calls + 1] = {map = map, terrain = terrain, entries = entries, caller = caller}
    return append(caller, map, terrain, entries)
  end
  local mod = host()
  mod.id, mod.path, mod.ui = "gen2_dex", ".", {}
  mod.find = function(id) assert(id == "extended_encounter_table"); return library end
  local options = {routemons = routeOption, spawn = "off", trainermons = "off"}
  mod.options = {
    define = function() end,
    get = function(_, key) return options[key] end,
  }
  mod.log = {info = function() end, warn = function(_, message)
    warnings[#warnings + 1] = message
  end}
  initDex(mod)
  return mod, library, hooks, calls, warnings, options
end
'''


def run(library, rows_source, label):
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.globals().initLibrary = lua.execute(library)
    lua.globals().initDex = lua.execute((ROOT / 'main.lua').read_text(encoding='utf-8'))
    lua.execute(BOOTSTRAP)
    lua.globals().loadRows = lua.eval('function() ' + rows_source + ' end')
    lua.execute(r'''
local rows = loadRows()
local original = loadRows()
local mod, library, hooks, calls, warnings, options = setup(rows, "on")
assert(#calls > 30, "expected thematic placements across Kanto")
local aquatic = {ROUTE_19 = true, ROUTE_20 = true, SEAFOAM_ISLANDS_1F = true,
  SEAFOAM_ISLANDS_B3F = true, SEAFOAM_ISLANDS_B4F = true}
for _, call in ipairs(calls) do
  assert(call.caller == mod, "patches must belong to the dex mod")
  assert(call.terrain == (aquatic[call.map] and "water" or "grass"))
  local area = rows[call.map][call.terrain]
  local native = original[call.map][call.terrain]
  assert(area.rate == native.rate)
  assert(#area.slots == #native.slots + #call.entries and #area.slots <= 256)
  for i, entry in ipairs(native.slots) do
    assert(area.slots[i].species == entry.species and area.slots[i].level == entry.level)
  end
  local selected = {}
  for roll = 1, 256 do
    local ctx = {mapId = call.map, terrain = call.terrain}
    local result = hooks["encounter.roll"](function(view)
      assert(view.grass.buckets[#area.slots] == 256)
      for i, boundary in ipairs(view.grass.buckets) do
        if roll <= boundary then return area.slots[i] end
      end
      error("uncovered roll")
    end, {grass = area}, ctx)
    selected[result] = true
  end
  for _, entry in ipairs(area.slots) do assert(selected[entry], "unreachable slot") end
end
-- Route additions must not consume RNG or replace another mod's chosen result.
hooks["input.step"](function() end, {})
local enc = {species = "OTHER_MOD_SPECIES", level = 12}
assert(hooks["encounter.species"](function(e) return e end, enc,
  {mapId = "ROUTE_1", rng = function() error("unexpected route reroll") end}) == enc)
assert(enc.species == "OTHER_MOD_SPECIES" and enc.level == 12)
options.spawn = "always"
hooks["input.step"](function() end, {})
hooks["encounter.species"](function(e) return e end, enc, {rng = function() return 0 end})
assert(enc.species == "CHIKORITA")
local _, _, _, disabled = setup(loadRows(), "off")
assert(#disabled == 0, "OFF must not append slots")
-- Missing tables are skipped; aquatic entries never fall back to grass.
local absent = loadRows()
absent.ROUTE_19 = false
absent.ROUTE_1.grass.rate = 0
local _, _, _, remaining, missing = setup(absent, "on")
assert(#remaining == #calls - 2 and #missing == #warnings + 2)
-- Existing extensions must retain their slot and selection weight.
local shared = loadRows()
local sharedMod, lib = setup(shared, "off")
lib.exports.append(sharedMod, "ROUTE_1", "grass", {{species = "PIKACHU", level = 99, weight = 25}})
setup(shared, "on")
assert(shared.ROUTE_1.grass.slots[11].species == "PIKACHU")
assert(shared.ROUTE_1.eet_grass.weights[11] == 25)
''')
    print(f'{label}: registration, all 256 rolls, native slots, terrain, options, '
          'missing tables and existing extensions passed')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--library', type=Path, required=True)
    parser.add_argument('--game-data-root', type=Path)
    args = parser.parse_args()
    library = args.library.read_text(encoding='utf-8')
    if args.game_data_root:
        for game in ('red', 'blue', 'yellow'):
            path = args.game_data_root / game / 'data/generated/encounters.lua'
            run(library, path.read_text(encoding='utf-8'), game)
    else:
        # A fresh native table per map, with both terrains available.
        run(library, '''
return setmetatable({}, {__index = function(self, key)
  local row = {}
  for _, terrain in ipairs({"grass", "water"}) do
    local slots = {}
    for i = 1, 10 do slots[i] = {species = "PIDGEY", level = i} end
    row[terrain] = {rate = 25, slots = slots}
  end
  rawset(self, key, row)
  return row
end})
''', 'fixture')
