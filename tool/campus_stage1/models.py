"""Build small untextured GLB assets for the native campus model layer."""
import json
import math
import struct

import numpy as np


class Model:
    def __init__(self):
        self.primitives = []

    def add(self, triangles, color):
        vertices = np.asarray(triangles, dtype='<f4')
        normals = np.cross(vertices[:, 1] - vertices[:, 0], vertices[:, 2] - vertices[:, 0])
        normals /= np.linalg.norm(normals, axis=1)[:, None]
        self.primitives.append((vertices.reshape(-1, 3), normals.repeat(3, axis=0), color))

    def write(self, path):
        body = bytearray()
        views, accessors, materials, parts = [], [], [], []
        for index, (points, normals, color) in enumerate(self.primitives):
            attributes = {}
            uv = np.zeros((len(points), 2), dtype='<f4')
            for semantic, data in [('POSITION', points), ('NORMAL', normals), ('TEXCOORD_0', uv)]:
                raw = data.astype('<f4').tobytes()
                views.append(dict(buffer=0, byteOffset=len(body), byteLength=len(raw), target=34962))
                accessor = dict(bufferView=len(views) - 1, componentType=5126,
                                count=len(data), type=f'VEC{data.shape[1]}')
                if semantic == 'POSITION':
                    accessor.update(min=data.min(axis=0).tolist(), max=data.max(axis=0).tolist())
                attributes[semantic] = len(accessors)
                accessors.append(accessor)
                body.extend(raw)
            materials.append(dict(pbrMetallicRoughness=dict(baseColorFactor=[*color, 1],
                                                            metallicFactor=0, roughnessFactor=.93)))
            indices = np.arange(len(points), dtype='<u2').tobytes()
            views.append(dict(buffer=0, byteOffset=len(body), byteLength=len(indices), target=34963))
            accessors.append(dict(bufferView=len(views) - 1, componentType=5123,
                                  count=len(points), type='SCALAR', min=[0], max=[len(points) - 1]))
            body.extend(indices)
            body.extend(b'\x00' * (-len(body) % 4))
            parts.append(dict(attributes=attributes, indices=len(accessors) - 1, material=index, mode=4))
        data = dict(asset=dict(version='2.0'), scene=0, scenes=[dict(nodes=[0])],
                    nodes=[dict(mesh=0)], meshes=[dict(primitives=parts)], materials=materials,
                    bufferViews=views, accessors=accessors, buffers=[dict(byteLength=len(body))])
        header = json.dumps(data, separators=(',', ':')).encode()
        header += b' ' * (-len(header) % 4)
        path.write_bytes(struct.pack('<4sII', b'glTF', 2, 28 + len(header) + len(body))
                         + struct.pack('<I4s', len(header), b'JSON') + header
                         + struct.pack('<I4s', len(body), b'BIN\x00') + body)


def ring(radius_x, radius_z, height, sides, *, center=(0, 0), phase=0):
    return [(center[0] + radius_x * math.cos(phase + step * math.tau / sides),
             height, center[1] + radius_z * math.sin(phase + step * math.tau / sides))
            for step in range(sides)]


def connect(levels):
    faces = []
    for lower, upper in zip(levels, levels[1:]):
        for i in range(len(lower)):
            j = (i + 1) % len(lower)
            faces.extend([(lower[i], upper[i], upper[j]), (lower[i], upper[j], lower[j])])
    return faces


def canopy(center, radius, low, high, phase):
    bottom = ring(radius * .44, radius * .38, low, 7, center=center, phase=phase)
    widest = ring(radius, radius * .91, low + .38 * (high - low), 7, center=center, phase=phase)
    crown = ring(radius * .69, radius * .57, low + .77 * (high - low), 7, center=center, phase=phase)
    top = (center[0], high, center[1])
    base = (center[0], low, center[1])
    return connect([bottom, widest, crown]) + [
        face for i in range(7)
        for face in [(crown[i], top, crown[(i + 1) % 7]), (bottom[i], bottom[(i + 1) % 7], base)]
    ]


def block(center, dimensions):
    x, y, z = center
    w, h, d = (side / 2 for side in dimensions)
    bottom = [(x + w, y - h, z - d), (x + w, y - h, z + d),
              (x - w, y - h, z + d), (x - w, y - h, z - d)]
    top = [(a, y + h, c) for a, _, c in bottom]
    return connect([bottom, top]) + [
        (top[0], top[2], top[1]), (top[0], top[3], top[2]),
        (bottom[0], bottom[1], bottom[2]), (bottom[0], bottom[2], bottom[3]),
    ]


def build_models(output):
    tree = Model()
    tree.add(connect([ring(.067, .067, 0, 5), ring(.043, .043, .57, 5)]), (.14, .102, .067))
    tree.add([
        *canopy((-.10, .03), .78, .31, 1, .2),
        *canopy((.38, -.23), .54, .47, .94, .53),
        *canopy((-.40, .32), .47, .43, .88, .82),
    ], (.17, .235, .103))
    tree.write(output / 'campus-canopy.glb')

    # The footprint and heading come from the orthomosaic. The cover photo
    # supports the cantilever and recessed dark facade, with approximate heights.
    gate = Model()
    gate.add([
        *block((0, 3.45, 0), (13.4, .52, 4.4)),
        *block((-3.9, 1.62, .30), (3.9, 3.24, 3.3)),
        *block((4.9, 1.62, .8), (.55, 3.24, 1.8)),
    ], (.57, .48, .37))
    gate.add([
        *block((-1.8, 1.6, 1.37), (.23, 3.2, .37)),
        *block((.3, 1.6, 1.37), (.16, 3.2, .32)),
        *block((2.5, 1.6, 1.37), (.16, 3.2, .32)),
    ], (.13, .118, .094))
    gate.write(output / 'campus-main-gate.glb')
