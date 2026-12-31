"""The night map: state outlines and one place for each surveyed family, drawn at random in proportion to county population. -> out/geo.js
The survey does not say where its families live, so the places are invented. Needs, in out/geo/, two public-domain Census Bureau files:
  https://www2.census.gov/geo/docs/reference/cenpop2020/county/CenPop2020_Mean_CO.txt
  https://www2.census.gov/geo/tiger/GENZ2023/shp/cb_2023_us_state_20m.zip"""
import csv, io, json, os, struct, zipfile
import numpy as np
from matplotlib.path import Path
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "out"); rng = np.random.default_rng(4360); z = zipfile.ZipFile(OUT + "/geo/cb_2023_us_state_20m.zip")
def albers(lon, lat, p1, p2, p0, l0):
    lon = np.where(np.asarray(lon) > 0, np.asarray(lon) - 360, lon); r = np.radians; n = (np.sin(r(p1)) + np.sin(r(p2))) / 2; C = np.cos(r(p1)) ** 2 + 2 * n * np.sin(r(p1)); rho = lambda p: np.sqrt(C - 2 * n * np.sin(r(p))) / n; th = n * r(lon - l0)
    return np.stack([rho(lat) * np.sin(th), -(rho(p0) - rho(lat) * np.cos(th))], -1) * 6371 # km, y down
def project(fips, lon, lat): # Alaska and Hawaii go under the south-west, as on most maps
    if fips == "02": return albers(lon, np.asarray(lat), 55, 65, 60, -152) * .34 + [-1850, 1130]
    if fips == "15": return albers(lon, np.asarray(lat), 19, 22, 20.7, -157.5) * 1.0 + [-1060, 1290]
    return albers(lon, np.asarray(lat), 29.5, 45.5, 37.5, -96)
d = z.read("cb_2023_us_state_20m.dbf"); nr, hl, rl = struct.unpack("<IHH", d[4:12]); fields = []; o = 32
while d[o] != 13: fields.append((d[o:o + 11].split(b"\0")[0].decode(), d[o + 16])); o += 32
recs = []
for i in range(nr):
    p = hl + i * rl + 1; q = {}
    for k, w in fields: q[k] = d[p:p + w].decode("latin1").strip(); p += w
    recs.append(q)
s = z.read("cb_2023_us_state_20m.shp"); o = 100; states = {}
for q in recs:
    ln = struct.unpack(">i", s[o + 4:o + 8])[0] * 2; b = s[o + 8:o + 8 + ln]; o += 8 + ln; np_, nn = struct.unpack("<ii", b[36:44]); parts = list(struct.unpack(f"<{np_}i", b[44:44 + 4 * np_])) + [nn]; xy = np.frombuffer(b[44 + 4 * np_:], "<f8").reshape(-1, 2)
    if q["STATEFP"] != "72": states[q["STATEFP"]] = [project(q["STATEFP"], xy[a:c, 0], xy[a:c, 1]) for a, c in zip(parts, parts[1:])]
C = [r for r in csv.DictReader(io.open(OUT + "/geo/CenPop2020_Mean_CO.txt", encoding="utf-8-sig")) if r["STATEFP"] in states]; pop = np.array([float(r["POPULATION"]) for r in C]); N = 4360; pts = []
for i in rng.choice(len(C), N, p=pop / pop.sum()):
    r = C[i]; f = r["STATEFP"]; c = project(f, float(r["LONGITUDE"]), float(r["LATITUDE"])); sd = 17 if f not in ("02", "15") else 7
    for _ in range(60):
        p = c + rng.normal(0, sd, 2)
        if any(Path(g).contains_point(p) for g in states[f]): break
    else: p = c
    pts.append(p)
allp = np.concatenate([g for k, v in states.items() for g in v]); lo, hi = allp.min(0), allp.max(0); k = hi[0] - lo[0]; n = lambda a: np.round((np.asarray(a) - lo) / k, 5).tolist(); home = project("06", -119.8, 36.75) # the Central Valley
json_ = dict(h=float((hi - lo)[1] / k), home=n(home), states=[dict(ca=f == "06", rings=[n(g) for g in v]) for f, v in states.items()], pts=n(pts)); open(OUT + "/geo.js", "w").write("const GEO=" + json.dumps(json_, separators=(",", ":")) + ";"); print("height/width", json_["h"], "states", len(states), "in California", sum(any(Path(g).contains_point(p) for g in states["06"]) for p in pts))
