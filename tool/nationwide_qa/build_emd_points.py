"""Builds points.json for the 읍·면·동 full sweep from the admdongkor 행정동 GeoJSON.

usage: python -I build_emd_points.py <HangJeongDong_verYYYYMMDD.geojson> <qa_out_dir>

Source: https://github.com/vuski/admdongkor (통계청 SGIS 행정동 경계 + 행안부 10자리 코드).
Each point is an interior point (approximate pole of inaccessibility) of the
largest polygon, so reverse geocoding lands well inside the 행정동.
"""
import json
import math
import os
import re
import sys


def ring_area(ring):
    return abs(sum(x1 * y2 - x2 * y1 for (x1, y1), (x2, y2) in zip(ring, ring[1:] + ring[:1]))) / 2


def inside(x, y, rings):
    hit = False
    for ring in rings:
        for (x1, y1), (x2, y2) in zip(ring, ring[1:] + ring[:1]):
            if (y1 > y) != (y2 > y) and x < (x2 - x1) * (y - y1) / (y2 - y1) + x1:
                hit = not hit
    return hit


def seg_dist(px, py, x1, y1, x2, y2):
    dx, dy = x2 - x1, y2 - y1
    t = 0 if dx == dy == 0 else max(0, min(1, ((px - x1) * dx + (py - y1) * dy) / (dx * dx + dy * dy)))
    return math.hypot(px - x1 - t * dx, py - y1 - t * dy)


def interior_point(rings):
    coslat = math.cos(math.radians(rings[0][0][1]))
    # x scaled by cos(lat) so distances are isotropic.
    rings = [[(x * coslat, y) for x, y in r] for r in rings]
    step = max(1, sum(len(r) for r in rings) // 400)
    edges = [e for r in rings for e in zip(r[::step], r[step::step] + r[:1])]
    xs = [x for r in rings for x, _ in r]
    ys = [y for r in rings for _, y in r]
    x0, x1, y0, y1 = min(xs), max(xs), min(ys), max(ys)

    def score(x, y):
        if not inside(x, y, rings):
            return -1
        return min(seg_dist(x, y, *a, *b) for a, b in edges)

    best, n = (-1, (x0 + x1) / 2, (y0 + y1) / 2), 14
    cw, ch = (x1 - x0) / n, (y1 - y0) / n
    for i in range(n):
        for j in range(n):
            x, y = x0 + (i + 0.5) * cw, y0 + (j + 0.5) * ch
            best = max(best, (score(x, y), x, y))
    for _ in range(2):  # refine around the best cell
        _, bx, by = best
        cw, ch = cw / 3, ch / 3
        for i in range(-3, 4):
            for j in range(-3, 4):
                x, y = bx + i * cw, by + j * ch
                best = max(best, (score(x, y), x, y))
    assert best[0] > 0, "no interior point"
    return best[2], best[1] / coslat


def split_sigungu(sggnm, sidonm):
    if sidonm == "세종특별자치시":
        return ""
    m = re.fullmatch(r"(.+시)(.+구)", sggnm)
    return f"{m.group(1)} {m.group(2)}" if m else sggnm


def main():
    src, out_dir = sys.argv[1], sys.argv[2]
    with open(src, encoding="utf-8") as f:
        features = json.load(f)["features"]
    ver = re.search(r"ver\d{8}", src).group(0)
    points = []
    for feat in features:
        p = feat["properties"]
        geom = feat["geometry"]
        polys = geom["coordinates"] if geom["type"] == "MultiPolygon" else [geom["coordinates"]]
        rings = max(polys, key=lambda poly: ring_area([tuple(c) for c in poly[0]]))
        lat, lon = interior_point([[tuple(c[:2]) for c in r] for r in rings])
        emd = p["adm_nm"].split()[-1]
        points.append({
            "id": f"EMD-{p['adm_cd2']}",
            "category": emd[-1],
            "label": p["adm_nm"],
            "lat": round(lat, 6),
            "lon": round(lon, 6),
            "expSido": p["sidonm"],
            "expSigungu": split_sigungu(p["sggnm"], p["sidonm"]),
            "expEmd": emd,
            "admCode": p["adm_cd2"],
            "source": f"admdongkor {ver} 행정동 내부점",
        })
    points.sort(key=lambda x: x["id"])
    os.makedirs(out_dir, exist_ok=True)
    with open(os.path.join(out_dir, "points.json"), "w", encoding="utf-8") as f:
        json.dump(points, f, ensure_ascii=False, indent=1)
    print(f"points={len(points)} -> {out_dir}/points.json")


if __name__ == "__main__":
    # self-check: unit square interior point is its centre
    sq = [[(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]]
    y, x = interior_point(sq)
    assert abs(x - 0.5) < 0.05 and abs(y - 0.5) < 0.05, (x, y)
    main()
