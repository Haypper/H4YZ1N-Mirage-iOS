# H4 Reinos da Miragem — Auditoria + MMORPG v4.0.0

## Auditoria do existente (v3.1.0, preservado)
- Engine: Three.js r128 embutido offline, single-file `index.html` (~1,35 MB), casca iOS SwiftUI/WKWebView (`iOS/main.swift`), IPA sem assinatura via GitHub Actions macOS.
- Funcionando e mantido: mapa 260×190, cidade/biomas, 46 casas 3D com interiores/baús, NPCs (missão/loja/cura/guardas), 8 tipos de criatura + dragão, combate/magia/poção, drops, loja, XP/nível/ouro, minimapa, dia/noite, AF até 16x, sprites Blender, texturas Poly Haven CC0, teclado/toque/controle Xbox, save `localStorage h4miragem2`.
- Incompleto/ausente antes: classes, inventário/equipamentos, quests além da principal, mercado/banco, social, chat, PvP, clima, portais, servidor/multiplayer real, respawn de criaturas, conquistas.
- Limites iOS: WKWebView, sem JIT, save local some se apagar app, online exige servidor HTTPS hospedado (não existe host público ainda).

## Implementado na v4 (real, testado)
- Personagem: nome, 6 classes (Guerreiro/Cavaleiro/Arqueiro/Mago/Druida/Paladino) com HP/MP/dano próprios, cor, título. Save antigo migrado sem apagar progresso.
- Habilidades: 3 por classe (teclas 1/2/3 + barra de toque), MP/recarga, AoE, cura, escudo, buff, veneno/queimadura/atordoamento, crítico, alvo (Tab/🎯) com frame de HP, ataque à distância p/ Arqueiro/Mago.
- Inventário/equipamentos: mochila com peso/capacidade, 7 slots (arma/elmo/armadura/calça/botas/escudo/anel/amuleto), equipar muda dano/HP/MP de verdade, usar/vender, loot por criatura, árvore de habilidades (ponto por nível).
- Economia: mercado com preço variando por dia, banco protegido da morte, venda, troca com NPC.
- Quests: diária/semanal/caças/exploração com entrega e recompensa, conquistas, ranking local, histórico de mortes, tela de morte.
- Mundo: portais/teleporte p/ 10 regiões, masmorra do vulcão com elites, clima (sol/chuva/neblina com partículas e fog), coordenadas, regiões descobertas, dragão fase 2 enfurecido, respawn de criaturas em 30s.
- Social offline rotulado: party de até 3 NPCs que seguem e atacam, guild local, amigos, chat local com resposta NPC, PvP arena vs NPC com recompensa.
- Áudio/qualidade: volume de efeitos, qualidade alta/leve (pixelRatio/sombras).
- Servidor: `server/server.py` (Python stdlib, SQLite) com /health /players /move /chat, validação de velocidade/mapa, cliente no jogo (⚙️ > Servidor) sincronizando posição/chat quando conectado.

## Fases seguintes / pendências servidor (honesto)
1. Hospedar servidor em HTTPS público (VPS/Cloudflare Tunnel) — sem isso não há jogadores reais simultâneos; party/guild/chat atuais são NPCs locais, rotulados no jogo.
2. Contas com senha (hash), personagens no servidor, inventário/economia server-authoritative, anti-duplicação.
3. Sincronização de outros jogadores no mapa 3D (hoje cliente envia posição/chat; falta renderizar remotos), PvP jogador vs jogador, guild/party reais, mercado entre jogadores.
4. Mais conteúdo: cavernas com andares, novas classes desbloqueáveis, montarias, casas de jogador.
- Estimativa: hospedagem + contas + remotos = dias de versões, não uma compilação.

## Testes executados
- `node --check` nos 3 scripts do index.html: OK.
- Teste lógico headless do overlay (criar mago, equipar/desequipar, skill, quest, banco, mercado, party, duelo): todos passaram.
- Servidor local: /health, /move válido, /move velocidade ilegal recusado, /chat, /players: OK.
- Não testado no iPhone do Felipe (FPS/toque) — pedir teste.
