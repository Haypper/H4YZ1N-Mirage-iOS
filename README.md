# H4 Reinos da Miragem
RPG 3D original (Three.js embutido, offline, filtro anisotrópico nas texturas) refeito por H4YZ1N (@xzfelipezs), inspirado no estilo clássico de tile RPG online. **Não é o Mirage Realms** e não usa assets/código dele.
- Mapa gigante original 260×190: cidade central, distritos, porto, deserto, neve, pântano, floresta, montanhas, lago e vulcão (referência só de escala, sem assets de terceiros)
- Personagens/itens modelados no Blender (atlas de sprites) + texturas Poly Haven CC0 com filtro anisotrópico; drops coletáveis e loja com ícones (ver CREDITS.txt)
- Jogar: `index.html` (teclado, toque, controle Xbox)
- iOS: IPA sem assinatura via Actions (assinar no ESign)
- Xbox One S DevMode: pacote via Actions (Device Portal > Add > .appx + Dependencies + .cer)
- v3.0.0: mapa, casas e interiores tudo em 3D — entrar nas casas pela porta (mesa, cama, lareira, estante, baú com ouro), câmera arrastável, sombras, dia/noite

- v4.0.0 MMORPG: classes/habilidades, inventário/equipamentos, mercado/banco, quests diária/semanal, party NPC, guild/chat locais, PvP arena, portais, clima, masmorra, servidor opcional em `server/server.py` (online real só hospedando HTTPS). Auditoria em `AUDITORIA-MMORPG.md`
