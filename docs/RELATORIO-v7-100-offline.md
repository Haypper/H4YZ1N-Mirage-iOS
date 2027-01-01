# H4 Miragem v7.0 — máximo offline (~100% do offline)

Preservado: tudo da v6 (mapa 260×190 3D, 46 casas/interiores, classes, inventário,
mercado/banco, quests, party/guild/chat NPC rotulados, eventos, forja, profissões,
torre, pet/montaria, leilão NPC, facções, casa própria, títulos, chefe mundial).
Nada removido; save antigo preservado (novo estado em `P.v7`).

## Novo na v7 (botão 🌌 Lenda)
- 🕳️ Masmorra procedural: andares infinitos de elites, recompensa por andar, recorde.
- 👑 Boss Rush: 5 chefes seguidos (Nv 5+), recompensa crescente, recorde.
- 📖 Codex de criaturas (abates reais via hook de dano) + caçadas com resgate.
- ✨ Encantamentos dano/vida/mana (máx 10 cada, cristais+ouro).
- 🎖️ Especialização Brutal/Guardião/Arcano (troca remove bônus antigo, 500 ouro).
- ⭐ Paragon: pontos comprados e gastos em dano/vida/mana.
- 🍲 Culinária/alquimia: buffs de dano com tempo real (expira offline também).
- 🧭 Exploração: descoberta das 10 regiões com recompensa + bônus total.
- 🗺️ Mapa do tesouro: comprar, ir ao X perto da região, cavar.
- 📬 Correio diário: encomenda entre regiões com prêmio.
- 💹 Investimento com juros diários de 5% (máx 500).
- 🎲 Minigames: Memória das Runas (diário) e Corrida das Regiões (checkpoints+recorde).
- 🏆 Conquistas v7 resgatáveis.
- ⚙️ Dificuldade Normal/Pesadelo/Inferno (HP de spawn + ouro extra por abate),
  auto-poção abaixo de 30% HP, fonte grande.
- 💾 Backup de save exportar/importar por código.

## Testes
- `node --check src/systems/expansao-v7.js` OK.
- `node tests/teste-v7.js`: 23 verificações OK.
- `node tests/teste-v6.js`: 12 verificações OK (regressão).
- `python3 build.py`: index.html gerado com módulo v7.
- IPA: GitHub Actions macOS, sem assinatura p/ ESign. Não testado no iPhone.

## Pendência honesta — servidor
Multiplayer com jogadores reais NÃO está no ar: o servidor autoritativo
(`server/ws_server.py`, WebSocket+SQLite) e o cliente no jogo existem e foram
testados localmente com 2 clientes, mas falta hospedar em WSS público
(VPS/Caddy/Cloudflare Tunnel) e apontar o cliente pra esse endereço.
Sem host, o online não conecta; party/guild/chat seguem NPCs locais rotulados.
Os ~100% aqui são do offline; online real é a única pendência estrutural.
