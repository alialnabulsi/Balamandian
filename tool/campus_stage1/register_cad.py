"""Fit the CAD model to observed Pix4D preview corners in UTM metres."""
import argparse
import json
from pathlib import Path

import numpy as np

# Pixel coordinates are measured on the 1287 x 1298 Pix4D orthomosaic preview.
# This affine matches dsm_preview.tif and the corresponding preview grid.
PREVIEW_LEFT = 755656.48902
PREVIEW_TOP = 3806478.9024
PREVIEW_PIXEL_METRES = 0.39346
ORIGIN = np.array([-312300.0, 23500.0])
REFERENCE = np.array([755850.0, 3806200.0])
# CAD handle, vertex in model space, observed roof corner, holdout flag.
CONTROLS = [
    ('Gymnasium north', 'A4ED', [-312250.072, 23650.426], [614, 318], False),
    ('Gymnasium south', 'A619', [-312270.074, 23611.980], [566, 412], True),
    ('Engineering northeast', '131BBE', [-312161.706, 23579.394], [848, 479], False),
    ('Engineering southeast', '131BBE', [-312157.531, 23550.727], [859, 545], True),
    ('Library southwest', 'F7147', [-312338.221, 23503.024], [404, 701], False),
    ('Library southeast', 'F714B', [-312275.686, 23530.234], [560, 625], True),
    ('Chemical Engineering southeast', 'F6E73', [-312113.412, 23472.237], [984, 748], False),
    ('Chemical Engineering southwest', 'F6162', [-312137.370, 23470.047], [926, 756], True),
]


def preview_point(pixel):
    x, y = pixel
    return np.array([PREVIEW_LEFT + (x + .5) * PREVIEW_PIXEL_METRES,
                     PREVIEW_TOP - (y + .5) * PREVIEW_PIXEL_METRES])


def mapped(coefficients, point):
    x, y = np.asarray(point) - ORIGIN
    a, b, east, north = coefficients
    return np.array([a * x - b * y + east, b * x + a * y + north]) + REFERENCE


def reconcile(cad):
    entities = {e['handle']: e for e in cad['layers']['BATIMENT']}
    rows = []
    for label, handle, approximate, pixel, holdout in CONTROLS:
        points = np.asarray(entities[handle]['points'])
        distances = np.linalg.norm(points - approximate, axis=1)
        assert min(distances) < 0.02, f'Control vertex changed: {handle}'
        point = points[distances.argmin()]
        target = preview_point(pixel)
        rows.append(dict(label=label, handle=handle, cad=point.tolist(),
                         preview=pixel, utm=target.tolist(), holdout=holdout))
    matrix, observations = [], []
    for row in rows:
        if row['holdout']:
            continue
        x, y = np.asarray(row['cad']) - ORIGIN
        matrix.extend([[x, -y, 1, 0], [y, x, 0, 1]])
        observations.extend(np.asarray(row['utm']) - REFERENCE)
    coefficients, _, rank, _ = np.linalg.lstsq(matrix, observations, rcond=None)
    assert rank == 4
    for row in rows:
        delta = mapped(coefficients, row['cad']) - np.asarray(row['utm'])
        row.update(delta_m=delta.tolist(), error_m=float(np.linalg.norm(delta)))
    a, b, _, _ = coefficients
    rms = lambda rows: float(np.sqrt(np.mean([r['error_m'] ** 2 for r in rows])))
    result = dict(crs='EPSG:32636', coefficients=coefficients.tolist(),
                  cad_origin=ORIGIN.tolist(), utm_reference=REFERENCE.tolist(),
                  mapped_cad_origin=mapped(coefficients, ORIGIN).tolist(),
                  scale_m_per_drawing_unit=float(np.hypot(a, b)),
                  rotation_deg=float(np.degrees(np.arctan2(b, a))),
                  fit_rmse_m=rms([r for r in rows if not r['holdout']]),
                  holdout_rmse_m=rms([r for r in rows if r['holdout']]),
                  max_error_m=max(r['error_m'] for r in rows), controls=rows)
    # This is a tracing-scale gate. The preview is not independent ground control.
    if not .95 < result['scale_m_per_drawing_unit'] < 1.05 or result['holdout_rmse_m'] > 6:
        raise ValueError(f'CAD similarity fit failed tracing-scale checks: {result}')
    return result


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('cad', type=Path)
    parser.add_argument('output', type=Path)
    args = parser.parse_args()
    result = reconcile(json.loads(args.cad.read_text(encoding='utf-8')))
    args.output.write_text(json.dumps(result, indent=2), encoding='utf-8')
    print(*(f'{key}={value:.3f}' for key, value in result.items() if isinstance(value, float)))
