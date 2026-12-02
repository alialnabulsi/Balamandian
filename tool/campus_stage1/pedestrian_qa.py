"""Generate the outdoor network evidence from the projected campus master."""
import argparse
from collections import defaultdict
from contextlib import closing
import csv
import heapq
import json
from pathlib import Path
import sqlite3

from PIL import Image, ImageDraw, ImageFont
from shapely import from_wkb
from shapely.ops import unary_union
from shapely.strtree import STRtree

from register_cad import PREVIEW_LEFT, PREVIEW_TOP, PREVIEW_PIXEL_METRES


def records(db, name):
    return [(json.loads(a), from_wkb(g[8:])) for a, g in
            db.execute(f'SELECT attributes, geom FROM "{name}" ORDER BY fid')]


def shortest(edges, start, end, *, blocked=(), stairs=True):
    adjacent = defaultdict(list)
    for p, g in edges:
        if p.get('restricted') or p['id'] in blocked or (not stairs and p['type'] == 'stairs'):
            continue
        adjacent[p['from']].append((p['to'], p['id'], g.length))
        if p['bidirectional']:
            adjacent[p['to']].append((p['from'], p['id'], g.length))
    heap = [(0., start, ())]
    seen = set()
    while heap:
        distance, node, steps = heapq.heappop(heap)
        if node in seen:
            continue
        if node == end:
            return {'metres': round(distance, 2), 'edges': steps}
        seen.add(node)
        for next_node, edge_id, length in adjacent[node]:
            if next_node not in seen:
                heapq.heappush(heap, (distance + length, next_node, steps + (edge_id,)))
    return None


def assess(db, target):
    nodes = {p['id']: g for p, g in records(db, 'pedestrian_nodes')}
    edges = records(db, 'pedestrian_edges')
    arrivals = records(db, 'entrances')
    approaches = {p['id']: p for p, _ in arrivals}
    roofs = unary_union([g for _, g in records(db, 'buildings')])
    obstacles = records(db, 'pedestrian_obstacles')
    gardens = unary_union([g for p, g in obstacles if p['kind'] == 'greenspace'])
    grade_breaks = [g for p, g in obstacles if p['kind'] == 'grade_break']
    stems = [g for p, g in obstacles if p['kind'] == 'inferred_tree_stem']
    road_lines = [(p['id'], g) for p, g in records(db, 'site_features') if p['kind'] == 'road']
    cad_walls = records(db, 'wall_cad')
    wall_index = STRtree([g for _, g in cad_walls])
    assert db.execute('PRAGMA integrity_check').fetchone() == ('ok',)
    assert db.execute('PRAGMA foreign_key_check').fetchall() == []
    assert len({g.normalize().wkb for _, g in edges}) == len(edges)
    endpoints = set()
    crossings, shared_contacts, wall_hits = [], [], []
    max_building_overlap = 0.0
    for p, g in edges:
        a, b = nodes[p['from']], nodes[p['to']]
        assert a.equals_exact(g.boundary.geoms[0], .001)
        assert b.equals_exact(g.boundary.geoms[1], .001)
        endpoints.update((p['from'], p['to']))
        assert g.is_valid and g.is_simple and g.length > 0.25
        overlap = g.intersection(roofs).length
        max_building_overlap = max(max_building_overlap, overlap)
        assert overlap <= .08 and g.intersection(gardens).length <= .08
        assert all(g.distance(grade_break) > .25 for grade_break in grade_breaks)
        assert all(g.distance(stem) > .30 for stem in stems)
        for id, road in road_lines:
            if not g.intersects(road):
                continue
            if p['type'] == 'shared_road' and p.get('mapped_road') == id:
                shared_contacts.append((p['id'], id))
            elif g.crosses(road):
                crossings.append((p['id'], id))
        wall_hits.extend((p['id'], cad_walls[int(i)][0]['id'])
                         for i in wall_index.query(g, predicate='crosses'))
    assert endpoints == set(nodes)
    assert not crossings
    assert all(nodes[p['node_id']].equals(g) for p, g in arrivals)
    assert all(p['verification'] != 'uncertain' for p, _ in edges)
    for p, _ in records(db, 'pedestrian_review_links'):
        assert p['restricted'] and p['verification'] == 'uncertain'

    routes = {}
    for key, start, end in [
        ('gate_to_library', 'main-gate-inner', 'library-promenade'),
        ('gate_to_engineering', 'main-gate-inner', 'engineering-west'),
        ('engineering_to_administration', 'engineering-west', 'administration-east'),
        ('library_to_zakhem', 'library-promenade', 'zakhem-east'),
        ('gate_to_administration', 'main-gate-inner', 'administration-east'),
        ('gate_to_track', 'main-gate-inner', 'track-north'),
        ('garage_to_gate', 'garage-apron', 'main-gate-inner'),
        ('track_to_engineering_landing', 'track-north', 'engineering-upper'),
        ('track_lanes_short', 'track-north', 'track-south'),
    ]:
        a, b = (approaches['arrival-' + k]['node_id'] for k in (start, end))
        routes[key] = {
            'normal': shortest(edges, a, b),
            'avoid_mapped_stairs': shortest(edges, a, b, stairs=False),
        }
    routes['track_lanes_alternative'] = shortest(
        edges, approaches['arrival-track-north']['node_id'],
        approaches['arrival-track-south']['node_id'], blocked=['walk-track-lanes-west'])
    assert routes['gate_to_track']['normal'] is None and routes['garage_to_gate']['normal'] is None
    assert routes['track_to_engineering_landing']['avoid_mapped_stairs'] is None
    assert routes['track_lanes_alternative']['metres'] > routes['track_lanes_short']['normal']['metres']

    destinations = records(db, 'destinations')
    confirmed_edges = [(p, g) for p, g in edges
                       if p['verification'] == 'field_confirmed' and not p['restricted']]

    def connected(starts, ends, *, live=False):
        for a in starts:
            for b in ends:
                if a['component'] != b['component']:
                    continue
                if any(p.get('restricted') or p['verification'] == 'uncertain' for p in (a, b)):
                    continue
                if live and any(p['verification'] != 'field_confirmed' for p in (a, b)):
                    continue
                path = shortest(confirmed_edges if live else edges, a['node_id'], b['node_id'])
                if path is not None:
                    yield path['metres']

    approaches_by_destination = {p['id']: [approaches[k] for k in p['entrance_ids']]
                                 for p, _ in destinations}
    fields = ['id', 'name', 'approaches', 'components', 'main_gate_preview_m', 'live']
    with (target / 'destination-routing-coverage.csv').open('w', encoding='utf-8-sig', newline='') as stream:
        table = csv.DictWriter(stream, fields)
        table.writeheader()
        gate = approaches['arrival-main-gate-inner']['node_id']
        for p, _ in destinations:
            linked = approaches_by_destination[p['id']]
            paths = [r['metres'] for a in linked if (r := shortest(edges, gate, a['node_id'])) is not None]
            live = min(connected([approaches['arrival-main-gate-inner']], linked, live=True), default=None)
            table.writerow(dict(id=p['id'], name=p['name'], live='unavailable' if live is None else live,
                                approaches=' | '.join(a['name'] for a in linked),
                                components=' | '.join(sorted({a['component'] for a in linked})),
                                main_gate_preview_m=min(paths, default=None)))

    def write_matrix(filename, label, *, live=False):
        pairs = 0
        with (target / filename).open('w', encoding='utf-8-sig', newline='') as stream:
            table = csv.writer(stream)
            table.writerow([label, *approaches_by_destination])
            for origin, starts in approaches_by_destination.items():
                row = [origin]
                for destination, ends in approaches_by_destination.items():
                    distance = min(connected(starts, ends, live=live), default=None)
                    row.append('unavailable' if distance is None else distance)
                    if distance is not None and origin != destination:
                        pairs += 1
                table.writerow(row)
        return pairs

    pairs = write_matrix('destination-reachability-matrix.csv',
                         'from_id / to_id (source-supported preview metres)')
    live_pairs = write_matrix('destination-live-matrix.csv',
                              'from_id / to_id (field-confirmed metres)', live=True)
    result = dict(nodes=len(nodes), edges=len(edges), approaches=len(arrivals),
                  max_building_overlap_m=max_building_overlap,
                  explicit_road_centerline_crossings=crossings,
                  reviewed_shared_road_contacts=shared_contacts,
                  ordered_preview_pairs=pairs, ordered_live_pairs=live_pairs,
                  nearby_inferred_stems_screened=len(stems), cad_wall_review_hits=wall_hits,
                  routes=routes)
    (target / 'network-qa.json').write_text(json.dumps(result, indent=2) + '\n', encoding='utf-8')
    return routes


def render(db, ortho, target, routes):
    scale = 2
    base = Image.open(ortho).convert('RGB')
    w, h = base.width * scale, base.height * scale
    margin = 745
    canvas = Image.new('RGB', (w + margin, h), '#151e26')
    canvas.paste(base.resize((w, h), Image.Resampling.LANCZOS), (0, 0))
    overlay = Image.new('RGBA', canvas.size)
    draw = ImageDraw.Draw(overlay)
    title, heading, body, small = (ImageFont.load_default(size=size)
                                   for size in (51, 37, 31, 24))

    def pixel(point):
        x, y = point
        return ((x - PREVIEW_LEFT) / PREVIEW_PIXEL_METRES * scale,
                (PREVIEW_TOP - y) / PREVIEW_PIXEL_METRES * scale)

    def line(coords, color, width):
        draw.line([pixel(p) for p in coords], fill=color, width=width, joint='curve')

    def mark(g, radius, color, outline=None):
        x, y = pixel((g.x, g.y))
        draw.ellipse((x-radius, y-radius, x+radius, y+radius), fill=color,
                     outline=outline, width=2)

    for p, geometry in records(db, 'buildings'):
        for roof in getattr(geometry, 'geoms', [geometry]):
            pts = [pixel(p) for p in roof.exterior.coords]
            draw.polygon(pts, fill=(181, 111, 223, 43), outline=(207, 137, 235, 210), width=2)
    for _, g in records(db, 'wall_cad'):
        line(g.coords, (233, 181, 119, 86), 1)
    for _, g in records(db, 'pedestrian_walkable_areas'):
        for area in getattr(g, 'geoms', [g]):
            draw.polygon([pixel(p) for p in area.exterior.coords], (111, 242, 191, 72),
                         outline='#80f0ba', width=3)
    for p, g in records(db, 'pedestrian_obstacles'):
        if p['kind'] == 'inferred_tree_stem':
            mark(g, 3, '#dca4f7')
        elif p['kind'] == 'grade_break':
            line(g.coords, '#ff8a63', 9)
        else:
            draw.polygon([pixel(p) for p in g.exterior.coords], (181, 111, 223, 95),
                         outline='#dca4f7', width=2)
    colors = dict(zip(sorted({p['component'] for p, _ in records(db, 'pedestrian_nodes')}),
                      ['#62d2ff', '#7df4bb', '#d5a6ff', '#ffce78']))
    for p, g in records(db, 'pedestrian_edges'):
        line(g.coords, '#18212a', 10)
        line(g.coords, colors[p['component']], 5)
    for p, g in records(db, 'pedestrian_review_links'):
        for start in range(0, int(g.length) + 1, 4):
            a, b = (g.interpolate(start + offset) for offset in (0, 2))
            line([(a.x, a.y), (b.x, b.y)], '#ff8a63', 5)
    for p, g in records(db, 'pedestrian_nodes'):
        mark(g, 6, colors[p['component']], '#172632')

    lane_edges = {p['id']: g for p, g in records(db, 'pedestrian_edges')}
    for route, color in [(routes['track_lanes_short']['normal'], '#ffffff'),
                         (routes['track_lanes_alternative'], '#fa90c2')]:
        for key in route['edges']:
            g = lane_edges[key]
            for distance in range(3, int(g.length), 5):
                mark(g.interpolate(distance), 3.5, color, '#15202a')
    for index, (p, g) in enumerate(records(db, 'entrances'), 1):
        mark(g, 8, '#dfffef', '#16333a')
        x, y = pixel((g.x, g.y))
        draw.text((x + 10, y - 17), str(index), fill='white', font=small,
                  stroke_fill='#131d24', stroke_width=3)
    for p, g in records(db, 'pedestrian_survey_points'):
        mark(g, 5, '#ffa370', '#34190d')

    canvas = Image.alpha_composite(canvas.convert('RGBA'), overlay).convert('RGB')
    draw = ImageDraw.Draw(canvas)
    x, y = w + 35, 35
    draw.text((x, y), 'Outdoor walking network', font=title, fill='#ffffff')
    draw.text((x, y+69), 'University of Balamand  /  Outdoor route previews', font=body, fill='#a9c7d5')
    y += 132
    legend = list(zip(colors.values(), ['Upper academic core', 'Lower track and east apron',
                                        'West garage and bays', 'Southwest parking']))
    legend += [('#80f0ba', 'Mapped open plaza'), ('#ff8a63', 'Held link, grade break or survey point'),
               ('#dca4f7', 'Roof, garden or inferred tree stem'), ('#e9b577', 'Registered CAD wall candidates'),
               ('#ffffff', 'Short track route'), ('#fa90c2', 'Alternative track route')]
    for color, label in legend:
        draw.line((x, y+17, x+49, y+17), fill=color, width=6)
        draw.text((x+62, y), label, font=body, fill='#eef6f9')
        y += 52
    y += 26
    draw.text((x, y), 'Outdoor approaches', font=heading, fill='white')
    y += 61
    for index, (p, _) in enumerate(records(db, 'entrances'), 1):
        draw.text((x, y), f'{index:02d}  {p["name"]}', font=small, fill='#ebf7f3')
        y += 43
    y += 30
    for line_text in (
        'Imagery and terrain  •  UOB GIS Center',
        'Photogrammetry  •  Ali Ahmad Al Nabulsi',
        'and Mohammad Hani Abou Naasse',
        'Ortho capture  •  21 January 2025',
        'Projected geometry  •  EPSG:32636',
        'Access and doors require field verification.',
    ):
        draw.text((x, y), line_text, font=small, fill='#a9c7d5')
        y += 37
    if y > h:
        raise ValueError('QA legend exceeds image height')
    canvas.save(target / 'campus-pedestrian-network.png')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('master', type=Path)
    parser.add_argument('orthomosaic_preview', type=Path)
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    with closing(sqlite3.connect(f'{args.master.resolve().as_uri()}?mode=ro', uri=True)) as db:
        routes = assess(db, args.output)
        render(db, args.orthomosaic_preview, args.output, routes)
