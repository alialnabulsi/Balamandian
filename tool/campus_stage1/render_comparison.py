"""Render geographic QA previews from the projected master and a Pix4D preview."""
import argparse
import json
import sqlite3
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont
from shapely import from_wkb

from register_cad import PREVIEW_LEFT, PREVIEW_PIXEL_METRES, PREVIEW_TOP

PAPER = '#eff3f5'
INK = '#112d3d'
AQUA = '#49f2df'
ORANGE = '#f8b95d'


def load(db, name):
    return [(json.loads(a), from_wkb(g[8:])) for a, g in db.execute(f'SELECT attributes,geom FROM {name}')]


def draw_geometry(draw, geometry, view, color, width=1):
    if geometry.geom_type in ('MultiPolygon', 'MultiLineString', 'GeometryCollection'):
        for child in geometry.geoms:
            draw_geometry(draw, child, view, color, width)
    elif geometry.geom_type == 'Polygon':
        for ring in [geometry.exterior, *geometry.interiors]:
            draw.line([view(*xy) for xy in ring.coords], fill=color, width=width)
    elif geometry.geom_type == 'LineString':
        draw.line([view(*xy) for xy in geometry.coords], fill=color, width=width)


def render(master, preview, output, font_path):
    font = lambda size: ImageFont.truetype(str(font_path), size)
    with sqlite3.connect(master) as db:
        buildings = load(db, 'buildings')
        site = load(db, 'site_features')
        coverage = load(db, 'survey_coverage')[0][1]
        cad = load(db, 'structures_cad')
        tree_data = load(db, 'trees')
        registration = json.loads(db.execute("SELECT value FROM campus_provenance WHERE key='cad_registration'").fetchone()[0])

    with Image.open(preview) as opened:
        raw = opened.convert('RGBA')
    summary = Image.new('RGB', (1530, 1015), PAPER)
    d = ImageDraw.Draw(summary)
    d.text((38, 24), 'University of Balamand geographic reconciliation', font=font(35), fill=INK)
    d.text((39, 75), 'EPSG:32636  /  Campus and adjoining sites mapped in the source records', font=font(20), fill=INK)
    d.text((48, 122), 'Campus geometry and survey extent', font=font(24), fill=INK)
    d.text((711, 122), 'Registered CAD against the 2025 Pix4D imagery', font=font(24), fill=INK)
    d.rectangle((48, 160, 669, 875), fill='#122a36')
    sx, sy = 57, 170
    scale = .50
    project = lambda e, n: (sx + (e - 755360) * scale, sy + (3806700 - n) * scale)
    draw_geometry(d, coverage, project, AQUA, 2)
    for p, g in tree_data:
        if p['verification'] == 'survey_canopy_candidate':
            x, y = project(g.x, g.y)
            d.ellipse((x-1, y-1, x+1, y+1), fill='#719d76')
    for p, g in site:
        draw_geometry(d, g, project, '#b8c790' if p['kind'] == 'greenspace' else '#b4c5cb', 2)
    labels = {'uob-survey-b09': (424, 424), 'uob-survey-b16': (450, 367),
              'uob-survey-b19': (426, 463), 'uob-survey-b42': (468, 397)}
    for p, g in buildings:
        color = ORANGE if p['render'] == 'create' else '#dff5f4' if p['render'] == 'preserve' else '#fd8474'
        draw_geometry(d, g, project, color, 2)
    for p, g in buildings:
        if p['building_id'] in labels:
            pt = g.representative_point()
            x, y = project(pt.x, pt.y)
            lx, ly = labels[p['building_id']]
            d.line((x, y, lx - 5, ly + 6), fill='#9fbac4', width=1)
            d.text((lx, ly), p['name'], font=font(12), fill='white', stroke_width=2, stroke_fill='#122a36')
    d.line((73, 845, 173, 845), fill='white', width=3)
    d.text((73, 850), '200 m', font=font(13), fill='white')
    d.text((616, 178), 'N', font=font(18), fill='white')
    d.polygon(((622, 202), (614, 226), (630, 226)), fill='white')
    xy = (712, 160)
    size = 715
    resized = raw.resize((size, round(raw.height * size / raw.width)), Image.Resampling.LANCZOS)
    d.rectangle((xy[0], xy[1], xy[0]+resized.width, xy[1]+resized.height), fill='#122a36')
    summary.paste(resized, xy, resized.getchannel('A'))
    ratio = size / raw.width
    within = lambda e, n: (xy[0]+(e-PREVIEW_LEFT)/PREVIEW_PIXEL_METRES*ratio,
                            xy[1]+(PREVIEW_TOP-n)/PREVIEW_PIXEL_METRES*ratio)
    for _, g in cad:
        draw_geometry(d, g.intersection(coverage), within, ORANGE)
    for _, g in buildings:
        draw_geometry(d, g.intersection(coverage), within, AQUA, 2)
    for index, control in enumerate(registration['controls'], 1):
        x, y = within(*control['utm'])
        color = 'white' if control['holdout'] else '#fb8054'
        d.ellipse((x-7, y-7, x+7, y+7), fill=color, outline=INK, width=2)
        d.text((x+10, y-12), str(index), font=font(17), fill=color, stroke_width=1, stroke_fill=INK)
    d.text((48, 898), 'White  Preserve   /   Coral  Replace   /   Amber  Create', font=font(18), fill=INK)
    d.text((48, 930), 'Aqua shows the surveyed-image area.', font=font(18), fill=INK)
    d.text((712, 898), 'Amber  CAD   /   Aqua  Reconciled footprints', font=font(18), fill=INK)
    d.text((712, 930), 'Orange dots  Fit   /   White dots  Holdout corners', font=font(18), fill=INK)
    summary.save(output, optimize=True)


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('master', type=Path)
    cli.add_argument('preview', type=Path)
    cli.add_argument('output', type=Path)
    cli.add_argument('--font', type=Path, default=Path('C:/Windows/Fonts/arial.ttf'))
    args = cli.parse_args()
    render(args.master, args.preview, args.output, args.font)
