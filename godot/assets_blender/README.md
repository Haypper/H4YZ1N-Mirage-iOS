# H4 Miragem — sprites/modelos Blender
© H4YZ1N · @xzfelipezs

Todos os sprites do jogo sao modelados e renderizados no Blender
(`gerar_blender.py`, Cycles CPU headless, fundo transparente):
jogador (4 direcoes x 4 frames + idle/attack), 8 NPCs, 36 monstros
(+ frame B de animacao), 10 icones, tiles de todos os biomas
(incl. telhado/parede/montanha/arvore/escadas/muralha/ponte/gelo),
decor (flor/tufo/pedra/arbusto/cogumelo/cristal/caixa/tronco/barril/
arvore/pinheiro/poste/banco/estandarte/canteiro/cerca/placa),
props (fonte/barraca/poco), casa inteira e interior
(cama/bau/lareira/mesa/prateleira/tapete).

Regenerar: `blender -b --factory-startup -noaudio --python gerar_blender.py`
(um so: `-- --so monstros/lobo`). Saida em `../assets_pixel/`, mesmos
nomes do manifest — o main.gd carrega sem mudanca de caminho.
`h4-miragem-modelos.blend` = cena-vitrine com os modelos.
