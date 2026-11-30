"""Write the projected campus master as a portable GeoPackage feature database."""
import json
import sqlite3
import struct
from contextlib import closing

from pyproj import CRS
from shapely.ops import unary_union


def write_package(path, layers, metadata):
    pending = path.with_suffix('.pending.gpkg')
    pending.unlink(missing_ok=True)
    with closing(sqlite3.connect(pending)) as db, db:
        db.executescript('''
            PRAGMA application_id = 1196444487;
            PRAGMA user_version = 10300;
            PRAGMA foreign_keys = ON;
            CREATE TABLE gpkg_spatial_ref_sys (
              srs_name TEXT NOT NULL, srs_id INTEGER PRIMARY KEY,
              organization TEXT NOT NULL, organization_coordsys_id INTEGER NOT NULL,
              definition TEXT NOT NULL, description TEXT);
            CREATE TABLE gpkg_contents (
              table_name TEXT PRIMARY KEY, data_type TEXT NOT NULL, identifier TEXT UNIQUE,
              description TEXT DEFAULT '', last_change DATETIME NOT NULL DEFAULT
              (strftime('%Y-%m-%dT%H:%M:%fZ','now')), min_x DOUBLE, min_y DOUBLE,
              max_x DOUBLE, max_y DOUBLE, srs_id INTEGER REFERENCES gpkg_spatial_ref_sys);
            CREATE TABLE gpkg_geometry_columns (
              table_name TEXT NOT NULL REFERENCES gpkg_contents,
              column_name TEXT NOT NULL, geometry_type_name TEXT NOT NULL,
              srs_id INTEGER NOT NULL REFERENCES gpkg_spatial_ref_sys,
              z TINYINT NOT NULL, m TINYINT NOT NULL,
              PRIMARY KEY(table_name, column_name), UNIQUE(table_name));
            CREATE TABLE campus_provenance (key TEXT PRIMARY KEY, value TEXT NOT NULL);
        ''')
        for code, name, organization, definition in [
            (-1, 'Undefined Cartesian', 'NONE', 'undefined'),
            (0, 'Undefined geographic', 'NONE', 'undefined'),
            (4326, 'WGS 84', 'EPSG', CRS.from_epsg(4326).to_wkt('WKT1_GDAL')),
            (32636, 'WGS 84 / UTM zone 36N', 'EPSG', CRS.from_epsg(32636).to_wkt('WKT1_GDAL')),
        ]:
            db.execute('INSERT INTO gpkg_spatial_ref_sys VALUES (?,?,?,?,?,?)',
                       (name, code, organization, code, definition, ''))
        db.execute('INSERT INTO gpkg_contents (table_name,data_type,identifier) VALUES (?,?,?)',
                   ('campus_provenance', 'attributes', 'Campus provenance'))
        db.executemany('INSERT INTO campus_provenance VALUES (?,?)',
                       ((key, json.dumps(value, ensure_ascii=False)) for key, value in metadata.items()))
        for name, features in layers.items():
            if not features:
                continue
            assert name.isascii() and name.isidentifier()
            bounds = unary_union([g.envelope for _, g in features]).bounds
            types = {g.geom_type.upper() for _, g in features}
            geom_type = types.pop() if len(types) == 1 else 'GEOMETRY'
            db.execute(f'''CREATE TABLE "{name}" (fid INTEGER PRIMARY KEY,
                         feature_id TEXT NOT NULL UNIQUE, name TEXT, kind TEXT,
                         source TEXT, attributes TEXT NOT NULL, geom {geom_type} NOT NULL)''')
            db.execute('INSERT INTO gpkg_contents VALUES (?,?,?,?,?,?,?,?,?,?)',
                       (name, 'features', name, '', '2026-11-30T00:00:00.000Z', *bounds, 32636))
            db.execute('INSERT INTO gpkg_geometry_columns VALUES (?,?,?,?,?,?)',
                       (name, 'geom', geom_type, 32636, 0, 0))
            header = b'GP\x00\x01' + struct.pack('<i', 32636)
            db.executemany(f'INSERT INTO "{name}" (feature_id,name,kind,source,attributes,geom) VALUES (?,?,?,?,?,?)',
                           ((p['id'], p.get('name'), p.get('kind'), p.get('source'),
                             json.dumps(p, ensure_ascii=False, separators=(',', ':')), header + g.wkb)
                            for p, g in features))
        assert db.execute('PRAGMA integrity_check').fetchone() == ('ok',)
        assert db.execute('PRAGMA foreign_key_check').fetchall() == []
    pending.replace(path)
