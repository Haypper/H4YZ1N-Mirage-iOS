# H4 Miragem v5 — reconstrução modular + WebSocket
## Preservado
- Original v4 intacto em `original-v4/index.html` (+SHA256.txt), nada removido.
- SwiftUI+WKWebView, Three.js r128, mapa 260x190, casas/interiores, classes, inventário, mercado, quests etc. da v4.
## Modularização (build.py concatena na ordem original -> index.html do IPA)
- src/engine/three-r128.js, src/engine/engine3d.js
- src/assets/assets.js (sprites Blender + texturas CC0)
- src/world/world.js, src/ui/ui-core.js
- src/player/player-combat-creatures.js
- src/systems/mmo-systems.js
- src/multiplayer/client-ws.js (novo)
## Multiplayer real
- server/ws_server.py: WebSocket stdlib, SQLite, conta PBKDF2, personagem/inventário/ouro persistentes,
  movimento anti-velocidade, combate/loot/XP autoritativos, chat, guild/party, snapshot por proximidade (60 tiles), respawn.
- Cliente: botão 🌐 Online, login/registro, jogadores remotos renderizados em 3D, chat global, move 5Hz.
- PENDÊNCIA HONESTA: hospedar em WSS público (VPS/Caddy/Cloudflare Tunnel). Sem host, online não conecta; offline completo segue.
## Testes
- node --check client-ws/mmo-systems OK; py_compile OK; build.py OK.
- WS local 2 clientes: registro, welcome, snapshot vendo os 2, chat, movimento ilegal recusado na fila. OK.
- IPA: GitHub Actions macOS, sem assinatura p/ ESign. Não testado no iPhone.
