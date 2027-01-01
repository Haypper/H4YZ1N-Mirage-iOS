# H4 Miragem — Unity nativo (sem HTML, sem Godot)

MMORPG original refeito por **H4YZ1N** (@xzfelipezs). Não é o Mirage Realms,
sem assets/código dele. Godot foi **parado** a pedido do Felipe; a engine
agora é **Unity 2022.3 LTS + C#**.

- Mundo 260×190, Cidade Central com 46 casas, fonte, NPCs (Anciã Luma, Banco,
  Comerciante, Ferreiro, Guarda), 24 regiões, 90 criaturas + Dragão da Miragem.
- HUD no layout da referência: retrato/Lv. + barras HP/MP, Missões, minimapa,
  Inventário, chat com abas, joystick + botões de skill (⚔/Fogo/❄/✚).
- Combate, 3 skills (fogo/gelo/cura), poções, XP/nível, ouro, save local
  (PlayerPrefs), toque + teclado. Online/servidor: removidos, 100% offline.
- **Assets reais 5 GB**: texturas PBR **8K** Poly Haven **CC0** em
  `Assets/StreamingAssets/texturas-8k/`, baixadas por
  `tools/download_assets.py --min-gb 5.0` (não vão pro git; o build falha
  se ficar abaixo de 5.000.000.000 bytes). Runtime carrega o diff da região
  atual e reduz p/ 1024px na memória; o IPA guarda os originais 8K.

## Build iOS (IPA sem assinatura, assinar no ESign)

Unity iOS só compila em **macOS com Xcode** e exige **licença Unity ativada**
(conta Unity do Felipe). Sem licença não há como gerar o IPA — nem aqui
(Linux, sem Unity) nem no GitHub Actions.

```bash
bash tools/build_ios.sh   # macOS: assets 5GB + Unity batchmode + Xcode + IPA
```

No GitHub Actions (`.github/workflows/build-unity-ios.yml`, game-ci):
cadastrar os secrets `UNITY_LICENSE` (conteúdo do .ulf da licença Personal),
`UNITY_EMAIL` e `UNITY_PASSWORD` da conta Unity. Com isso o workflow baixa
os 5 GB, compila e publica `H4Miragem-Unity-iOS-unsigned.ipa` na Release.
