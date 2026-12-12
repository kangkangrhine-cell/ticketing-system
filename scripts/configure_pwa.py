import json
from pathlib import Path

manifest_path = Path("web/manifest.json")
if manifest_path.exists():
    data = json.loads(manifest_path.read_text(encoding="utf-8"))
    data.update({
        "name": "莱茵艺术厅",
        "short_name": "莱茵艺术厅",
        "description": "莱茵艺术厅官方演出购票与艺术课程预约",
        "start_url": "./",
        "scope": "./",
        "display": "standalone",
        "orientation": "portrait",
        "background_color": "#F7F5F1",
        "theme_color": "#14263D",
    })
    manifest_path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

index_path = Path("web/index.html")
html = index_path.read_text(encoding="utf-8")
html = html.replace(
    "<title>rhine_arts_hall</title>",
    '<meta name="description" content="莱茵艺术厅官方演出购票与艺术课程预约">'
    '<meta name="theme-color" content="#14263D">'
    '<meta name="apple-mobile-web-app-capable" content="yes">'
    '<meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">'
    '<meta name="apple-mobile-web-app-title" content="莱茵艺术厅">'
    "<title>莱茵艺术厅</title>"
)
index_path.write_text(html, encoding="utf-8")
print("PWA metadata configured.")
