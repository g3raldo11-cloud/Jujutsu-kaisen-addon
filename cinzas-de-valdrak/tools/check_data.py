#!/usr/bin/env python3
"""Confere as referências entre os arquivos de data/ (e os ids citados no código).

Procura ids que não existem: inimigos, chefes, elites, NPCs, itens, notas, Lanternas, locais,
acampamentos, missões, receitas, regiões e pontos de entrada usados por missões, regiões e
recompensas, e ids com prefixo conhecido (q_, sq_, note_, art_, leg_, ln_, qi_, ach_, unique_,
scroll_r_) em qualquer valor dos dados ou texto entre aspas do código. Confere também o mapa:
conteúdo dentro da área de jogo (antes da cordilheira da borda), saídas antes da barreira
invisível e acampamentos longe de estradas, saídas e outros locais.

    python3 tools/check_data.py        (da pasta cinzas-de-valdrak; só usa a biblioteca padrão)

Termina com "DATA_DONE problemas=N" e código de saída 1 se houver problema.
"""
import glob
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def load(name):
    with open(os.path.join(ROOT, 'data', name + '.json'), encoding='utf-8') as f:
        return json.load(f)


def ids(obj):
    """Ids de uma lista de objetos com "id" ou de um dicionário id -> objeto."""
    if isinstance(obj, list):
        return {x['id'] for x in obj if isinstance(x, dict) and 'id' in x}
    if isinstance(obj, dict):
        return {v.get('id', k) for k, v in obj.items() if isinstance(v, dict) and not k.startswith('_')}
    return set()


D = {os.path.basename(f)[:-5]: json.load(open(f, encoding='utf-8')) for f in glob.glob(os.path.join(ROOT, 'data', '*.json'))}
quests = D['quests']
regions = D['regions']['regions']

enemy_ids = ids(D['enemies']['enemies'])
boss_ids = ids(D['bosses']['bosses'])
elite_ids = ids(D['enemies']['elites']['fixed'])
npc_ids = ids(D['npcs']['npcs'])
note_ids = ids(D['notes']['notes'])
quest_ids = ids(quests['quests'])
recipe_ids = ids(D['recipes']['recipes'])
artifact_ids = ids(D['artifacts']['artifacts'])
legendary_ids = ids(D['legendaries']['items'])
achievement_ids = ids(D['achievements']['achievements'])
region_ids = {r['id'] for r in regions}
items = set()
for name, key in [('materials', 'items'), ('consumables', 'items'), ('accessories', 'items'),
                  ('legendaries', 'items'), ('artifacts', 'artifacts')]:
    items |= ids(D[name][key])
for content in D.values():
    if isinstance(content, dict):
        for key in ('quest_items', 'uniques'):
            items |= ids(content.get(key))
lanterns, areas, interactables, destroyables, puzzles, secrets = set(), set(), set(), set(), set(), set()
camps = set()
for r in regions:
    camps |= ids(r.get('camps', []))
    lanterns |= ids(r.get('lanterns', []))
    areas |= ids(r.get('areas', []))
    interactables |= ids(r.get('interactables', []))
    destroyables |= ids(r.get('destroyables', []))
    puzzles |= ids(r.get('puzzles', []))
    secrets |= ids(r.get('secrets', []))

code = {}
for f in glob.glob(os.path.join(ROOT, 'src', '**', '*.gd'), recursive=True):
    with open(f, encoding='utf-8') as fh:
        code[os.path.relpath(f, ROOT)] = fh.read()
all_code = '\n'.join(code.values())
all_data = '\n'.join(json.dumps(v, ensure_ascii=False) for k, v in D.items() if k != 'strings_pt_BR')

problems = []


def need(ok, msg):
    if not ok:
        problems.append(msg)


def quoted(s, text):
    return ('"%s"' % s) in text


def is_item(i):
    return i in items or (i.startswith('scroll_') and i[7:] in recipe_ids)


# ------------------------------------------------------------------ missões
for q in quests['quests']:
    qid = q['id']
    need(q.get('giver') is None or q['giver'] in npc_ids, '%s: quem dá a missão (%s)' % (qid, q.get('giver')))
    need(q.get('region') is None or q['region'] in region_ids, '%s: região %s' % (qid, q.get('region')))
    for rq in q.get('requires', []):
        need(rq in quest_ids, '%s: exige a missão %s' % (qid, rq))
    rw = q.get('rewards') or {}
    for it in rw.get('items', []):
        iid = it[0] if isinstance(it, list) else it
        need(is_item(iid), '%s: recompensa %s' % (qid, iid))
    for a in rw.get('artifacts', []):
        need(a in artifact_ids, '%s: artefato de recompensa %s' % (qid, a))
    for n in rw.get('notes', []):
        need(n in note_ids, '%s: nota de recompensa %s' % (qid, n))
    for si, st in enumerate(q['stages']):
        for o in st['objectives']:
            t = o['type']
            tag = '%s, etapa %d (%s)' % (qid, si + 1, t)
            need(quoted(t, all_code), '%s: tipo de objetivo sem tratamento no código' % tag)
            if t == 'kill':
                need(o['enemy'] in enemy_ids, '%s: inimigo %s' % (tag, o['enemy']))
            elif t == 'kill_boss':
                need(o['boss'] in boss_ids, '%s: chefe %s' % (tag, o['boss']))
            elif t == 'kill_elite':
                need(o['elite'] in elite_ids, '%s: elite %s' % (tag, o['elite']))
            elif t == 'collect':
                need(is_item(o['item']) or bool(o.get('prefix')) or quoted(o['item'], all_code), '%s: item %s' % (tag, o['item']))
            elif t in ('talk', 'escort'):
                need(o['npc'] in npc_ids, '%s: NPC %s' % (tag, o['npc']))
            elif t == 'light_lantern':
                need(o['lantern'] in lanterns, '%s: Lanterna %s' % (tag, o['lantern']))
            elif t == 'light_lanterns':
                need(o['region'] in region_ids, '%s: região %s' % (tag, o['region']))
            elif t == 'discover':
                need(o['location'] in areas or o['location'] in secrets or quoted(o['location'], all_code), '%s: local %s' % (tag, o['location']))
            elif t == 'reach':
                need(o['region'] in region_ids, '%s: região %s' % (tag, o['region']))
                need(quoted(o['spot'], all_code) or all_data.count('"%s"' % o['spot']) > 1, '%s: ponto %s' % (tag, o['spot']))
            elif t == 'interact':
                banner = o['target'].endswith('_banner') and o['target'][:-7] in camps
                need(banner or o['target'] in interactables or quoted(o['target'], all_code) or all_data.count('"%s"' % o['target']) > 1, '%s: alvo %s' % (tag, o['target']))
            elif t == 'clear_camp':
                need(o['camp'] in camps, '%s: acampamento %s' % (tag, o['camp']))
            elif t == 'destroy':
                need(o['target'] in destroyables or quoted(o['target'], all_code), '%s: alvo %s' % (tag, o['target']))
            elif t == 'puzzle':
                need(o['target'] in puzzles, '%s: enigma %s' % (tag, o['target']))
            elif t == 'notes':
                for n in o['notes']:
                    need(n in note_ids, '%s: nota %s' % (tag, n))

# ------------------------------------------------------------------ regiões
for r in regions:
    rid = r['id']
    for ex in r.get('exits', []):
        need(ex['to'] in region_ids, '%s: saída para %s' % (rid, ex['to']))
        dest = [x for x in regions if x['id'] == ex['to']]
        if dest:
            need(ex['spawn'] in dest[0].get('spawns', {}), '%s: ponto de chegada %s não existe em %s' % (rid, ex['spawn'], ex['to']))
    if 'boss' in r:
        need(r['boss']['id'] in boss_ids, '%s: chefe %s' % (rid, r['boss']['id']))
    for el in r.get('elites', []):
        need(el['id'] in elite_ids, '%s: elite %s' % (rid, el['id']))
    for n in r.get('notes', []):
        need(n[0] in note_ids, '%s: nota %s' % (rid, n[0]))
    for qi in r.get('quest_items', []):
        need(is_item(qi[0]), '%s: item de missão %s' % (rid, qi[0]))
    for se in r.get('special_enemies', []):
        need(se['enemy'] in enemy_ids, '%s: inimigo especial %s' % (rid, se['enemy']))
    for res in r.get('resources', []):
        need(is_item(res[0]), '%s: recurso %s' % (rid, res[0]))
    for s in r.get('secrets', []):
        rw = s.get('reward', {})
        if isinstance(rw, dict):
            if 'artifact' in rw:
                need(rw['artifact'] in artifact_ids, '%s: artefato do segredo %s' % (rid, rw['artifact']))
            for it in rw.get('items', []):
                need(is_item(it[0]), '%s: item do segredo %s' % (rid, it[0]))

# ------------------------------------------------------------------ mapa: borda, saídas e acampamentos
cfg_world = D['balance_config']['world']
HALF = D['regions']['size'] / 2.0
BAND = cfg_world['border']['band_m']
PLAY = HALF - BAND - 8.0           # Terrain.play_half()
BARRIER = HALF - BAND * 0.45       # Terrain.barrier_half()
chest_kinds = set(D['loot_tables']['chests'].keys())


def edge(p):
    return max(abs(p[0]), abs(p[1]))


def seg_dist(p, a, b):
    ax, az, bx, bz = a[0], a[1], b[0], b[1]
    dx, dz = bx - ax, bz - az
    ll = dx * dx + dz * dz
    t = 0.0 if ll == 0 else max(0.0, min(1.0, ((p[0] - ax) * dx + (p[1] - az) * dz) / ll))
    cx, cz = ax + dx * t, az + dz * t
    return ((p[0] - cx) ** 2 + (p[1] - cz) ** 2) ** 0.5


def dist(a, b):
    return ((a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2) ** 0.5


for r in regions:
    rid = r['id']
    exit_spawns = set()
    for ex in r.get('exits', []):
        need(edge(ex['pos']) < BARRIER - 4, '%s: saída para %s além da barreira da borda' % (rid, ex['to']))
        need(edge(ex['pos']) > PLAY, '%s: saída para %s longe da borda (deve ficar no vale da cordilheira)' % (rid, ex['to']))
    for other in regions:
        for ex in other.get('exits', []):
            if ex['to'] == rid:
                exit_spawns.add(ex['spawn'])
    for k, p in r.get('spawns', {}).items():
        lim = BARRIER - 8 if k in exit_spawns else PLAY
        need(edge(p) <= lim, '%s: ponto de chegada %s fora da área de jogo' % (rid, k))
    spots = []
    for key in ('lanterns', 'areas', 'secrets', 'interactables', 'elites', 'special_enemies'):
        for x in r.get(key, []):
            spots.append(('%s %s' % (key, x.get('id', x.get('enemy', '?'))), x['pos']))
    for key in ('notes', 'quest_items', 'echoes'):
        for x in r.get(key, []):
            spots.append(('%s %s' % (key, x[0]), x[1]))
    if 'field_bench' in r:
        fb = r['field_bench']
        spots.append(('field_bench', fb['pos'] if isinstance(fb, dict) else fb))
    for what, p in spots:
        need(edge(p) <= PLAY, '%s: %s em %s fica na cordilheira (fora da área de jogo)' % (rid, what, p))
    area_ids = {a['id'] for a in r.get('areas', [])}
    for c in r.get('camps', []):
        cid = c['id']
        need(cid in area_ids, '%s: acampamento %s sem área (é a área que inicia a missão)' % (rid, cid))
        need(edge(c['pos']) + c['r'] <= PLAY, '%s: acampamento %s encosta na cordilheira' % (rid, cid))
        for pair in c.get('enemies', []):
            need(pair[0] in enemy_ids, '%s: inimigo %s do acampamento %s' % (rid, pair[0], cid))
        need(c.get('leader', {}).get('enemy', 'goblin_raider') in enemy_ids, '%s: chefe do acampamento %s' % (rid, cid))
        need(c.get('chest', 'iron') in chest_kinds, '%s: baú %s do acampamento %s' % (rid, c.get('chest'), cid))
        for i, road in enumerate(r.get('roads', [])):
            d = min(seg_dist(c['pos'], road[j], road[j + 1]) for j in range(len(road) - 1))
            need(d > c['r'] + 6 or rid == 'the_rift', '%s: acampamento %s em cima da estrada %d' % (rid, cid, i))
        for ex in r.get('exits', []):
            need(dist(c['pos'], ex['pos']) > c['r'] + 40, '%s: acampamento %s perto da saída para %s' % (rid, cid, ex['to']))
        for a in r.get('areas', []):
            if a['id'] != cid:
                need(dist(c['pos'], a['pos']) > c['r'] + a.get('r', 10), '%s: acampamento %s em cima do local %s' % (rid, cid, a['id']))
        for l in r.get('lanterns', []):
            need(dist(c['pos'], l['pos']) > c['r'] + 25, '%s: acampamento %s perto da Lanterna %s' % (rid, cid, l['id']))
        if 'safe_zone' in r:
            sz = r['safe_zone']
            need(dist(c['pos'], sz['center']) > c['r'] + sz['r'] + 40, '%s: acampamento %s perto da vila' % (rid, cid))
        if r.get('islands'):
            need(any(dist(c['pos'], isl['pos']) + c['r'] <= isl['r'] for isl in r['islands']), '%s: acampamento %s fora das ilhas' % (rid, cid))

# ------------------------------------------------------------------ ids com prefixo conhecido
FAMILIES = [('sq_', quest_ids), ('q_', quest_ids), ('note_', note_ids), ('art_', artifact_ids),
            ('leg_', legendary_ids), ('ln_', lanterns), ('ach_', achievement_ids),
            ('qi_', {i for i in items if i.startswith('qi_')}), ('unique_', {i for i in items if i.startswith('unique_')})]
# partes de modelos, prefixos montados no código e chaves que não são ids
NOT_IDS = {'leg_l', 'leg_r', 'leg_fl', 'leg_fr', 'leg_bl', 'leg_br', 'unique_text'}
PREFIX_ONLY = {'leg_', 'qi_', 'unique_', 'qi_aldren_page'}
bad = {}


def check_id(v, where):
    if v in NOT_IDS or v in PREFIX_ONLY or not re.fullmatch(r'[a-z][a-z0-9_]*', v):
        return
    if v.startswith('scroll_r_'):
        if v[7:] not in recipe_ids:
            bad.setdefault(v, where)
        return
    for pre, known in FAMILIES:
        if v.startswith(pre):
            if v not in known:
                bad.setdefault(v, where)
            return


def walk(o, where):
    if isinstance(o, dict):
        for k, v in o.items():
            if k != 'id':
                walk(v, where)
    elif isinstance(o, list):
        for v in o:
            walk(v, where)
    elif isinstance(o, str):
        check_id(o, where)


for name, content in D.items():
    if name != 'strings_pt_BR':
        walk(content, 'data/%s.json' % name)
for path, text in code.items():
    for i, line in enumerate(text.splitlines(), 1):
        for m in re.finditer(r'"([a-z][a-z0-9_]+)"', line):
            check_id(m.group(1), '%s:%d' % (path, i))
for v, where in sorted(bad.items()):
    problems.append('id sem definição: %s (em %s)' % (v, where))

for p in problems:
    print('FALHOU', p)
print('DATA_DONE problemas=%d' % len(problems))
sys.exit(1 if problems else 0)
