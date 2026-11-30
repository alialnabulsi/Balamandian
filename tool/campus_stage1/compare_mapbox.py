"""Compare local footprints to current Mapbox Streets v8 building tiles.

Only the derived matchup metrics are written. The public token and tile contents
stay in memory. Streets v8 is a corroborating snapshot, not the Standard scene.
"""
import argparse
import gzip
import json
from math import asinh, atan, degrees, pi, radians, sinh, tan
from pathlib import Path
from urllib.error import HTTPError, URLError
from urllib.parse import urlencode
from urllib.request import urlopen

import mapbox_vector_tile
from pyproj import Transformer
from shapely import make_valid, transform
from shapely.geometry import shape
from shapely.ops import unary_union


ZOOM = 16
SCALE = 2 ** ZOOM
PROJECT = Transformer.from_crs(4326, 32636, always_xy=True).transform


def tile(lon, lat):
    return int((lon + 180) / 360 * SCALE), int((1 - asinh(tan(radians(lat))) / pi) / 2 * SCALE)


def read_tiles(token, bounds):
    xmin, ymin = tile(bounds[0], bounds[3]); xmax, ymax = tile(bounds[2], bounds[1])
    groups = {}
    attempts = []
    for x in range(xmin, xmax + 1):
        for y in range(ymin, ymax + 1):
            url = f'https://api.mapbox.com/v4/mapbox.mapbox-streets-v8/{ZOOM}/{x}/{y}.mvt'
            try:
                with urlopen(url + '?' + urlencode({'access_token': token}), timeout=12) as req:
                    payload = req.read()
                    if payload.startswith(bytes([31, 139])):
                        payload = gzip.decompress(payload)
                    tile_data = mapbox_vector_tile.decode(payload, default_options={'y_coord_down': True})
            except HTTPError as error:
                attempts.append(dict(x=x, y=y, status=error.code))
                continue
            except (URLError, TimeoutError):
                attempts.append(dict(x=x, y=y, status='network error'))
                continue
            layer = tile_data.get('building', {})
            attempts.append(dict(x=x, y=y, status=200, buildings=len(layer.get('features', []))))
            extent = layer.get('extent', 4096)

            def geographic(coordinates):
                import numpy as np
                u, v = coordinates.T / extent
                lon = (x + u) / SCALE * 360 - 180
                lat = np.degrees(np.arctan(np.sinh(pi * (1 - 2 * (y + v) / SCALE))))
                return np.column_stack(PROJECT(lon, lat))

            for value in layer.get('features', []):
                geometry = make_valid(transform(shape(value['geometry']), geographic))
                if geometry.area <= 0:
                    continue
                identifier = value['id'] or (x, y, len(groups))
                groups.setdefault(identifier, (value['properties'], []))[1].append(geometry)
    return [(p, unary_union(geoms)) for p, geoms in groups.values()], attempts


def compare(source, token):
    buildings = [(str(f['properties']['poly_id']), make_valid(shape(f['geometry'])))
                 for f in source['features'] if f['properties']['layer'] == 'building']
    bounds = unary_union([g for _, g in buildings]).bounds
    vendor, attempts = read_tiles(token, (bounds[0] - .0002, bounds[1] - .0002,
                                          bounds[2] + .0002, bounds[3] + .0002))
    comparisons = {}
    for identifier, geographic in buildings:
        g = transform(geographic, PROJECT, interleaved=False)
        match = []
        for attributes, other in vendor:
            overlap = g.intersection(other).area
            if overlap > 1:
                match.append(dict(iou=round(overlap / g.union(other).area, 3),
                                  intersection_m2=round(overlap, 1),
                                  vendor_in_buffer=round(other.intersection(g.buffer(2)).area / other.area, 3),
                                  height_m=attributes.get('height'), vendor_area_m2=round(other.area, 1)))
        comparisons[identifier] = sorted(match, key=lambda m: -m['iou'])[:5]
    return {'tileset': 'mapbox.mapbox-streets-v8 building layer', 'zoom': ZOOM,
            'capture_date': '2026-11-30', 'requests': attempts, 'matches': comparisons}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('survey', type=Path)
    parser.add_argument('defines', type=Path)
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    token = json.loads(args.defines.read_text(encoding='utf-8-sig'))['MAPBOX_ACCESS_TOKEN']
    if not token.startswith('pk.'):
        raise SystemExit('A public Mapbox token is required.')
    result = compare(json.loads(args.survey.read_text(encoding='utf-8-sig')), token)
    args.output.write_text(json.dumps(result, indent=2), encoding='utf-8')
    print('Tile checks:', result['requests'])
