# /// script
# requires-python = ">=3.10"
# dependencies = ["requests", "pillow"]
# ///
"""Rebuild F1000Research Figure 4 in a running Cytoscape (3.10+, KEGGscape app).

Run 01_ttest.R first, then:  uv run 02_figure4.py
Adds one new network and the style "KEGG Style p.value"; other networks and the
stock "KEGG Style" are left alone.
"""
import csv, io, re, tempfile, time
from pathlib import Path

import requests
from PIL import Image, ImageChops, ImageDraw, ImageFont

BASE = "http://localhost:1234/v1"
PATHWAY = "eco00260"
STYLE = "KEGG Style p.value"
PMAX = 0.05
HERE = Path(__file__).resolve().parent


def call(method, path, **kw):
    r = requests.request(method, BASE + path, timeout=60, **kw)
    r.raise_for_status()
    return r


def get(path):
    return call("GET", path).json()


# --- 1. Import the pathway -------------------------------------------------
# KEGGscape 0.9.2's own /keggscape/v1/<id> endpoint requests http://, which KEGG
# now redirects to https://, and Java does not follow that. So download first.
kgml = requests.get(f"https://rest.kegg.jp/get/{PATHWAY}/kgml", timeout=60)
kgml.raise_for_status()
before = set(get("/networks"))
with tempfile.TemporaryDirectory() as tmp:
    f = Path(tmp) / f"{PATHWAY}.xml"
    f.write_bytes(kgml.content)
    call("GET", "/commands/network/load file", params={"file": str(f)})
(net,) = set(get("/networks")) - before
nodes = [n["data"] for n in get(f"/networks/{net}")["elements"]["nodes"]]

# --- 2. Join t-test rows to pathway nodes (ttest4pathway.csv) ---------------
# Same join as the wiki, but with columns chosen by name: the 2014 script used
# column positions, and the node table's column order has changed since.
rows = []
for t in csv.DictReader(open(HERE / "ttest.csv")):
    m = re.search(r"b[0-9]{4}", t[""])
    if m:
        labels = {n["KEGG_NODE_LABEL"] for n in nodes
                  if f"eco:{m[0]}" in n.get("KEGG_ID", [])}
        rows += [{"probe": t[""], "statistic": float(t["statistic"]),
                  "dm": float(t["dm"]), "p.value": float(t["p.value"]),
                  "KEGG_NODE_LABEL": lab} for lab in sorted(labels)]
labels = [r["KEGG_NODE_LABEL"] for r in rows]
assert rows and len(labels) == len(set(labels)), "no match, or several probes per node"
with open(HERE / "ttest4pathway.csv", "w", newline="") as out:
    w = csv.DictWriter(out, rows[0].keys())
    w.writeheader()
    w.writerows(rows)

# --- 3. Merge into the node table on KEGG_NODE_LABEL ------------------------
cols = ["statistic", "dm", "p.value"]
for c in cols:
    call("POST", f"/networks/{net}/tables/defaultnode/columns", json={"name": c, "type": "Double"})
call("PUT", f"/networks/{net}/tables/defaultnode", json={
    "key": "KEGG_NODE_LABEL", "dataKey": "KEGG_NODE_LABEL",
    "data": [{k: r[k] for k in cols + ["KEGG_NODE_LABEL"]} for r in rows]})

# --- 4. Style: copy "KEGG Style", then the wiki's Vizmap settings -----------
if STYLE in get("/styles"):
    call("DELETE", f"/styles/{STYLE}")
base = get("/styles/KEGG Style")
defaults = {d["visualProperty"]: d["value"] for d in base["defaults"]
            if d["value"] is not None and "org.cytoscape" not in str(d["value"])
            and "DefaultVisualizable" not in str(d["value"])}
defaults["NODE_FILL_COLOR"] = "#FFFFFF"
drop = {"NODE_FILL_COLOR", "NODE_BORDER_PAINT", "NODE_BORDER_WIDTH"}
maps = [m for m in base["mappings"] if m["visualProperty"] not in drop]


def by_fill(vp, table):
    return {"mappingType": "discrete", "mappingColumn": "KEGG_NODE_FILL_COLOR",
            "mappingColumnType": "String", "visualProperty": vp,
            "map": [{"key": k, "value": v} for k, v in table.items()]}


def point(value, colour):
    return {"value": value, "lesser": colour, "equal": colour, "greater": colour}


# KEGG has changed the map-node colour from #6999AE to #89b9cE since 2014.
maps += [
    by_fill("NODE_BORDER_PAINT", {"#BFFFBF": "#A9D9A0", "#89b9cE": "#6999AE", "#6999AE": "#6999AE",
                                  "#FFFFFF": "#CCCCCC", "#FEFFFF": "#CCCCCC", "#f5f5f5": "#CCCCCC"}),
    by_fill("NODE_BORDER_WIDTH", {"#BFFFBF": "4", "#89b9cE": "3", "#6999AE": "3",
                                  "#FFFFFF": "2", "#FEFFFF": "2", "#f5f5f5": "2"}),
    {"mappingType": "continuous", "mappingColumn": "p.value", "mappingColumnType": "Double",
     "visualProperty": "NODE_FILL_COLOR", "points": [point(0.0, "#FF0000"), point(PMAX, "#FFFFFF")]},
]
call("POST", "/styles", json={"title": STYLE, "mappings": maps, "defaults": [
    {"visualProperty": k, "value": v} for k, v in defaults.items()]})
call("PUT", f"/styles/{STYLE}/dependencies", json=get("/styles/KEGG Style/dependencies"))
call("GET", f"/apply/styles/{STYLE}/{net}")

# --- 5. Bundle edges and export with room for labels ------------------------
call("GET", f"/apply/edgebundling/{net}")
# KEGGscape makes two views per network, and the PNG endpoint draws one of them
# whichever id is requested, so every setting below goes to both.
vpaths = [f"/networks/{net}/views/{v}" for v in get(f"/networks/{net}/views")]
vpath = vpaths[0]


def view_value(vp):
    return get(f"{vpath}/network/{vp}")["value"]


# Cytoscape's "fit" measures nodes and ignores label overhang, which is what cut
# off the original; it also finishes asynchronously. So set the viewport here,
# leaving 18% spare, and retry until the exported drawing clears every edge.
# KEGG's title box is hidden: the original figure has none, and its label is cut
# at the first comma ("TITLE:Glycine").
for n in nodes:
    if n["KEGG_NODE_LABEL"].startswith("TITLE:"):
        for vp in vpaths:
            call("PUT", f"{vp}/nodes/{n['SUID']}/NODE_VISIBLE/bypass",
                 json={"visualProperty": "NODE_VISIBLE", "value": False})
xs = [float(n["KEGG_NODE_X"]) for n in nodes]
ys = [float(n["KEGG_NODE_Y"]) for n in nodes]
scale = 0.82 * min(view_value("NETWORK_WIDTH") / (max(xs) - min(xs)),
                   view_value("NETWORK_HEIGHT") / (max(ys) - min(ys)))
for attempt in range(10):
    for vp in vpaths:
        call("PUT", f"{vp}/network", json=[
            {"visualProperty": "NETWORK_CENTER_X_LOCATION", "value": (min(xs) + max(xs)) / 2},
            {"visualProperty": "NETWORK_CENTER_Y_LOCATION", "value": (min(ys) + max(ys)) / 2},
            {"visualProperty": "NETWORK_SCALE_FACTOR", "value": scale}])
    time.sleep(1)
    png = call("GET", f"{vpath}.png", params={"h": 3600}).content
    img = Image.open(io.BytesIO(png)).convert("RGB")
    box = ImageChops.difference(img, Image.new("RGB", img.size, "white")).getbbox()
    if box and box[0] > 0 and box[1] > 0 and box[2] < img.width and box[3] < img.height:
        break
else:
    raise SystemExit(f"drawing still touches the image edge: {box} of {img.size}")
img = img.crop(box)

# --- 6. White margin and colour key -----------------------------------------
pad, key_w, key_h = 80, 800, 90
strip = key_h + 150
fig = Image.new("RGB", (img.width + 2 * pad, img.height + 2 * pad + strip), "white")
fig.paste(img, (pad, pad + strip))
d = ImageDraw.Draw(fig)
x0, y0 = fig.width - pad - key_w - 40, pad
for i in range(key_w):
    g = round(255 * i / (key_w - 1))
    d.line([(x0 + i, y0), (x0 + i, y0 + key_h)], fill=(255, g, g))
d.rectangle([x0, y0, x0 + key_w, y0 + key_h], outline="#888888", width=2)
font = ImageFont.load_default(40)
for x, s in ((x0, "0.00"), (x0 + key_w / 2, "p.value"), (x0 + key_w, f"{PMAX:.2f}")):
    d.text((x, y0 + key_h + 14), s, fill="#222222", font=font, anchor="ma")
fig.save(HERE / "figure4.png", dpi=(300, 300))
print(f"network {net}: {len(rows)} genes merged; figure4.png {fig.size}")
for r in rows:
    print(f"  {r['KEGG_NODE_LABEL']:9s} p={r['p.value']:.3g}")
