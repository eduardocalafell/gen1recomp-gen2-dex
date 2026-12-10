"""Regenerates POKEDEX.md from main.lua. Run from anywhere:

    python tools/gen_pokedex_doc.py

Parses the SPECIES table, the ROUTE_ADDITIONS wild-placement table, and the
mod.content.pokemon:patch(...) calls directly out of main.lua (real brace-
balance parsing, not a naive regex -- a `\\{(.*?)\\}` miscounts as soon as a
route has 2+ options) so the doc can never drift out of sync with the code.
"""
import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src = open(os.path.join(ROOT, 'main.lua'), encoding='utf-8').read()


def balanced_braces(text, start_idx):
    assert text[start_idx] == '{'
    depth = 0
    for i in range(start_idx, len(text)):
        if text[i] == '{':
            depth += 1
        elif text[i] == '}':
            depth -= 1
            if depth == 0:
                return text[start_idx + 1:i], i + 1
    raise ValueError("unbalanced braces")


# ---- parse ROUTE_ADDITIONS: route -> {chance, options:[(species,lo,hi)]}
ra_marker = src.index('local ROUTE_ADDITIONS = {')
ra_start = src.index('{', ra_marker)
ra_body, _ = balanced_braces(src, ra_start)

spawn_index = {}  # species -> [(route, pct, lo, hi)]
pos = 0
top_level = re.compile(r'(\w+)\s*=\s*\{')
while True:
    rm = top_level.search(ra_body, pos)
    if not rm:
        break
    route = rm.group(1)
    entry_body, end_idx = balanced_braces(ra_body, rm.end() - 1)
    pos = end_idx  # skip past this whole entry -- don't descend into its nested "options = {"

    chance = float(re.search(r'chance\s*=\s*([\d.]+)', entry_body).group(1))
    opt_marker = entry_body.index('options')
    opt_start = entry_body.index('{', opt_marker)
    opts_body, _ = balanced_braces(entry_body, opt_start)
    opts = re.findall(r'\{\s*"([A-Z_0-9]+)"\s*,\s*(\d+)\s*,\s*(\d+)\s*\}', opts_body)
    n = len(opts)
    for sp, lo, hi in opts:
        spawn_index.setdefault(sp, []).append((route, chance * 100 / n, lo, hi))

TYPE_LABEL = {"PSYCHIC_TYPE": "PSYCHIC"}


def label(name):
    return TYPE_LABEL.get(name, name.replace('_', ' ').title().replace(' ', ''))


EVO_ROW_RE = re.compile(
    r'\{\s*method\s*=\s*"([A-Z_]+)"(?:,\s*level\s*=\s*(\d+))?(?:,\s*item\s*=\s*"(\w+)")?,\s*species\s*=\s*"(\w+)"\s*\}')

TYROGUE_LABEL = {"TYROGUE_ATK_GT_DEF": "Atk>Def", "TYROGUE_DEF_GT_ATK": "Def>Atk",
                 "TYROGUE_ATK_EQ_DEF": "Atk=Def"}


def describe_evo(method, level, item, target):
    if method == "LEVEL":
        return f"Lv{level} -> {target}"
    if method == "ITEM":
        return f"{label(item)} -> {target}"
    if method == "TRADE":
        return f"Trade -> {target}"
    if method.startswith("TYROGUE_"):
        return f"Lv{level} ({TYROGUE_LABEL[method]}) -> {target}"
    return f"{method} -> {target}"


def source_desc(from_id, method, level, item):
    if method == "LEVEL":
        return f"{from_id} at Lv{level}"
    if method == "ITEM":
        return f"{from_id} + {label(item)}"
    if method == "TRADE":
        return f"{from_id} (trade)"
    if method.startswith("TYROGUE_"):
        return f"{from_id} at Lv{level} ({TYROGUE_LABEL[method]})"
    return from_id


evolves_from = {}  # target species id -> human description of its source

# patches onto EXISTING vanilla species (Golbat -> Crobat etc.)
patch_calls = re.findall(r'mod\.content\.pokemon:patch\("(\w+)",\s*\{(.*?)\n  \}\)', src, re.S)
for from_id, body in patch_calls:
    for method, level, item, target in EVO_ROW_RE.findall(body):
        evolves_from[target] = source_desc(from_id, method, level, item)

# ---- parse starters directly from source (small, stable)
starter_ids = set(re.findall(r'"([A-Z_0-9]+)"', re.search(r'WILD_BASES\s*=\s*\{([^}]*)\}', src).group(1)))

# ---- parse LEGENDARY_SPOTS: species -> "static encounter" description
legendary_static = {}
ls_marker = src.index('local LEGENDARY_SPOTS = {')
ls_start = src.index('{', ls_marker)
ls_body, _ = balanced_braces(src, ls_start)
for m in re.finditer(
        r'map = "(\w+)".*?species = "(\w+)",\s*\n\s*level = (\d+), x = (\d+), y = (\d+)',
        ls_body, re.S):
    map_id, species, level, x, y = m.groups()
    legendary_static[species] = f"Static encounter: {map_id} (Lv{level}, one-time)"
legendary_ids = set(legendary_static.keys())

# ---- pass 1: parse every species block, collect raw fields + evo rows
blocks = re.split(r'\n    \{\n      id = "', src)[1:]
parsed = []
for b in blocks:
    full = 'id = "' + b
    sp_id = full.split('"', 1)[1].split('"', 1)[0]
    sprite = re.search(r'sprite = "(\w+)"', full).group(1)
    dex = int(re.search(r'dex = (\d+)', full).group(1))
    types = [t.strip('" ') for t in re.findall(r'types = \{ ([^}]*) \}', full)[0].split(',')]
    types_disp = '/'.join(label(t) if t == "PSYCHIC_TYPE" else t.title() for t in types)

    stats = re.search(
        r'baseStats = \{ hp = (\d+), attack = (\d+), defense = (\d+), speed = (\d+), special = (\d+) \}', full)
    stats_disp = '/'.join(stats.groups()) if stats else '?'

    catch = re.search(r'catchRate = (\d+)', full).group(1)
    growth = re.search(r'growthRate = "(\w+)"', full).group(1)

    evo_start = full.index('{', full.index('evolutions = {'))
    evo_body, _ = balanced_braces(full, evo_start)
    evo_targets = EVO_ROW_RE.findall(evo_body)  # [(method,level,item,target), ...]
    for method, level, item, target in evo_targets:
        evolves_from[target] = source_desc(sp_id, method, level, item)
    evo_disp = '<br>'.join(describe_evo(*e) for e in evo_targets) if evo_targets else '-'

    parsed.append({
        'dex': dex, 'sprite': sprite, 'id': sp_id, 'types': types_disp,
        'stats': stats_disp, 'catch': catch, 'growth': growth, 'evo': evo_disp,
    })

# ---- pass 2: now that evolves_from is complete, compute "where"
rows = []
for r in parsed:
    sp_id = r['id']
    if sp_id in legendary_ids:
        where = f"*{legendary_static[sp_id]}*"
    elif sp_id in starter_ids:
        where = "*Any route, low chance — STARTER SPAWN option*"
    elif sp_id in spawn_index:
        parts = []
        for route, pct, lo, hi in spawn_index[sp_id]:
            lvl = f"Lv{lo}" if lo == hi else f"Lv{lo}-{hi}"
            parts.append(f"{route} (~{pct:.1f}%, {lvl})")
        where = '<br>'.join(parts)
    elif sp_id in evolves_from:
        where = f"*Evolution only — from {evolves_from[sp_id]}*"
    else:
        where = "*Evolution only*"
    rows.append({**r, 'where': where})

rows.sort(key=lambda r: r['dex'])

out = []
out.append("# Gen 2 Dex — species reference\n")
out.append(
    "Every species this mod adds: sprite, type(s), base stats "
    "(HP/Atk/Def/Spe/Spc), catch rate, growth rate, evolution, and where it "
    "spawns in the wild (route/area, the approximate target share per encounter "
    "step on that route, and the level range) — generated straight from "
    "`main.lua`'s `SPECIES`, `ROUTE_ADDITIONS`, `LEGENDARY_SPOTS`, and "
    "`:patch(...)` calls, so it can't drift out of sync with the code. "
    "Regenerate with `python tools/gen_pokedex_doc.py`.\n")
out.append(
    "Wild percentages are approximate targets for the weighted extended tables, "
    "with STARTER SPAWN set to OFF and no other encounter mods. Native slots "
    "remain present; integer weights and 256-roll rounding affect actual odds. "
    "Aquatic placements use surfing tables; other placements use grass/indoor "
    "tables. Missing or inactive tables are skipped. The starter override can "
    "replace any table result. See the main README for details.\n")
out.append("| # | Sprite | Name | Type | HP/Atk/Def/Spe/Spc | Catch | Growth | Evolves | Wild location (chance, level) |")
out.append("|---|---|---|---|---|---|---|---|---|")
for r in rows:
    name = r['id'].replace('_', '-').title()
    img = f"![{name}](assets/{r['sprite']}_front.png)"
    out.append(
        f"| {r['dex']} | {img} | {name} | {r['types']} | {r['stats']} | "
        f"{r['catch']} | {r['growth']} | {r['evo']} | {r['where']} |"
    )

doc = '\n'.join(out) + '\n'
out_path = os.path.join(ROOT, 'POKEDEX.md')
with open(out_path, 'w', encoding='utf-8') as f:
    f.write(doc)

print(f"wrote {out_path}, {len(rows)} rows")
