#!/usr/bin/env python3
"""Baixa as texturas PBR 4K CC0 (Poly Haven) do H4 Miragem Godot.

Uso: python3 tools/download_assets.py [--min-gb 1.0]
Destino: assets/texturas-4k/<slug>/<slug>_<mapa>_4k.pbr (JPEG original, extensao trocada p/ Godot nao importar/duplicar)
Falha (exit 1) se o total ficar abaixo do minimo: o IPA so sai com 1GB+.
"""
import concurrent.futures, json, os, sys, urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MIN_BYTES = int(float(sys.argv[sys.argv.index("--min-gb") + 1]) * 1e9) if "--min-gb" in sys.argv else 1_000_000_000
BASE = "https://dl.polyhaven.org/file/ph-assets/Textures/jpg/4k/{slug}/{slug}_{mapa}_4k.jpg"

def baixar(item):
    slug, mapa = item
    dest = os.path.join(ROOT, "assets", "texturas-4k", slug, f"{slug}_{mapa}_4k.pbr")
    if os.path.exists(dest) and os.path.getsize(dest) > 100_000:
        return dest, os.path.getsize(dest)
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    url = BASE.format(slug=slug, mapa=mapa)
    req = urllib.request.Request(url, headers={"User-Agent": "H4Miragem-Godot/9.0"})
    with urllib.request.urlopen(req, timeout=120) as r, open(dest + ".tmp", "wb") as f:
        while True:
            bloco = r.read(1 << 20)
            if not bloco:
                break
            f.write(bloco)
    os.replace(dest + ".tmp", dest)
    return dest, os.path.getsize(dest)

def main():
    manifest = json.load(open(os.path.join(ROOT, "assets_manifest.json"), encoding="utf-8"))
    itens = [(s["slug"], m) for s in manifest["sets"] for m in s["mapas"]]
    total = 0
    with concurrent.futures.ThreadPoolExecutor(max_workers=8) as ex:
        for dest, size in ex.map(baixar, itens):
            total += size
            print(f"{size/1e6:7.1f} MB  {os.path.relpath(dest, ROOT)}", flush=True)
    print(f"TOTAL ASSETS: {total} bytes ({total/1e9:.3f} GB) em {len(itens)} arquivos")
    if total < MIN_BYTES:
        print(f"ERRO: abaixo do minimo de {MIN_BYTES} bytes", file=sys.stderr)
        return 1
    return 0

if __name__ == "__main__":
    sys.exit(main())
