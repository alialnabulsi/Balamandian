"""Reconcile the campus sources and export the master and mobile vectors."""
import argparse
import csv
import hashlib
import json
from collections import Counter, defaultdict
from contextlib import ExitStack
from pathlib import Path

import numpy as np
import rasterio
from PIL import Image
from pyproj import Transformer
from shapely import coverage_is_valid, coverage_simplify, make_valid, orient_polygons, set_precision, simplify, transform
from shapely.geometry import LineString, Point, Polygon, box, mapping, shape
from shapely.ops import unary_union

from geopackage import write_package
from models import build_models
from pedestrian import REVISION as WALKING_REVISION, build_pedestrian
from register_cad import mapped, preview_point

REVISION = '2026-12-01-stage1-5'
SURVEY = 'UOB GIS Center Pix4D UNI 2025-01-21, UOB campus survey interpretation 2026-11-27'
CAD = 'Balamand Mass Plan 2020, registered to Pix4D UNI 2025-01-21'
HAND = 'Project-2026-11-17T03_44_31.412Z hand digitization, CAD and Pix4D comparison'
IMAGERY = 'Balamand Mass Plan 2020 and Esri/Vantor World Imagery 2024-01-02'
CONTACT = 'https://www.balamand.edu.lb/ContactUs/Pages/ContactUs.aspx'
LIBRARY = 'https://balamand.edu.lb/Library/AboutUs/Pages/OpeningHours.aspx'
ZAKHEM = 'https://www.balamand.edu.lb/CurrentStudents/StudentServices/Pages/EDI.aspx'
CRS = Transformer.from_crs(4326, 32636, always_xy=True)
OUT = Transformer.from_crs(32636, 4326, always_xy=True)

METADATA = {
    'schema_version': 1, 'id': 'uob-qalhat', 'revision': REVISION,
    'name': 'University of Balamand', 'center': [35.7836648, 34.3643747],
    'camera_bounds': [[35.774, 34.356], [35.794, 34.374]],
    'provisional_bounds': True, 'fixture': False, 'site_features': True,
    'source': '2020 Campus Mass Plan, Pix4D UNI 2025 and reconciled campus survey export',
    'source_url': CONTACT,
    'notes': 'Partial current-survey coverage. Site features are display geometry. No verified operational boundary or routing graph.',
}


def document(path):
    return json.loads(path.read_text(encoding='utf-8-sig'))


def sha256(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def polygon(geometry, minimum=1):
    geometry = make_valid(geometry, method='structure', keep_collapsed=False)
    if geometry.geom_type == 'Polygon':
        geometry = geometry if geometry.area >= minimum else Polygon()
    else:
        geometry = unary_union([g for g in geometry.geoms if g.geom_type == 'Polygon' and g.area >= minimum])
    return orient_polygons(set_precision(geometry, .025))


def projected(feature):
    return transform(shape(feature['geometry']), CRS.transform, interleaved=False)


def metrics(a, b):
    overlap = a.intersection(b).area
    return round(overlap / a.union(b).area, 3), round(overlap, 2)


def topology(geometry):
    parts = [geometry] if geometry.geom_type == 'Polygon' else geometry.geoms
    return len(parts), sum(len(part.interiors) for part in parts)


def regularize(geometry, radius, tolerance, joins):
    # Opening removes narrow protrusions and closing fills shallow recesses.
    # A curved envelope uses round joins while straight walls keep square corners.
    rounded = geometry.buffer(-radius, join_style=joins).buffer(radius, join_style=joins)
    rounded = rounded.buffer(radius, join_style=joins).buffer(-radius, join_style=joins)
    for candidate in (rounded, geometry):
        candidate = polygon(simplify(candidate, tolerance, preserve_topology=True), minimum=.5)
        if (not candidate.is_empty and topology(candidate) == topology(geometry)
                and candidate.intersection(geometry).area >= .94 * geometry.area
                and .94 <= candidate.area / geometry.area <= 1.06
                and candidate.boundary.hausdorff_distance(geometry.boundary) <= 2.8):
            return candidate
    return geometry


def straight_wall_cleanup(footprint, sections, tolerance, other_roofs):
    """Clean the reviewed angular roofs while retaining shared roof seams."""
    original = [g for _, g in sections]
    if len(original) == 1:
        candidate = [simplify(original[0], tolerance, preserve_topology=True)]
    else:
        if not coverage_is_valid(original):
            return footprint, sections
        candidate = coverage_simplify(original, tolerance)
        if not coverage_is_valid(candidate):
            return footprint, sections
    exterior = unary_union(candidate)
    for a, b in [(footprint, exterior), *zip(original, candidate)]:
        if (b.is_empty or not b.is_valid or topology(a) != topology(b)
                or a.symmetric_difference(b).area > .015 * a.area
                or a.boundary.hausdorff_distance(b.boundary) > .4):
            return footprint, sections
    if exterior.intersection(other_roofs).area >= .001:
        return footprint, sections
    return orient_polygons(exterior), [
        (p, orient_polygons(g)) for (p, _), g in zip(sections, candidate)
    ]


def clean_building_walls(boxes, sections, tolerances):
    roof_indices = defaultdict(list)
    for index, (attributes, _) in enumerate(sections):
        roof_indices[attributes['building_id']].append(index)
    for index, (attributes, footprint) in enumerate(boxes):
        identifier = attributes['building_id']
        tolerance = tolerances.get(identifier)
        if tolerance is None or attributes['render'] == 'preserve':
            continue
        indices = roof_indices[identifier]
        other_roofs = unary_union([g for k, (_, g) in enumerate(boxes) if k != index])
        footprint, roofs = straight_wall_cleanup(
            footprint, [sections[k] for k in indices], tolerance, other_roofs)
        boxes[index] = (attributes, footprint)
        for section_index, roof in zip(indices, roofs):
            sections[section_index] = roof


def paths_from_cad(data, registration):
    groups = {'walkway_cad': ['CHEMIN', 'CHE', 'CARRELAGE'], 'road_cad': ['RO', 'ROUTEO', 'ROAD', 'MAINROAD', 'RPRINC'],
              'wall_cad': ['WALL', 'BOUCLE'], 'parking_cad': ['PARKING', 'PARKINGLAYOUT'],
              'access_details_cad': ['A-UP', 'A-ST-LI', 'LIMIT_NEW1'], 'structures_cad': ['BATIMENT']}
    parts = defaultdict(list)
    for kind, layers in groups.items():
        for layer in layers:
            for row in data['layers'][layer]:
                if 'points' not in row:
                    continue
                geometry = LineString([mapped(registration['coefficients'], p) for p in row['points']])
                if geometry.is_valid and geometry.length >= .85:
                    parts[kind].append(({'id': f"cad-{row['handle']}", 'kind': kind, 'source': CAD,
                                         'layer': layer, 'status': 'plan_linework_unverified'}, geometry))
    return parts


def pick_points(geometry, spacing):
    x1, y1, x2, y2 = geometry.bounds
    return [(x, y) for x in np.arange(x1 + spacing / 2, x2, spacing)
            for y in np.arange(y1 + spacing / 2, y2, spacing) if geometry.contains(Point(x, y))]


def sample(raster, points):
    values = list(raster.sample(points, masked=True))
    return np.array([float(v[0]) if not np.ma.is_masked(v[0]) and v[0] > -1000 else np.nan for v in values])


def heights(raw, footprint, all_buildings, dsm, dtm):
    estimate = round(raw['height_above_ground_m'], 1)
    core = footprint.buffer(-1.25)
    ring = footprint.buffer(5).difference(all_buildings.buffer(1))
    roof_points = pick_points(core, 3) if not core.is_empty else []
    ground_points = pick_points(ring, 3) if not ring.is_empty else []
    roof = sample(dsm, roof_points)
    ground = sample(dtm, ground_points)
    valid_roof = roof[np.isfinite(roof)]
    valid_ground = ground[np.isfinite(ground)]
    coverage = len(valid_roof) / max(1, len(roof))
    if len(valid_ground) >= 6 and len(valid_roof) >= 8 and coverage >= .55:
        grade = float(np.median(valid_ground))
        height = float(np.quantile(valid_roof, .80) - grade)
        if 2 <= height <= 65:
            review = abs(height - estimate) >= 4
            return round(height, 1), 'pix4d_relative_estimate', round(coverage, 3), round(grade, 2), review
    return estimate, 'drawing_or_source_estimate', round(coverage, 3), None, False


def properties(identifier, source, **kwargs):
    return {'id': identifier, 'source': source, 'revision': REVISION, **kwargs}


def overlap_report(source_buildings, hand):
    report = []
    for f in hand['features']:
        g = polygon(projected(f))
        matches = sorted([(i, *metrics(g, s)) for i, s in source_buildings.items() if s.intersection(g).area > .5],
                         key=lambda row: -row[1])
        report.append({'name': f['properties']['name'], 'id': f['id'], 'matches': matches})
    return report


def vendor_decision(candidate, group, vendor, occupied, height, status):
    matches = vendor.get('matches', {}).get(str(candidate), [])
    if not vendor.get('requests') or any(row['status'] != 200 for row in vendor['requests']):
        return 'preserve', 'Mapbox comparison incomplete', None
    if not matches or sum(m['intersection_m2'] for m in matches) / group.area < .05:
        if candidate == 41:
            return 'preserve', 'Unnamed plan candidate needs independent visual review', None
        source = 'survey-aligned' if status == 'pix4d_relative_estimate' else 'plan-derived or survey-fringe'
        return 'create', f'No material Streets v8 overlap; {source} form', None
    best = matches[0]
    vendor_height = best['height_m']
    same_height = vendor_height is not None and abs(vendor_height - height) <= max(3, .27 * height)
    if best['iou'] >= .68 and same_height:
        return 'preserve', 'Streets v8 footprint and published height broadly agree', None
    mask = polygon(group.buffer(2).difference(occupied))
    if (len(matches) == 1 and best['iou'] >= .58 and best['vendor_in_buffer'] >= .97
            and status == 'pix4d_relative_estimate' and mask.area > group.area * 1.06):
        return 'replace', 'Survey height or shape differs; local mask covers the Streets v8 match', mask
    return 'preserve', 'Vendor overlap or height conflict needs Standard scene review', None


def classify(category_name):
    n = category_name.lower()
    if any(s in n for s in ('dormitor', 'housing', 'president house')):
        return 'Residence'
    if any(s in n for s in ('monastery', 'patriarch', 'english school', 'french school', 'h.b. offices')):
        return 'Nearby'
    if 'gymnasium' in n:
        return 'Sports'
    if any(s in n for s in ('infirmary', 'radio', 'museum')):
        return 'Facilities'
    return 'Academic'


def reviewed_masks(curation, published):
    result = {}
    for review in curation['reviewed_standard_masks']:
        members = review['buildings']
        group = unary_union([published[i] for i in members])
        extent = group.buffer(review['padding_m'])
        if 'extra_extent_utm36n' in review:
            extent = extent.union(box(*review['extra_extent_utm36n']))
        if 'extra_outline_utm36n' in review:
            extent = extent.union(Polygon(review['extra_outline_utm36n']))
        neighbors = unary_union([g for i, g in published.items() if i not in members])
        extent = polygon(extent.difference(neighbors))
        for i in members[:-1]:
            local = polygon(extent.intersection(published[i].buffer(.35)))
            result[i] = (review['reason'], local)
            extent = polygon(extent.difference(local))
        result[members[-1]] = (review['reason'], extent)
    return result


def building_layers(survey, curation, hand, vendor, dsm, dtm):
    source = {f['properties']['poly_id']: f for f in survey if f['properties']['layer'] == 'building'}
    raw = {i: projected(f) for i, f in source.items()}
    candidates = {i: polygon(g) for i, g in raw.items()}
    source_candidates = [(properties(f'candidate-{i}', SURVEY, **{k: v for k, v in f['properties'].items() if k != 'source'}, source_detail=f['properties'].get('source'), valid_input=raw[i].is_valid),
                          candidates[i]) for i, f in source.items()]
    published = {}
    reconciliation = {}
    occupied = Polygon()
    imagery_roofs = curation['imagery_roof_updates']
    # Measured geometry wins when tiny overlaps or adjoining facade traces touch.
    # Candidate 47 independently intersects the Humanities roof and is held in the master.
    priority = sorted((i for i in source if i != 47), key=lambda i: (
        {'measured': 0, 'high': 1, 'medium': 2, 'low': 3}[source[i]['properties']['confidence']], i))
    for i in priority:
        ring = imagery_roofs.get(str(i))
        g = polygon(transform(Polygon(ring), CRS.transform, interleaved=False)) if ring else candidates[i]
        used = polygon(simplify(g, .23, preserve_topology=True).difference(occupied), minimum=1.5)
        if used.is_empty or used.area < g.area * .65:
            raise ValueError(f'Excessive topology change for building {i}')
        reconciliation[i] = {'input_valid': raw[i].is_valid, 'candidate_m2': round(g.area, 2),
                             'published_m2': round(used.area, 2), 'overlap_removed_m2': round(g.intersection(occupied).area, 2)}
        published[i] = used
        occupied = unary_union([occupied, used])
    corrections = reviewed_masks(curation, published)
    boxes = []
    sections = []
    decisions = []
    destinations = []
    masks = []
    roofs = defaultdict(list)
    for f in survey:
        if f['properties']['layer'] == 'roof_level':
            roofs[f['properties']['poly_id']].append((f['properties'], polygon(projected(f))))
    official = {9: LIBRARY, 18: ZAKHEM}
    for i, g in sorted(published.items()):
        rawp = source[i]['properties']
        name, category, aliases = curation['names'].get(str(i), (rawp['name'], classify(rawp['name']), []))
        identifier = f'uob-survey-b{i:02d}'
        code = f"Plan {rawp['label']}" if rawp['label'] else f'Survey {i:02d}'
        if i == 43:
            code = 'Plan 26'
        if 30 <= i <= 40 and rawp['label'] == '34':
            name = 'English School campus cluster'
            category = 'Nearby'
        if rawp['label'] in {'19', '34'}:
            code += f' / Survey {i:02d}'
        h, confidence, coverage, grade, review = heights(rawp, g, occupied, dsm, dtm)
        source_text = SURVEY if coverage >= .15 else CAD + '; 2026 survey interpretation'
        status = 'image_checked' if coverage >= .55 else 'plan_derived'
        render, reason, mask = vendor_decision(i, g, vendor, occupied.difference(g), h, confidence)
        if str(i) in imagery_roofs:
            source_text, status = IMAGERY, 'visible_roof_2024'
        native_overlap = curation['reviewed_native_overlap'].get(str(i))
        if i in corrections:
            reason, mask = corrections[i]
            render = 'replace'
        elif i in curation['roof_not_confirmed']:
            render, reason, mask = 'preserve', 'Plan candidate has no corroborated roof', None
        elif str(i) in imagery_roofs or native_overlap is not None:
            render, reason, mask = 'preserve', 'Retained Standard roof checked against imagery', None
        cleanup = curation['architectural_cleanup'].get(str(i))
        footprint = g
        if cleanup is not None and render in ('create', 'replace'):
            candidate = regularize(g, *cleanup)
            other_roofs = unary_union([roof for k, roof in published.items() if k != i]
                                     + [roof for _, roof in boxes])
            candidate = polygon(candidate.difference(other_roofs), minimum=.5)
            if (topology(candidate) == topology(g) and candidate.intersection(g).area >= .94 * g.area
                    and candidate.intersection(other_roofs).area < .001):
                footprint = candidate
        base = properties(identifier, source_text, building_id=identifier, name=name, code=code, category=category,
                          height=h, base_height=0, render=render, height_status=confidence, verification=status,
                          **({'standard_min_cover': native_overlap} if native_overlap is not None else {}),
                          **({'geometry_detail': 'regularized_visual'} if not footprint.equals(g) else {}),
                          **({'ground_project_m': grade} if grade is not None else {}))
        boxes.append((base, footprint))
        add_roof_sections(sections, base, footprint, roofs[i], grade, cleanup)
        if mask is not None:
            masks.append((properties(identifier + '-clip', source_text, building_id=identifier, approved=True), mask))
        preview = properties(identifier + '-place', source_text, name=name, code=code, category=category,
                             aliases=list(dict.fromkeys(aliases)), building_id=identifier, entrance_ids=[],
                             verification=status, height_status=confidence, height_m=h)
        if i in official:
            preview['name_source'] = official[i]
            preview['description'] = {9: 'The main campus library and learning center.',
                                      18: 'Home of the Office of Student Affairs.'}[i]
        if i == 43:
            preview['description'] = 'Parking structure at the west side of campus.'
        if i == 16:
            preview['description'] = 'Computer and Electrical Engineering.'
        location = g.representative_point()
        destinations.append((preview, location if footprint.covers(location) else footprint.representative_point()))
        decisions.append(dict(number=i, id=identifier, name=name, decision=render, reason=reason,
                              height_m=h, height_status=confidence, source_height_m=rawp['height_above_ground_m'],
                              height_review=review, roof_sample_coverage=coverage, **reconciliation[i],
                              mapbox_matches=vendor.get('matches', {}).get(str(i), [])))
    decisions.append({'number': 47, 'id': 'uob-survey-b47', 'name': curation['names']['47'][0],
                      'decision': 'defer', 'reason': 'Large conflict with Humanities roof; do not create a duplicate'})
    return boxes, sections, masks, destinations, decisions, source_candidates, overlap_report(candidates, hand), list(published.values())


def add_roof_sections(sections, base, footprint, roofs, grade, cleanup):
    if grade is None:
        sections.append((base, footprint))
        return
    parts = []
    remaining = footprint
    for raw, geometry in sorted(roofs, key=lambda item: -item[0]['top_survey_m']):
        if geometry.is_empty:
            continue
        if cleanup is not None:
            geometry = regularize(geometry, *cleanup)
        area = polygon(remaining.intersection(simplify(geometry, .25, preserve_topology=True)), minimum=35)
        height = round(raw['top_survey_m'] - grade, 1)
        if area.is_empty or area.area < footprint.area * .055 or not .55 * base['height'] < height < 1.7 * base['height']:
            continue
        parts.append((height, area))
        remaining = polygon(remaining.difference(area), minimum=.5)
    if len(parts) < 2 or max(p[0] for p in parts) - min(p[0] for p in parts) < 1.2:
        sections.append((base, footprint))
        return
    for index, (height, area) in enumerate(parts, 1):
        sections.append(({**base, 'id': f"{base['id']}-roof-{index}", 'height': height,
                          'height_status': 'pix4d_roof_section_estimate'}, area))
    if not remaining.is_empty:
        sections.append((base, remaining))


def tree_layers(features, coverage, buildings, dsm, dtm):
    trees = [(f['properties'], projected(f), i) for i, f in enumerate(features) if f['properties']['layer'] == 'tree']
    dsm_heights = sample(dsm, [g.coords[0] for _, g, _ in trees])
    grounds = sample(dtm, [g.coords[0] for _, g, _ in trees])
    ordered = sorted(zip(trees, dsm_heights - grounds), key=lambda x: (x[0][0]['source'] != 'survey 2025', -x[0][0]['height_m']))
    grid = defaultdict(list)
    status = Counter()
    master, app = [], []
    structure = unary_union(buildings).buffer(.6)
    cell_size = .8
    for (raw, g, i), normalized in ordered:
        radius = raw['crown_radius_m']
        x, y = int(g.x // cell_size), int(g.y // cell_size)
        duplicate = any(g.distance(other) < cell_size for a in (-1, 0, 1) for b in (-1, 0, 1) for other in grid[x+a, y+b])
        if duplicate:
            reason = 'duplicate_within_0_8m'
        elif structure.covers(g):
            reason = 'conflicts_with_building'
        elif not .35 <= radius <= 22:
            reason = 'radius_outlier'
        elif raw['source'] != 'survey 2025' or not coverage.covers(g):
            reason = 'cad_only_or_fringe'
        elif not np.isfinite(normalized) or normalized < .8:
            reason = 'insufficient_canopy_elevation'
        else:
            reason = 'survey_canopy_candidate'
        if reason == 'survey_canopy_candidate':
            grid[x, y].append(g)
        p = properties(f'uob-tree-{i:04d}', SURVEY if raw['source'] == 'survey 2025' else CAD,
                       kind='tree', radius_m=round(radius, 2), verification=reason)
        status[reason] += 1
        master.append((p, g))
        if reason == 'survey_canopy_candidate':
            height = round(float(normalized), 2)
            rotation = round(i * 137.508 % 360, 1)
            app.append(({**p, 'height_m': height,
                         'model_scale': [radius, radius, min(height, 20)],
                         'model_rotation': [0, 0, rotation]}, g))
    return master, app, dict(status)


def ortho_features(curation, hand, buildings):
    result, places = [], []
    roofs = unary_union([g for _, g in buildings])
    infield = [preview_point(p) for p in curation['athletics_track_infield']]
    for identifier, kind, name, pixels, geom in curation['orthomosaic_features']:
        coordinates = [preview_point(p) for p in pixels]
        p = properties('uob-' + identifier, SURVEY, kind=kind, name=name, verification='visible_surface_2025')
        if geom == 'line':
            geometry = LineString(coordinates).simplify(.35)
        else:
            holes = [infield] if identifier == 'athletics-track' else []
            if holes:
                p['surface'] = 'running_track'
            area = Polygon(coordinates, holes)
            if identifier == 'green-field':
                area = area.intersection(Polygon(infield))
            geometry = polygon(area.difference(roofs)) if kind in ('greenspace', 'sports', 'stairs') else polygon(area)
        result.append((p, geometry))
        if kind in {'sports', 'parking'}:
            places.append((properties(p['id'] + '-place', SURVEY, name=name, code=p['id'].removeprefix('uob-').upper(),
                                      category={'sports': 'Sports', 'parking': 'Parking'}[kind], entrance_ids=[],
                                      verification=p['verification']), geometry.representative_point()))
    g = polygon(projected(next(f for f in hand['features'] if f['properties']['name'] == 'Main Gate')))
    gate = curation['main_gate_model']
    result.append((properties('uob-main-gate-shelter', SURVEY + '; UOB Sustainability 2023-2024 cover',
                              kind='landmark', model='main_gate', name='Main Gate Shelter',
                              model_rotation=[0, 0, gate['rotation_degrees']],
                              verification='photo_corroborated_approximation'),
                   Point(preview_point(gate['preview_point']))))
    west = curation['west_gate']
    west_location = Point(CRS.transform(*west['location']))
    west_source = f"Esri/Vantor World Imagery 2024-01-02 and OpenStreetMap node {west['osm_node']}"
    result.append((properties('uob-west-access-gate', west_source, kind='access_point',
                              name='West Access Gate', verification='position_approximate'), west_location))
    places.append((properties('uob-west-access-gate-place', west_source, name='West Access Gate',
                              code='WEST-GATE', category='Gates', aliases=['West Gate'], entrance_ids=[],
                              verification='position_approximate',
                              description='Barrier visible in 2024 imagery. Access and operation are unverified.'),
                   west_location))
    result.append((properties('uob-main-gate', HAND, kind='gate', name='Main Gate', verification='position_approximate'), g))
    places.append((properties('uob-main-gate-place', HAND, name='Main Gate', code='Plan 27', category='Gates',
                              aliases=['University Gate', 'Main Entrance'], entrance_ids=[], verification='position_approximate',
                              description='The main campus gate. The marker identifies the gate area.'), g.representative_point()))
    return result, places


def write_vectors(path, records):
    def round_coords(value):
        if isinstance(value, (list, tuple)):
            return [round_coords(x) for x in value]
        return round(value, 7)
    features = []
    identifiers = set()
    for attributes, geometry in records:
        assert geometry.is_valid and not geometry.is_empty
        identifier = attributes['id']
        assert identifier not in identifiers, identifier
        identifiers.add(identifier)
        geographic = mapping(transform(geometry, OUT.transform, interleaved=False))
        geographic['coordinates'] = round_coords(geographic['coordinates'])
        assert shape(geographic).is_valid, identifier
        if attributes.get('kind') == 'tree':
            attributes = {**attributes, 'source': 'Pix4D UNI 2025'}
        features.append({'type': 'Feature', 'properties': attributes, 'geometry': geographic})
    document = {'type': 'FeatureCollection', 'features': features}
    text = json.dumps(document, ensure_ascii=False, separators=(',', ':')) if features else json.dumps(document, indent=2)
    path.write_bytes((text + '\n').encode('utf-8'))


def execute(args):
    curation = document(Path(__file__).with_name('curation.json'))
    survey, hand, cad, registration = map(document, (args.survey, args.hand, args.cad, args.registration))
    vendor = document(args.mapbox) if args.mapbox else {}
    features = survey['features']
    coverage = polygon(projected(next(f for f in features if f['properties']['layer'] == 'survey_area')))
    source = args.pix4d
    with ExitStack() as stack:
        dsm, dtm, surface = [stack.enter_context(rasterio.open(source / filename)) for filename in (
            '3_dsm_ortho/1_dsm/UNI_dsm.tif', '3_dsm_ortho/extras/dtm/UNI_dtm.tif',
            'temp/dtm/dsm/UNI_dsm_downsampled.tif')]
        assert all(r.crs.to_epsg() == 32636 for r in (dsm, dtm, surface))
        boxes, sections, masks, places, decisions, candidates, duplicate_matches, tree_screen = building_layers(features, curation, hand, vendor, dsm, dtm)
        trees, mobile_trees, tree_status = tree_layers(features, coverage, tree_screen, surface, dtm)
    site, facility_places = ortho_features(curation, hand, boxes)
    clean_building_walls(boxes, sections, curation['straight_wall_tolerances_m'])
    places.extend(facility_places)
    places.insert(0, (properties('uob-campus', CONTACT, name='University of Balamand', code='UOB', category='Campus',
                               aliases=['Balamand', 'Qalhat', 'Al Koura', 'Main campus'], entrance_ids=[],
                               verification='official_reference'), Point(CRS.transform(35.7836648, 34.3643747))))
    assert all(a.intersection(b).area < .001 for i, (_, a) in enumerate(boxes) for _, b in boxes[i+1:])
    for p, trace in site:
        if p['kind'] in ('road', 'walkway'):
            assert not any(trace.intersection(roof).length > .8 for _, roof in boxes), p['id']
    layers = {'buildings': boxes, 'building_sections': sections, 'replacement_areas': masks, 'destinations': places,
              'site_features': site, 'trees': trees, 'survey_building_candidates': candidates,
              'survey_coverage': [(properties('uob-pix4d-coverage', SURVEY, kind='survey_coverage'), coverage)]}
    layers.update(paths_from_cad(cad, registration))
    layers['other_survey_roof_candidates'] = [
        (properties(f'roof-{i}', SURVEY, **{k: v for k, v in f['properties'].items() if k != 'source'}), polygon(projected(f), minimum=.2))
        for i, f in enumerate(features) if f['properties']['layer'] in ('roof_level', 'tower')
    ]
    layers['other_survey_roof_candidates'] = [(p, g) for p, g in layers['other_survey_roof_candidates'] if not g.is_empty]
    routing = {'entrances': [], 'pedestrian_nodes': [], 'pedestrian_edges': []}
    metadata = METADATA
    walking_summary = None
    if args.pedestrian:
        with rasterio.open(source / '3_dsm_ortho/extras/dtm/UNI_dtm.tif') as dtm:
            walking_layers, walking_summary = build_pedestrian(
                document(args.pedestrian), boxes, site + mobile_trees, places, dtm)
        layers.update(walking_layers)
        routing = {name: walking_layers[name] for name in routing}
        metadata = {**METADATA, 'revision': WALKING_REVISION, 'notes':
                    'Source-supported outdoor route previews. Access and entrances require field verification.'}
    summary = {'revision': metadata['revision'], 'survey_source_sha256': sha256(args.survey),
               'hand_source_sha256': sha256(args.hand),
               'cad_registration': registration, 'survey_coverage_m2': round(coverage.area, 1),
               'survey_buildings': len(candidates), 'buildings': len(boxes), 'sections': len(sections), 'destinations': len(places),
               'render_decisions': dict(Counter(p['decision'] for p in decisions)), 'site_features': dict(Counter(p['kind'] for p, _ in site)),
               'tree_status': tree_status, 'master_layers': {name: len(rows) for name, rows in layers.items()},
               'unresolved': curation['unresolved'], 'hand_matches': duplicate_matches,
               'rights': 'Attribution: University of Balamand GIS Center; Ali Ahmad Al Nabulsi and Mohammad Hani Abou Naasse. Confirm reuse rights before external distribution.'}
    if walking_summary is not None:
        summary['base_map_revision'] = REVISION
        summary['pedestrian_network'] = {key: value for key, value in walking_summary.items()
                                         if key != 'destination_coverage'}
    args.output.mkdir(parents=True, exist_ok=True)
    args.assets.mkdir(parents=True, exist_ok=True)
    build_models(args.assets)
    write_package(args.output / 'uob-campus-stage1.gpkg', layers, summary)
    (args.output / 'geographic-validation.json').write_text(json.dumps(summary, indent=2, ensure_ascii=False), encoding='utf-8')
    if walking_summary is not None:
        (args.output / 'pedestrian-coverage.json').write_text(
            json.dumps(walking_summary, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
    (args.output / 'building-decisions.json').write_text(json.dumps(decisions, indent=2, ensure_ascii=False), encoding='utf-8')
    with (args.output / 'building-decisions.csv').open('w', encoding='utf-8-sig', newline='') as file:
        columns = ['number', 'id', 'name', 'decision', 'reason', 'height_m', 'height_status', 'source_height_m',
                   'input_valid', 'candidate_m2', 'published_m2', 'overlap_removed_m2', 'roof_sample_coverage', 'height_review']
        writer = csv.DictWriter(file, columns, extrasaction='ignore')
        writer.writeheader()
        writer.writerows(decisions)
    for key, records in {'buildings': sections, 'destinations': places, 'replacement_areas': masks,
                         'site_features': site + mobile_trees, 'boundary': [], **routing}.items():
        write_vectors(args.assets / f'{key}.geojson', records)
    (args.assets / 'campus.json').write_text(json.dumps(metadata, indent=2) + '\n', encoding='utf-8')
    print(json.dumps({k: summary[k] for k in ('buildings', 'sections', 'destinations', 'render_decisions', 'site_features', 'tree_status')}, indent=2))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    for flag in ('survey', 'hand', 'cad', 'registration', 'pix4d', 'assets', 'output'):
        parser.add_argument('--' + flag, required=True, type=Path)
    parser.add_argument('--mapbox', type=Path)
    parser.add_argument('--pedestrian', type=Path, help='Reviewed pedestrian curation JSON')
    execute(parser.parse_args())
