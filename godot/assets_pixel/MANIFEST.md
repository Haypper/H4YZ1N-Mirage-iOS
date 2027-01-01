# H4 Miragem — assets_pixel (setor VISUAL)

© H4YZ1N · @xzfelipezs. Pixel-art 2D top-down **nosso**: tiles/personagens/ícones
desenhados proceduralmente por código (`_gerar_assets.py`, Python/PIL) e monstros
recortados da folha de sprites gerada por nós (referência aprovada pelo Felipe),
com fundo removido. **Nada da CipSoft/Tibia.**

Prova visual: `preview.png` (1480×1218, tiles repetidos 2×2 p/ mostrar a emenda,
sprites sobre xadrez = fundo transparente). Total da pasta: ~708 KB
(sem `preview.png` e sem o script: ~400 KB de PNG de jogo).

## Arquivos

### tiles/ — 64×64 RGB, tileáveis sem emenda (desenho toroidal)
Duas variantes por bioma (`_a`/`_b`, misturar no mapa p/ não repetir padrão):
`grama`, `pedra_cidade`, `areia`, `neve`, `pantano`, `lava`, `caverna`,
`cristal`, `agua` (ex.: `tiles/grama_a.png` 2.216 B, `tiles/agua_b.png` 1.235 B;
faixa 1.062–2.423 B cada). Extras: `madeira.png` (598 B), `terra_estrada.png`
(1.684 B), `parede_pedra.png` (1.062 B). 21 tiles no total.
`tiles_atlas.png` 448×192 (34.486 B): grade 7×3 de células 64×64, ordem
linha a linha = grama_a, grama_b, pedra_cidade_a, pedra_cidade_b, areia_a,
areia_b, neve_a / neve_b, pantano_a, pantano_b, lava_a, lava_b, caverna_a,
caverna_b / cristal_a, cristal_b, agua_a, agua_b, madeira, terra_estrada,
parede_pedra.

### monstros/ — 128×128 RGBA, fundo transparente, pés na base (y≈126)
`lobo.png` 19.374 B · `aranha.png` 15.927 B · `escorpiao.png` 19.817 B ·
`esqueleto.png` 19.961 B · `orc.png` 19.822 B · `minotauro.png` 18.432 B ·
`golem_cristal.png` 24.293 B · `dragao.png` 18.880 B.
`monstros_atlas.png` 512×256 (162.488 B): grade 4×2 de 128, ordem
lobo, aranha, escorpiao, esqueleto / orc, minotauro, golem_cristal, dragao.

### personagens/ — 48×64 RGBA, frente, fundo transparente
`jogador_capa_azul.png` 682 B (capa azul + espada + escudo) ·
`npc_ferreiro.png` 461 B · `npc_mercador.png` 497 B · `npc_guarda.png` 660 B ·
`npc_curandeira.png` 478 B · `npc_mago.png` 560 B · `npc_anciao.png` 483 B ·
`npc_aldeao.png` 442 B · `npc_aldeia.png` 443 B.
`personagens_atlas.png` 240×128 (3.302 B): grade 5×2 de 48×64, ordem da lista acima.

### icones/ — 32×32 RGBA, fundo transparente
`vida.png` 316 B · `mana.png` 260 B · `pocao_vida.png` 300 B ·
`pocao_mana.png` 300 B · `espada.png` 321 B · `escudo.png` 337 B ·
`mochila.png` 278 B · `ouro.png` 253 B · `chave.png` 246 B · `cajado.png` 241 B.
`icones_atlas.png` 160×64 (1.869 B): grade 5×2 de 32, ordem da lista acima.

## Como o setor código carrega (Godot 4)

Caminhos `res://assets_pixel/...`. Filtro **Nearest** p/ pixel-art não borrar
(Project Settings → Rendering → Textures → Default Texture Filter = Nearest,
ou por nó `texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST`).

```gdscript
# Sprite solto
var tex: Texture2D = load("res://assets_pixel/monstros/lobo.png")
sprite.texture = tex            # Sprite2D; origem no centro
sprite.offset = Vector2(0, -62) # ancora nos pes (base do canvas 128)

var jog: Texture2D = load("res://assets_pixel/personagens/jogador_capa_azul.png")
# 48x64: offset Vector2(0,-30) ancora nos pes

# TileMapLayer com o atlas: TileSet -> TileSetAtlasSource
#   texture = res://assets_pixel/tiles_atlas.png, texture_region_size = 64x64
#   celula (col,row) conforme a ordem documentada acima.

# Icone HUD
icone.texture = load("res://assets_pixel/icones/pocao_vida.png")  # TextureRect
```

Escala sugerida: tile do mundo 64 px = 1 célula; monstro desenhado em 128
pode entrar com `scale = Vector2(0.5, 0.5)` p/ ocupar ~1 tile, dragão/golem
em 1.0 (2 tiles, boss). Personagem 48×64 em escala 1.0.

## Regenerar
`python3 _gerar_assets.py` (precisa da folha de monstros em
`../../media-generation-folha-de-sprites-pixel-art-2d-0-*.webp`). Determinístico
(seeds fixas) — regerar sobrescreve os PNGs iguais.

## Limitações honestas
- Monstros/personagens são **frame único de frente** (sem animação de andar/
  atacar nem 4 direções). Andar = bobbing/flip no código, ou gerar frames depois.
- Personagens procedurais são simples (grade 24×32 ampliada ×2), bem abaixo do
  detalhe dos monstros recortados — placeholder digno, não arte final.
- Tiles são chão puro: sem bordas de transição entre biomas, sem objetos
  (árvore, casa, fonte) — isso é outra entrega se pedirem.
- `agua` é opaca (código pode aplicar `modulate.a` p/ transparência).
- Não testado dentro do Godot (só PNGs validados: 53 arquivos, dimensões e
  alpha conferidos por script + preview olhado). Import `.import` o Godot gera
  na primeira abertura do projeto.
