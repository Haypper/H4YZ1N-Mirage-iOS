#!/bin/bash
# H4 Miragem Godot nativo (Felipe revogou a parada e mandou voltar pro Godot).
set -euo pipefail
cd "$(dirname "$0")/.."
bash godot/tools/build_ios.sh
# v10.2.0 HUD classico + cura + casas entraveis + mapa denso (IPA leve)

# disparo build v10 integracao (tentativa 2)
# disparo build v10 integracao (tentativa 3: icones spotlight/settings/notification)

# v10.3.0 minimapa detalhado (casinhas/ruas/muralha) + mapa grande NPC/hunt
# v11.0.0 vocacoes/loja/quests/casa/guild/party/audio/sprites
# v12.0.0 Blender: todos sprites/modelos (jogador/NPCs/36 monstros/icones/tiles/decor/casa/fonte/interior)
# v13.0.0 pixel-art personagens/NPCs estilo classico + 12 cidades + 30 NPCs trade/quest

# v13.1.0 animacao andar sem cortar: sprite inteiro + passo sincronizado

# v14.0.0 18 cidades NPCs/quests + mapa arrastavel/marcador/hunts-respawn

# v14.1.0 mapa rapido: bake em fatias+cache, botoes grandes, sem travar

# v15.0.0 cidades subterraneas z8-15 NPCs/quests + mapa base sem preto + catalogo 1978 itens

# v16.0.0 modelos unicos por item + pause/config qualidade/HUD + analogico corrigido

# v17.0.0 segurar inspeciona item + arrastar p/ chao dropa + loja NPC inspeciona

# v17.1.0 mochila abre/equipa/dropa (container com conteudo)
# v18.0.0 som/bosses/dungeons/montarias/PvP arena offline/polimento
# v19.0.0 online completo: login/personagens PvP-PvE/amigos/party/troca/casas/perfil/guildas/leilao/correio/ranking/eventos/conquistas/loja/admin+site sincronizado
# v20.0.0 mundo LAN nome/ID amigo entra pelo Wi-Fi (descoberta+chat+PvP LAN)
# disparo build v20 LAN (tentativa 2)

# v21.0.0 somente LAN: servidor URL/login/painel online removidos
