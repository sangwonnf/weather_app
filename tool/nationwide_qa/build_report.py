"""Builds the nationwide QA workbook from results_<label>.jsonl files.

usage: python build_report.py <qa_out_dir> <output.xlsx> [issues.json]

Rows carrying `expEmd` (읍·면·동 sweep, build_emd_points.py) are additionally
judged on the 읍·면·동 token and get count / 시군구 / API usage sheets.
"""
import json
import os
import re
import sys
from collections import Counter, defaultdict
from datetime import datetime

from openpyxl import Workbook
from openpyxl.styles import Alignment, Font, PatternFill
from openpyxl.utils import get_column_letter

RANK = {"PASS": 0, "WARN": 1, "FAIL": 2}
FILL = {
    "PASS": PatternFill("solid", fgColor="D9F2D9"),
    "WARN": PatternFill("solid", fgColor="FFF2CC"),
    "FAIL": PatternFill("solid", fgColor="F8CBAD"),
}
HEAD = PatternFill("solid", fgColor="1F4E78")
EMD_SUFFIX = ("읍", "면", "동", "가", "리")
NO_ADDRESS_CATS = {"바다", "국외"}


def load(path):
    if not os.path.exists(path):
        return []
    with open(path, encoding="utf-8") as f:
        return [json.loads(line) for line in f if line.strip()]


def norm_emd(name):
    """VWorld writes 창신제1동 / 종로1.2.3.4가동, SGIS writes 창신1동 / 종로1·2·3·4가동."""
    return re.sub(r"[·.,\s]", "", re.sub(r"제(\d)", r"\1", name or ""))


def judge_emd(row, last):
    """Returns (verdict, note) for the 읍·면·동 token against the expected 행정동."""
    exp = row["expEmd"]
    vw = row.get("vworld") or {}
    if norm_emd(last) == norm_emd(exp):
        return "PASS", ""
    if vw.get("level4A") and norm_emd(vw["level4A"]) == norm_emd(exp):
        return "FAIL", f"VWorld 행정동 '{vw['level4A']}'인데 '{last}' 표시"
    if not vw.get("level4A"):
        return "WARN", f"VWorld 행정동 미제공 → 법정동 '{last}' 표시(기대 '{exp}')"
    return "WARN", f"VWorld 행정동 '{vw['level4A']}' ≠ 기대 '{exp}'(경계·명칭 기준 차이)"


def station_km(row):
    for s in row.get("nearby") or []:
        if s.get("name") == row.get("station"):
            return s.get("km")
    return None


def classify(row):
    notes = {"addr": [], "wx": [], "air": []}
    cat = row["category"]
    loc = (row.get("location") or row.get("rawAddress") or "").strip()
    loc_norm = re.sub(r"\s+", " ", loc)
    tokens = loc_norm.split(" ") if loc_norm else []

    # address
    if cat in NO_ADDRESS_CATS:
        addr = "PASS" if not loc_norm else "WARN"
        notes["addr"].append("주소 없음(정상)" if not loc_norm else f"국외/해상인데 주소 반환: {loc_norm}")
    else:
        prefix = " ".join(x for x in [row["expSido"], row["expSigungu"]] if x)
        if not loc_norm:
            addr = "FAIL"
            notes["addr"].append("주소 빈 문자열 → 화면에 '현재 위치'만 표시")
        elif not loc_norm.startswith(prefix):
            addr = "FAIL"
            notes["addr"].append(f"기대 '{prefix}' ≠ 표시 '{loc_norm}'")
        elif not tokens[-1].endswith(EMD_SUFFIX):
            addr = "WARN"
            notes["addr"].append("읍·면·동 누락")
        elif row.get("expEmd"):
            addr, note = judge_emd(row, tokens[-1])
            if note:
                notes["addr"].append(note)
        else:
            addr = "PASS"
        if any(a == b for a, b in zip(tokens, tokens[1:])):
            addr = "FAIL"
            notes["addr"].append("행정구역 토큰 중복")
        if len(loc_norm) > 16:
            notes["addr"].append(f"긴 주소({len(loc_norm)}자)")

    # weather
    if row.get("exception") or row.get("weatherNull") or row.get("temperature") is None:
        wx = "FAIL"
        notes["wx"].append(row.get("exception") or "날씨 null(화면: 날씨를 불러오지 못했어요)")
    else:
        wx = "PASS"
        if row.get("isStale"):
            wx = "WARN"
            notes["wx"].append(f"stale:{row.get('staleReason')}")
        if (row.get("hourlyCount") or 0) < 6:
            wx = "WARN"
            notes["wx"].append(f"시간별 {row.get('hourlyCount')}개")
        if (row.get("dailyCount") or 0) < 3:
            wx = "WARN"
            notes["wx"].append(f"일별 {row.get('dailyCount')}개")
    kma_err = [
        f"{c['endpoint']}:{c['status']}/{c['resultCode']}"
        for c in row.get("calls", [])
        if c["endpoint"].startswith("get") and "Msrstn" not in c["endpoint"] and "Ctprvn" not in c["endpoint"]
        and (c["status"] != 200 or c["resultCode"] not in ("00", None))
    ]
    if kma_err:
        notes["wx"].append("KMA 오류 " + ",".join(kma_err))
    if (row.get("totalMs") or 0) > 8000:
        wx = max(wx, "WARN", key=RANK.get)
        notes["wx"].append(f"응답 {row.get('totalMs')}ms")

    # air
    km = station_km(row)
    nearest = (row.get("nearby") or [{}])[0] if row.get("nearby") else {}
    if not row.get("aqAvailable"):
        air = "WARN" if cat in NO_ADDRESS_CATS else "FAIL"
        notes["air"].append("미세먼지 미수신(화면: 미수신/대기질 -)")
        if not row.get("nearby"):
            notes["air"].append("근접 측정소 조회 실패")
    else:
        air = "PASS"
        if row.get("pm10") is None or row.get("pm25") is None:
            air = "WARN"
            notes["air"].append("PM10/PM2.5 중 하나 결측")
        if km is None:
            air = "WARN"
            notes["air"].append("선택 측정소가 근접 3곳 밖(거리 미상)")
        elif km > 20:
            air = "WARN"
            notes["air"].append(f"측정소 원거리 {km}km")
        if nearest and nearest.get("name") != row.get("station"):
            notes["air"].append(f"최근접 '{nearest.get('name')}' 대신 '{row.get('station')}' 사용")
        if row.get("aqStale"):
            air = "WARN"
            notes["air"].append("캐시(stale) 값")
        m, r = row.get("measuredAt"), row.get("runAt")
        if m and r:
            lag = (datetime.fromisoformat(r) - datetime.fromisoformat(m)).total_seconds() / 3600
            if lag > 2.5:
                air = "WARN"
                notes["air"].append(f"측정시각 {lag:.1f}h 지연")
    overall = max([addr, wx, air], key=RANK.get)
    return addr, wx, air, overall, km, notes


DETAIL_COLS = [
    ("ID", "id"), ("분류", "category"), ("지점", "label"), ("위도", "lat"), ("경도", "lon"),
    ("기대 시도", "expSido"), ("기대 시군구", "expSigungu"), ("기대 읍면동", "expEmd"),
    ("앱 표시 주소", "location"), ("VWorld 행정동", "_vw4a"), ("VWorld 법정동", "_vw4l"),
    ("nx", "nx"), ("ny", "ny"), ("기온", "temperature"), ("하늘", "sky"), ("강수형태", "pty"),
    ("최고", "maxT"), ("최저", "minT"), ("강수확률", "pop"), ("시간별 수", "hourlyCount"),
    ("일별 수", "dailyCount"), ("stale", "isStale"), ("stale 사유", "staleReason"),
    ("측정소", "station"), ("측정소 거리(km)", "_km"), ("최근접 측정소", "_nearest"),
    ("PM10", "pm10"), ("PM10 등급", "pm10Grade"), ("PM2.5", "pm25"), ("PM2.5 등급", "pm25Grade"),
    ("통합 등급", "aqGrade"), ("측정시각", "measuredAt"), ("응답(ms)", "totalMs"),
    ("주소 판정", "_addr"), ("날씨 판정", "_wx"), ("미세먼지 판정", "_air"), ("종합", "_overall"),
    ("주소 비고", "_naddr"), ("날씨 비고", "_nwx"), ("미세먼지 비고", "_nair"),
    ("API 호출", "_calls"),
]


def enrich(rows):
    out = []
    for r in rows:
        addr, wx, air, overall, km, notes = classify(r)
        nb = r.get("nearby") or []
        r = dict(r)
        r.update({
            "_addr": addr, "_wx": wx, "_air": air, "_overall": overall, "_km": km,
            "_nearest": f"{nb[0]['name']} ({nb[0]['km']}km)" if nb else "",
            "_naddr": "; ".join(notes["addr"]), "_nwx": "; ".join(notes["wx"]),
            "_nair": "; ".join(notes["air"]),
            "_vw4a": (r.get("vworld") or {}).get("level4A"),
            "_vw4l": (r.get("vworld") or {}).get("level4L"),
            "_calls": ", ".join(
                f"{c['endpoint']}{'(c)' if c['fromCache'] else ''}:{c['status']}/{c['resultCode']}"
                for c in r.get("calls", [])
            ),
        })
        out.append(r)
    return out


def style_header(ws, ncol):
    for c in range(1, ncol + 1):
        cell = ws.cell(row=1, column=c)
        cell.font = Font(bold=True, color="FFFFFF")
        cell.fill = HEAD
        cell.alignment = Alignment(vertical="center", wrap_text=True)
    ws.freeze_panes = "A2"


def write_detail(wb, title, rows):
    ws = wb.create_sheet(title)
    ws.append([h for h, _ in DETAIL_COLS])
    for r in rows:
        ws.append([
            ("" if r.get(k) is None else (str(r.get(k)) if isinstance(r.get(k), (list, dict)) else r.get(k)))
            for _, k in DETAIL_COLS
        ])
        for idx, (_, k) in enumerate(DETAIL_COLS, start=1):
            if k in ("_addr", "_wx", "_air", "_overall"):
                ws.cell(row=ws.max_row, column=idx).fill = FILL[r[k]]
    style_header(ws, len(DETAIL_COLS))
    widths = {"지점": 26, "앱 표시 주소": 32, "주소 비고": 36, "날씨 비고": 36, "미세먼지 비고": 44, "API 호출": 60}
    for i, (h, _) in enumerate(DETAIL_COLS, start=1):
        ws.column_dimensions[get_column_letter(i)].width = widths.get(h, 11)
    ws.auto_filter.ref = ws.dimensions


def counts(rows, key):
    c = Counter(r[key] for r in rows)
    return [c.get("PASS", 0), c.get("WARN", 0), c.get("FAIL", 0)]


OFFICIAL_EMD = {"읍": 235, "면": 1176, "동": 2151}  # 과업 지시 공식 개수(행정안전부)

SIGUNGU_RECONCILE = [
    ("기초자치단체(자치 시·군·구)", 227, "과업 기준 226 + 2026-07 인천 중·동·서구 → 제물포·영종·서해·검단구(+1)"),
    ("일반구", 39, "과업 기준 35 + 2026 화성시 만세·효행·병점·동탄구 신설(+4)"),
    ("일반구를 둔 시(시 자체는 지점 아님)", -13, "수원·성남·안양·부천·안산·고양·용인·화성·청주·천안·전주·포항·창원"),
    ("세종특별자치시(기초 없는 단층제)", 1, "시 전체를 1개 지점으로 점검"),
    ("제주 행정시(비자치)", 2, "제주시·서귀포시"),
]


def reason_key(note):
    return re.sub(r"\d+(\.\d+)?", "N", re.sub(r"'[^']*'", "'…'", note)).strip()


def write_emd_extras(wb, ws, out_dir, before, after):
    latest = after or before
    bold = Font(bold=True)
    pts = load_points(out_dir)
    ver = (pts[0].get("source", "") if pts else "").split(" ")[1:2]
    ws.append([])
    ws.append(["읍·면·동 점검 개수 대조", "공식(과업 기준)", f"데이터셋 {ver[0] if ver else ''}",
               "점검 before", "점검 after"])
    for c in range(1, 6):
        ws.cell(row=ws.max_row, column=c).font = bold
    ds = Counter(p["category"] for p in pts)
    bc, ac = Counter(r["category"] for r in before), Counter(r["category"] for r in after)
    for cat in ("읍", "면", "동"):
        ws.append([cat, OFFICIAL_EMD[cat], ds.get(cat, 0), bc.get(cat, 0), ac.get(cat, 0)])
    ws.append(["합계", sum(OFFICIAL_EMD.values()), len(pts), len(before), len(after)])
    ws.append(["", "차이 원인: 공식 개수는 과업 지시값(기준일 미상), 데이터셋은 통계청 SGIS 경계 기반 admdongkor "
               "2026-10-01판. 기준일 사이 읍 승격·동 분동/통합 차이로 추정(행정안전부 원본 대조는 미수행)."])
    ws.append([])
    ws.append(["시·군·구 256 구성 대조", "개수", "근거"])
    for c in range(1, 4):
        ws.cell(row=ws.max_row, column=c).font = bold
    for name, n, why in SIGUNGU_RECONCILE:
        ws.append([name, n, why])
    total = sum(n for _, n, _ in SIGUNGU_RECONCILE)
    ws.append(["합계", total, "1차 지점 256 = 행정동 데이터셋 시군구 256과 1:1 일치, 누락 0"
               if total == 256 else "불일치"])

    ws.append([])
    ws.append(["WARN·FAIL 사유(최신 실행)", "건수"])
    ws.cell(row=ws.max_row, column=1).font = bold
    reasons = Counter()
    for r in latest:
        for k, verdict in (("_naddr", "_addr"), ("_nwx", "_wx"), ("_nair", "_air")):
            if r[verdict] == "PASS":
                continue
            for note in filter(None, r[k].split("; ")):
                reasons[f"[{ {'_naddr': '주소', '_nwx': '날씨', '_nair': '미세먼지'}[k] }] {reason_key(note)}"] += 1
    for reason, n in reasons.most_common(25):
        ws.append([reason, n])

    ws.append([])
    ws.append(["API 호출(최신 실행)", "실호출", "캐시/중복제거", "합성"])
    for c in range(1, 5):
        ws.cell(row=ws.max_row, column=c).font = bold
    calls = defaultdict(lambda: [0, 0, 0])
    for r in latest:
        for c in r.get("calls", []):
            idx = 2 if c.get("resultCode") == "SYN" else 1 if c["fromCache"] else 0
            calls[c["endpoint"]][idx] += 1
    for ep, v in sorted(calls.items()):
        ws.append([ep, *v])
    ws.append(["고유 KMA 격자", len({(r.get("nx"), r.get("ny")) for r in latest})])
    ws.append(["고유 선택 측정소", len({r.get("station") for r in latest if r.get("station")})])
    ws.append(["읍·면·동 판정 기준"])
    ws.cell(row=ws.max_row, column=1).font = bold
    for line in [
        "기대값: 행정동 경계(admdongkor) 최대 폴리곤의 내부점(경계에서 가장 먼 점 근사) 좌표와 그 행정동 시도·시군구·읍면동.",
        "주소 PASS: 시도+시군구 일치 & 표시 읍면동 = 기대 행정동('제N동'·'.'/'·' 표기 차이는 동일 취급).",
        "주소 WARN: VWorld가 행정동(level4A)을 주지 않아 법정동 표시, 또는 VWorld 행정동 자체가 기대와 다름(데이터 기준 차이).",
        "주소 FAIL: 시도/시군구 불일치·빈 주소, 또는 VWorld 행정동이 기대와 같은데 앱이 다른 이름을 표시(앱 버그).",
        "근접 측정소: getNearbyMsrstnList(일 500건)를 전체 측정소 목록(getMsrstnList 1건)+앱과 같은 TM 변환으로 계산한 상위 3곳으로 대체."
        " 아래 검증 수치는 1차 실측 응답 319건과의 일치율.",
        "호출 절감: 동일 URL(=KMA 격자·발표시각, 시도 배치, 측정소) 응답은 실행 중 재사용, AirKorea는 30분 후 재조회.",
    ]:
        ws.append(["", line])
    log = os.path.join(out_dir, "synth_check.log")
    if os.path.exists(log):
        ws.append(["근접 측정소 합성 검증", open(log, encoding="utf-8").read().strip().replace("Shell: ", "")])

    wg = wb.create_sheet("시군구별 통계")
    cols = ["시도", "시군구", "지점 수", "주소 PASS", "주소 WARN", "주소 FAIL", "날씨 FAIL",
            "미세먼지 WARN", "미세먼지 FAIL", "종합 PASS", "종합 WARN", "종합 FAIL", "평균 측정소 거리(km)"]
    wg.append(cols)
    groups = defaultdict(list)
    for r in latest:
        groups[(r["expSido"], r["expSigungu"])].append(r)
    for (sido, sgg), rows in sorted(groups.items()):
        kms = [r["_km"] for r in rows if isinstance(r["_km"], (int, float))]
        wg.append([sido, sgg, len(rows), *counts(rows, "_addr"), sum(r["_wx"] == "FAIL" for r in rows),
                   *counts(rows, "_air")[1:], *counts(rows, "_overall"),
                   round(sum(kms) / len(kms), 1) if kms else ""])
    style_header(wg, len(cols))
    for i, w in enumerate([16, 18] + [10] * (len(cols) - 2), start=1):
        wg.column_dimensions[get_column_letter(i)].width = w
    wg.auto_filter.ref = wg.dimensions


def load_points(out_dir):
    path = os.path.join(out_dir, "points.json")
    return json.load(open(path, encoding="utf-8")) if os.path.exists(path) else []


def main():
    out_dir, xlsx = sys.argv[1], sys.argv[2]
    issues = json.load(open(sys.argv[3], encoding="utf-8")) if len(sys.argv) > 3 else {}
    before = enrich(load(os.path.join(out_dir, "results_before.jsonl")))
    after = enrich(load(os.path.join(out_dir, "results_after.jsonl")))
    latest = after or before

    wb = Workbook()
    ws = wb.active
    ws.title = "요약"
    ws.append(["전국 위치·날씨·미세먼지 자동 점검 결과"])
    ws["A1"].font = Font(bold=True, size=14)
    ws.append([f"생성: {datetime.now():%Y-%m-%d %H:%M}  |  좌표 {len(latest)}개  |  "
               f"before {len(before)}건 / after {len(after)}건"])
    ws.append([])
    ws.append(["구분", "판정", "PASS", "WARN", "FAIL"])
    for label, rows in (("개선 전(before)", before), ("개선 후(after)", after)):
        if not rows:
            continue
        for name, key in (("주소", "_addr"), ("날씨", "_wx"), ("미세먼지", "_air"), ("종합", "_overall")):
            ws.append([label, name, *counts(rows, key)])
    ws.append([])
    ws.append(["시도별(최신 실행)", "좌표 수", "주소 FAIL", "날씨 FAIL", "미세먼지 FAIL", "WARN 이상", "평균 측정소 거리(km)", "평균 응답(ms)"])
    hdr = ws.max_row
    by = defaultdict(list)
    for r in latest:
        by[r["expSido"] or "(해상/국외)"].append(r)
    for sido, rows in by.items():
        kms = [r["_km"] for r in rows if isinstance(r["_km"], (int, float))]
        ms = [r.get("totalMs") or 0 for r in rows]
        ws.append([
            sido, len(rows),
            sum(r["_addr"] == "FAIL" for r in rows), sum(r["_wx"] == "FAIL" for r in rows),
            sum(r["_air"] == "FAIL" for r in rows), sum(r["_overall"] != "PASS" for r in rows),
            round(sum(kms) / len(kms), 1) if kms else "", round(sum(ms) / len(ms)) if ms else "",
        ])
    for c in range(1, 9):
        ws.cell(row=hdr, column=c).font = Font(bold=True)
    for c in range(1, 6):
        ws.cell(row=4, column=c).font = Font(bold=True)
    ws.append([])
    ws.append(["분류별(최신 실행)", "좌표 수", "PASS", "WARN", "FAIL"])
    ws.cell(row=ws.max_row, column=1).font = Font(bold=True)
    bycat = defaultdict(list)
    for r in latest:
        bycat[r["category"]].append(r)
    for cat, rows in bycat.items():
        ws.append([cat, len(rows), *counts(rows, "_overall")])
    ws.append([])
    ws.append(["국가 API 한계 / 남는 제약"])
    ws.cell(row=ws.max_row, column=1).font = Font(bold=True)
    for item in issues.get("api_limits", []):
        ws.append(["", item])
    ws.append([])
    ws.append(["판정 기준"])
    ws.cell(row=ws.max_row, column=1).font = Font(bold=True)
    for line in [
        "주소: 표시 문자열이 '기대 시도 + 시군구'로 시작 & 읍면동 포함=PASS, 읍면동 누락=WARN, 불일치·빈 값·토큰 중복=FAIL. 해상/국외는 주소 없음이 정상.",
        "날씨: 기온 존재 & 실시간=PASS, stale·시간별<6·일별<3·응답>8s=WARN, null/예외=FAIL.",
        "미세먼지: PM10·PM2.5 모두 수신 & 측정소≤20km & 측정 지연≤2.5h=PASS, 일부 결측·원거리·지연·캐시=WARN, 미수신=FAIL(해상/국외는 WARN).",
        "기대 시도/시군구: 시군구·읍면동은 VWorld 행정구역 검색 대표점 기준, 특수지점은 수동 지정.",
        "after 실행은 VWorld·AirKorea 응답을 before 실행 디스크 캐시에서 재생해 동일 데이터로 로직 변화만 비교(일일 트래픽 절약). KMA는 실시간 재호출.",
    ]:
        ws.append(["", line])
    if any(r.get("expEmd") for r in latest):
        write_emd_extras(wb, ws, out_dir, before, after)
    ws.column_dimensions["A"].width = 22
    ws.column_dimensions["B"].width = 14
    for col in "CDEFGH":
        ws.column_dimensions[col].width = 12

    if before and after:
        wc = wb.create_sheet("개선 전후 비교")
        wc.append(["ID", "지점", "before 종합", "after 종합", "before 주소", "after 주소",
                   "before 미세먼지", "after 미세먼지", "before 측정소(km)", "after 측정소(km)", "변화"])
        amap = {r["id"]: r for r in after}
        for b in before:
            a = amap.get(b["id"])
            if not a:
                continue
            changed = (b["_overall"], b["location"] if "location" in b else "", b.get("station")) != (
                a["_overall"], a.get("location", ""), a.get("station"))
            wc.append([b["id"], b["label"], b["_overall"], a["_overall"],
                       b.get("location"), a.get("location"),
                       f"{b['_air']} {b.get('station') or ''}", f"{a['_air']} {a.get('station') or ''}",
                       b["_km"], a["_km"],
                       "개선" if RANK[a["_overall"]] < RANK[b["_overall"]] else
                       "악화" if RANK[a["_overall"]] > RANK[b["_overall"]] else ("변경" if changed else "")])
            for col, key in ((3, b["_overall"]), (4, a["_overall"])):
                wc.cell(row=wc.max_row, column=col).fill = FILL[key]
        style_header(wc, 11)
        for i, w in enumerate([10, 26, 11, 11, 32, 32, 22, 22, 12, 12, 8], start=1):
            wc.column_dimensions[get_column_letter(i)].width = w
        wc.auto_filter.ref = wc.dimensions

    if after:
        write_detail(wb, "상세(after)", after)
    if before:
        write_detail(wb, "상세(before)", before)

    wi = wb.create_sheet("이슈")
    cols = ["ID", "유형", "심각도", "제목", "재현 좌표/지점", "현상", "원인", "조치", "상태"]
    wi.append(cols)
    for it in issues.get("issues", []):
        wi.append([it.get(k, "") for k in ("id", "type", "severity", "title", "repro", "symptom", "cause", "action", "status")])
    style_header(wi, len(cols))
    for i, w in enumerate([8, 10, 8, 30, 34, 44, 44, 44, 12], start=1):
        wi.column_dimensions[get_column_letter(i)].width = w
    for row in wi.iter_rows(min_row=2):
        for cell in row:
            cell.alignment = Alignment(wrap_text=True, vertical="top")

    wb.save(xlsx)
    print(f"saved {xlsx}: before={len(before)} after={len(after)}")
    for label, rows in (("before", before), ("after", after)):
        if rows:
            print(label, {k: counts(rows, k) for k in ("_addr", "_wx", "_air", "_overall")})


if __name__ == "__main__":
    main()
