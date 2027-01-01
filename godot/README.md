# H4 Miragem — Godot nativo (sem HTML)

MMORPG original refeito por **H4YZ1N** (@xzfelipezs). Não é o Mirage Realms,
sem assets/código dele. Substitui a versão HTML/WKWebView: agora é **Godot
4.3 + GDScript**, 3D top-down, HUD no layout da referência (barras HP/MP,
Missões, minimapa, Inventário, chat, joystick + botões de skill).

- **Mapa original 2.048×2.048 × 16 andares** (`mapa2048.gd` + `mapa2048/mapa2048.pack`,
  chunks 128×128 RLE, streaming 3×3, cache LRU 25): 7 cidades, neve/floresta/
  deserto/pântano/vulcão/lago/mar, torres (z<7) e cavernas→gruta de cristal (z>7),
  escadas/torres trocam de andar. Capital Miragem com 46 casas, fonte, NPCs
  (Anciã Luma, Banco, Comerciante, Ferreiro, Guarda), 90 criaturas + Dragão.
- Combate, 3 magias (fogo/gelo/cura) + **sistemas refeitos** (`sistemas2048.gd`):
  loot por criatura, mochila/container, trade, 7 quests, 7 skills, save offline
  completo (posição/andar/mochila/quests/skills). Nada da CipSoft, sem servidor.
- **Assets reais 1 GB+**: 24 sets de texturas PBR 4K Poly Haven **CC0**
  (diff/nor/rough/ao/disp) em `assets/texturas-4k/`, baixados no CI por
  `tools/download_assets.py` (não vão pro git; o build falha se < 1 GB).
  Runtime carrega os mapas da região e reduz p/ 1024px na memória.

## Build iOS (IPA sem assinatura, assinar no ESign)

```bash
bash tools/build_ios.sh   # macOS: assets + Godot + templates + Xcode
```

O workflow existente chama esse script e publica o IPA na Release `ios-ipa`.
O script **só entrega se o IPA tiver ≥ 1.000.000.000 bytes**.
