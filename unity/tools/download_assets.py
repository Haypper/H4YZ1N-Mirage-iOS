#!/usr/bin/env python3
"""Baixa texturas PBR 8K CC0 (Poly Haven) do H4 Miragem Unity ate >= 5 GB reais.
Uso: python3 tools/download_assets.py [--min-gb 5.0]
Destino: Assets/StreamingAssets/texturas-8k/<slug>/<slug>_<mapa>_8k.jpg
StreamingAssets entra no IPA como esta; o jogo carrega o diff da regiao atual
e reduz na memoria. Falha (exit 1) se o total ficar abaixo do minimo."""
import concurrent.futures, json, os, sys, urllib.request, urllib.error

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MIN_BYTES = int(float(sys.argv[sys.argv.index("--min-gb") + 1]) * 1e9) if "--min-gb" in sys.argv else 5_000_000_000
BASE = "https://dl.polyhaven.org/file/ph-assets/Textures/jpg/8k/{slug}/{slug}_{mapa}_8k.jpg"

def baixar(item):
    slug, mapa = item
    dest = os.path.join(ROOT, "Assets", "StreamingAssets", "texturas-8k", slug, f"{slug}_{mapa}_8k.jpg")
    if os.path.exists(dest) and os.path.getsize(dest) > 100_000:
        return dest, os.path.getsize(dest)
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    req = urllib.request.Request(BASE.format(slug=slug, mapa=mapa),
                                 headers={"User-Agent": "H4Miragem-Unity/1.0"})
    try:
        with urllib.request.urlopen(req, timeout=180) as r, open(dest + ".tmp", "wb") as f:
            while True:
                bloco = r.read(1 << 20)
                if not bloco:
                    break
                f.write(bloco)
    except urllib.error.HTTPError as e:
        if e.code == 404:  # mapa nao existe neste set
            return dest, 0
        raise
    os.replace(dest + ".tmp", dest)
    return dest, os.path.getsize(dest)

def main():
    manifest = json.load(open(os.path.join(ROOT, "assets_manifest.json"), encoding="utf-8"))
    itens = [(s["slug"], m) for s in manifest["sets"] for m in s["mapas"]]
    total, feitos = 0, 0
    # baixa em lotes na ordem do manifesto e para ao passar da meta (sem inflar)
    lote = 120
    for i in range(0, len(itens), lote):
        if total >= MIN_BYTES:
            break
        parte = itens[i:i + lote]
        with concurrent.futures.ThreadPoolExecutor(max_workers=24) as ex:
            for dest, size in ex.map(baixar, parte):
                total += size
                if size:
                    feitos += 1
                    print(f"{size/1e6:7.1f} MB  {os.path.relpath(dest, ROOT)}", flush=True)
        print(f"parcial: {total} bytes ({total/1e9:.3f} GB)", flush=True)
    print(f"TOTAL ASSETS: {total} bytes ({total/1e9:.3f} GB) em {feitos} arquivos")
    if total < MIN_BYTES:
        print(f"ERRO: abaixo do minimo de {MIN_BYTES} bytes", file=sys.stderr)
        return 1
    return 0

if __name__ == "__main__":
    sys.exit(main())
