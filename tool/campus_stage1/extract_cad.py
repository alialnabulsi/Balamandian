"""Extract selected model-space DXF linework and annotations without editing the drawing."""
import argparse
import json
from collections import defaultdict
from pathlib import Path

import ezdxf
from ezdxf.path import make_path

LAYERS = {
    '0', 'BATIMENT', 'BATIMENTNEW', 'LIMIT_NEW1', 'BOUCLE', 'RO', 'ROUTEO',
    'ROAD', 'MAINROAD', 'NEW ROAD', 'P_ROAD', 'RPRINC', 'CHE', 'CHEMIN',
    'PARKING', 'PARKINGLAYOUT', 'A-TREE-AXE', 'A-UP', 'A-ST-LI', 'WALL',
    'AMENAOLD', 'AMENAGEMENT', 'CARRELAGE', 'LINE', 'POINTN', 'NORTH',
    'PIERRE', 'BORDURE', 'POINTNN', 'PR', 'PR1', 'PROJECTION', 'DP',
}


def extract(source):
    drawing = ezdxf.readfile(source)
    layers = defaultdict(list)
    for entity in drawing.modelspace():
        layer = entity.dxf.layer.upper()
        kind = entity.dxftype()
        record = {'handle': entity.dxf.handle, 'type': kind}
        if kind in {'TEXT', 'MTEXT'}:
            record['label'] = entity.plain_text() if kind == 'MTEXT' else entity.dxf.text
            record['point'] = list(entity.dxf.insert)[:2]
        elif layer not in LAYERS:
            continue
        elif kind == 'INSERT':
            record.update(label=entity.dxf.name, point=list(entity.dxf.insert)[:2])
        elif kind == 'POINT':
            record['point'] = list(entity.dxf.location)[:2]
        elif kind in {'LINE', 'LWPOLYLINE', 'POLYLINE', 'ARC', 'CIRCLE'}:
            path = make_path(entity)
            record['points'] = [[p.x, p.y] for p in path.flattening(0.08, segments=4)]
            if path.is_closed:
                record['closed'] = True
            if kind == 'CIRCLE':
                record.update(point=list(entity.dxf.center)[:2], radius=entity.dxf.radius)
        else:
            continue
        layers[layer].append(record)
    return {'insunits': drawing.units, 'layers': dict(layers)}


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(extract(args.source), separators=(',', ':')), encoding='utf-8')
