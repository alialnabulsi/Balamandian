"""Build the reviewed outdoor preview graph in EPSG:32636."""
from collections import Counter, defaultdict
from itertools import combinations
import math

from shapely.geometry import LineString, Point, Polygon
from shapely.ops import unary_union
from shapely.strtree import STRtree

from register_cad import preview_point

REVISION = '2026-12-01-stage2-1'


def build_pedestrian(curation, buildings, site, destinations, dtm):
    nodes = {f'walk-{key}': Point(preview_point(pixel))
             for key, pixel in curation['nodes'].items()}
    roofs = unary_union([g for _, g in buildings])
    gardens = [(p, g) for p, g in site if p['id'] == 'uob-library-west-garden']
    trees = [(p, g) for p, g in site if p['kind'] == 'tree']
    stem_index = STRtree([g for _, g in trees])
    track = next(g for p, g in site if p['id'] == 'uob-athletics-track')
    barriers = [(dict(id=key, kind=kind, source=curation['source'], revision=REVISION),
                 LineString([preview_point(px) for px in vertices]))
                for key, kind, vertices in curation['barriers']]
    obstacles = unary_union([roofs, *(g for _, g in gardens),
                             *(g.buffer(.25) for _, g in barriers)])
    source = curation['source']
    review, issues, areas, edges = [], [], [], []

    def properties(identifier, *, record_source=source, **fields):
        return dict(id=identifier, revision=REVISION, source=record_source, **fields)

    def edge(row):
        start, end = ('walk-' + row[key] for key in ('from', 'to'))
        line = LineString([nodes[start], *map(preview_point, row.get('via', [])), nodes[end]])
        identifier = 'walk-' + row['id']
        if start == end or line.length < .25 or not line.is_simple:
            raise ValueError(f'Degenerate or looping trace on {identifier}')
        kind = row.get('type', 'path')
        evidence = row.get('verification', 'source_supported')
        p = properties(identifier, record_source=row.get('source', source), **{
            'from': start, 'to': end, 'type': kind, 'distance_m': round(line.length, 3),
            'bidirectional': row.get('bidirectional', True),
            'accessibility': row.get('accessibility', 'unknown'),
            'verification': evidence, 'restricted': evidence == 'uncertain',
            'surface': row.get('surface', 'paved'),
            'level': row.get('level', 0),
            'snap_radius_m': row.get('snap_radius_m', 0 if evidence == 'field_confirmed' else 2),
        })
        for key in ('review', 'source_note', 'mapped_road', 'walkable_area_id'):
            if key in row:
                p[key] = row[key]
        if evidence == 'uncertain':
            review.append((p, line))
            return
        blocked_length = line.intersection(obstacles).length
        if blocked_length > .08:
            issues.append((identifier, round(blocked_length, 2)))
            return
        near_stems = stem_index.query(line, predicate='dwithin', distance=.30)
        if len(near_stems):
            issues.append((identifier, [trees[k][0]['id'] for k in near_stems]))
            return
        if p['surface'] == 'rubber' and not track.buffer(.15).covers(line):
            issues.append((identifier, 'sports lane trace outside accepted surface'))
            return
        az, bz = (float(a[0]) for a in dtm.sample([(nodes[k].x, nodes[k].y) for k in (start, end)]))
        if all(math.isfinite(z) and z != dtm.nodata for z in (az, bz)):
            p.update(slope=round((bz - az) / line.length, 4), slope_source='Pix4D DTM endpoint secant')
        edges.append((p, line))

    for row in curation['paths']:
        edge(row)
    for row in curation['walkable_areas']:
        surface = Polygon([preview_point(px) for px in row['ring']])
        if not surface.is_valid:
            raise ValueError(f'Invalid plaza {row["id"]}')
        clear = surface.difference(obstacles.buffer(.15))
        evidence = row.get('verification', 'source_supported')
        area_source = row.get('source', source)
        areas.append((properties(row['id'], record_source=area_source, type='plaza',
                                 verification=evidence), clear))
        for a, b in combinations(row['ports'], 2):
            if clear.covers(LineString([nodes['walk-' + a], nodes['walk-' + b]])):
                matching = {k: row[k] for k in ('snap_radius_m', 'accessibility') if k in row}
                edge(dict(id=f'{row["id"]}-{a}-{b}', type='plaza', walkable_area_id=row['id'],
                          verification=evidence, source=area_source,
                          **matching, **{'from': a, 'to': b}))
    if issues:
        raise ValueError(f'Review obstacle or surface conflicts before publishing: {issues}')

    neighbors = defaultdict(set)
    for p, _ in edges:
        a, b = p['from'], p['to']
        neighbors[a].add(b)
        neighbors[b].add(a)
    for i, (a, line) in enumerate(edges):
        for b, other in edges[i + 1:]:
            if a['level'] != b['level'] or a['type'] == b['type'] == 'plaza':
                continue
            common = {a['from'], a['to']} & {b['from'], b['to']}
            intersection = line.intersection(other)
            for key in common:
                intersection = intersection.difference(nodes[key].buffer(.12))
            if not intersection.is_empty:
                raise ValueError(f'Unresolved same-level intersection: {a["id"]}, {b["id"]}')
    live_nodes = set(neighbors)
    result_nodes = [(properties(k, type='junction'), nodes[k]) for k in sorted(live_nodes)]
    entry_ids = defaultdict(list)
    places = {p['id']: p for p, _ in destinations}
    arrivals = []
    for key, place, node, label, kind, *optional in curation['arrivals']:
        metadata = optional[0] if optional else {}
        node = 'walk-' + node
        if node not in live_nodes:
            raise ValueError(f'Arrival {key} does not have a connected approach')
        p = properties('arrival-' + key, record_source=metadata.get('source', source),
                       destination_id=place, node_id=node, name=label, type=kind,
                       accessibility=metadata.get('accessibility', 'unknown'),
                       verification=metadata.get('verification', 'source_supported'))
        if 'restricted' in metadata:
            p['restricted'] = metadata['restricted']
        if places[place].get('building_id'):
            p['building_id'] = places[place]['building_id']
        arrivals.append((p, nodes[node]))
        entry_ids[place].append(p['id'])
    for place, ids in entry_ids.items():
        places[place]['entrance_ids'] = ids

    outstanding = [(properties(key, name=note, verification='uncertain'), nodes['walk-' + node])
                   for key, node, note in curation['survey_points']]
    for p, point in destinations:
        if p['id'] not in entry_ids:
            outstanding.append((properties('unresolved-' + p['id'], name=p['name'],
                                           verification='uncertain'), point))
    components = {}
    for start in sorted(live_nodes):
        if start in components:
            continue
        fringe = [start]
        while fringe:
            node = fringe.pop()
            if node in components:
                continue
            components[node] = start
            fringe.extend(neighbors[node] - components.keys())
    for p, _ in result_nodes:
        p['component'] = components[p['id']]
    for p, _ in edges:
        p['component'] = components[p['from']]
    for p, _ in arrivals:
        p['component'] = components[p['node_id']]
    counts = Counter(components.values())
    confirmed = [p for p, _ in arrivals if p['verification'] == 'field_confirmed'
                 and not p.get('restricted', False)]
    confirmed_places = {p['destination_id'] for p in confirmed}
    summary = {
        'revision': REVISION, 'nodes': len(result_nodes), 'edges': len(edges),
        'walkable_m': round(sum(g.length for _, g in edges), 1),
        'approaches': len(arrivals), 'verified_doors': sum(p['type'] == 'door' for p in confirmed),
        'excluded_review_links': len(review), 'components': dict(sorted(counts.items())),
        'preview_destinations': len(entry_ids), 'field_confirmed_destinations': len(confirmed_places),
        'type_counts': dict(Counter(p['type'] for p, _ in edges)),
        'destination_coverage': [
            dict(id=p['id'], name=p['name'], approaches=entry_ids[p['id']],
                 components=sorted({a['component'] for a, _ in arrivals
                                    if a['destination_id'] == p['id']}),
                 status='field_confirmed_approach' if p['id'] in confirmed_places else
                        'preview_only' if entry_ids[p['id']] else 'unresolved_approach')
            for p, _ in destinations
        ],
    }
    nearby_stems = sorted({int(i) for _, g in edges
                           for i in stem_index.query(g, predicate='dwithin', distance=4)})
    obstacle_records = [*gardens, *barriers, *(({**trees[i][0], 'kind': 'inferred_tree_stem'}, trees[i][1])
                                     for i in nearby_stems)]
    return {
        'pedestrian_nodes': result_nodes, 'pedestrian_edges': edges, 'entrances': arrivals,
        'pedestrian_walkable_areas': areas, 'pedestrian_review_links': review,
        'pedestrian_survey_points': outstanding, 'pedestrian_obstacles': obstacle_records,
    }, summary
