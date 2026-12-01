"""Builds assets/geo/admdong.json: simplified 행정동 boundaries for offline
point-in-polygon lookup (AdminDongLocator).

usage: python -I build_admdong_asset.py <HangJeongDong_verYYYYMMDD.geojson> <out.json>

Source: https://github.com/vuski/admdongkor (통계청 SGIS 행정동 경계 + 행안부 10자리 코드).
Format: {"v": "<source file>", "s": 1e5, "d": [[adm_cd2, name, [minx,miny,maxx,maxy], [ring, ...]], ...]}
Coordinates are integers in 1e-5 degrees (~1m); each ring is x0,y0 then deltas.
"""
import json
import os
import sys

TOLERANCE = 0.0001  # degrees, ~10m: keeps small urban 동 intact.
SCALE = 100000


def simplify(points, tol):
    # Iterative Douglas-Peucker.
    if len(points) < 4:
        return points
    keep = [False] * len(points)
    keep[0] = keep[-1] = True
    stack = [(0, len(points) - 1)]
    while stack:
        a, b = stack.pop()
        (x1, y1), (x2, y2) = points[a], points[b]
        dx, dy = x2 - x1, y2 - y1
        norm = (dx * dx + dy * dy) ** 0.5
        best, idx = -1.0, -1
        for i in range(a + 1, b):
            px, py = points[i]
            d = abs(dy * px - dx * py + x2 * y1 - y2 * x1) / norm if norm else ((px - x1) ** 2 + (py - y1) ** 2) ** 0.5
            if d > best:
                best, idx = d, i
        if best > tol:
            keep[idx] = True
            stack += [(a, idx), (idx, b)]
    return [p for p, k in zip(points, keep) if k]


def main(src, out):
    features = json.load(open(src, encoding='utf-8'))['features']
    rows = []
    for f in features:
        props, geom = f['properties'], f['geometry']
        polys = geom['coordinates'] if geom['type'] == 'MultiPolygon' else [geom['coordinates']]
        rings = []
        for poly in polys:
            for ring in poly:
                pts = simplify([(round(x * SCALE), round(y * SCALE)) for x, y in ring], TOLERANCE * SCALE)
                if len(pts) < 4:
                    continue
                flat = [pts[0][0], pts[0][1]]
                for (px, py), (x, y) in zip(pts, pts[1:]):
                    flat += [x - px, y - py]
                rings.append(flat)
        xs = [x for p in polys for r in p for x, _ in r]
        ys = [y for p in polys for r in p for _, y in r]
        bbox = [round(min(xs) * SCALE), round(min(ys) * SCALE), round(max(xs) * SCALE), round(max(ys) * SCALE)]
        rows.append([props['adm_cd2'], props['adm_nm'].split()[-1], bbox, rings])
    json.dump({'v': os.path.basename(src), 's': SCALE, 'd': rows}, open(out, 'w', encoding='utf-8'),
              ensure_ascii=False, separators=(',', ':'))


if __name__ == '__main__':
    main(*sys.argv[1:3])
