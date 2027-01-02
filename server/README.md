# H4 Miragem — Servidor Online + Admin

Servidor do modo online do H4 Miragem. **Python 3 stdlib somente** (`http.server` + `sqlite3`),
sem nenhuma dependência. Senha com PBKDF2, token de sessão com `secrets`, banco SQLite
`h4miragem.db` criado sozinho ao lado do `server.py`.

## Rodar local

```bash
cd server
H4_ADMIN_TOKEN=um-segredo-forte PORT=8765 python3 server.py
# status:  http://localhost:8765/api/status
# admin:   http://localhost:8765/admin   (login com o H4_ADMIN_TOKEN)
```

Variáveis de ambiente:

| Variável | Padrão | O que é |
|---|---|---|
| `PORT` | `8765` | Porta HTTP |
| `H4_ADMIN_TOKEN` | — (obrigatória p/ admin) | Token do painel/rotas `/api/admin/*` (header `X-Admin-Token`) |
| `H4_DB` | `server/h4miragem.db` | Caminho do banco SQLite |

## Deploy

### Render (grátis p/ testar)
1. Suba a pasta `server/` num repo do GitHub.
2. Render → **New → Web Service** → conecte o repo, Root Directory = `server`.
3. Build Command: *(vazio)* · Start Command: `python3 server.py`
4. Environment: `H4_ADMIN_TOKEN=<segredo>` (o `PORT` o Render injeta sozinho).
5. ⚠️ No plano grátis o disco é efêmero: o `h4miragem.db` **zera a cada deploy/restart**.
   Pra valer, adicione um **Persistent Disk** montado em `/data` e `H4_DB=/data/h4miragem.db`,
   ou use o backup do painel (`GET /api/admin/backup`) com frequência.

### Railway
1. **New Project → Deploy from GitHub**, Root Directory = `server` (ele lê o `Procfile`).
2. Variables: `H4_ADMIN_TOKEN=<segredo>`; pra persistir, adicione um **Volume** em `/data`
   e `H4_DB=/data/h4miragem.db`.

### VPS (qualquer Linux)
```bash
sudo apt install -y python3
git clone <repo> && cd <repo>/server
H4_ADMIN_TOKEN=um-segredo-forte PORT=8765 nohup python3 server.py > servidor.log 2>&1 &
```
Pra ficar de pé sempre, use um serviço systemd apontando pro mesmo comando e um proxy
HTTPS (Caddy/Nginx) na frente — o cliente Godot/site deve falar **HTTPS** em produção.

### Docker
```bash
docker build -t h4-miragem-server server/
docker run -d -p 8765:8765 -e H4_ADMIN_TOKEN=um-segredo-forte \
  -v h4dados:/data -e H4_DB=/data/h4miragem.db h4-miragem-server
```

## Contrato de API (cliente Godot + site)

Base configurável no cliente. JSON. Auth: `Authorization: Bearer <token>`.
Erros: `{"erro": "..."}` com status certo (400/401/403/404/409). CORS `*` liberado.

| Rota | Descrição |
|---|---|
| `POST /api/register` `{usuario,email,senha}` | → `{token,usuario:{id,usuario,email}}` |
| `POST /api/login` `{usuario_ou_email,senha}` | idem |
| `GET /api/me` | → `{usuario,personagens:[...]}` |
| `POST /api/personagens` `{nick,mundo:"pvp"\|"pve",classe,roupa:{cor_cabelo,cor_roupa,cor_calca,estilo}}` | cria (id único `H4-XXXXXX`, ouro inicial **500**, inventário inicial) |
| `GET /api/personagens` | personagens da conta |
| `POST /api/entrar` `{personagem_id}` | → `{personagem,mundo_estado}` e marca online |
| `POST /api/sair` | marca offline (extra) |
| `POST /api/posicao` `{x,y,z,hp,mp,nivel,xp,ouro}` | anti-cheat: teleporte > 12 tiles/s → 400 + flag registrada |
| `GET /api/mundo?mundo=pvp\|pve` | → `{online:[...],chat:[...],eventos:[...]}` |
| `POST /api/chat` `{canal,texto}` | chat (global etc.) |
| `GET/POST /api/amigos`, `POST /api/amigos/aceitar` `{de_id}` | amigos por nick/id |
| `POST /api/party/criar` · `/convidar` `{nick_ou_id}` · `/aceitar` | party |
| `POST /api/party/xp` `{inimigo,xp,participantes:[ids],dano:{id:valor}}` | divide XP só entre online, a ≤15 tiles e com dano > 0 → `{distribuido:{id:xp}}` |
| `POST /api/troca/propor` `{para_id,oferece:[{item,qtd}],pede:[{item,qtd}],ouro}` · `/aceitar` `{troca_id}` · `GET /api/troca` | troca de itens/ouro (servidor valida inventário) |
| `GET /api/casas?mundo=` | 20 casas/mundo geradas deterministicamente (preço por tamanho: pequena 300, média 800, grande 2000, mansão 5000) |
| `POST /api/casas/{id}/lance` `{valor}` · `/comprar` · `/vender` `{preco}` · `/transferir` `{para_nick_ou_id}` | compra paga o maior entre preço e seu lance |
| `POST /api/casas/{id}/permissoes` `{nick_ou_id,abrir_porta,pegar_itens,abrir_bau,total}` · `/kick` · `/banir` · `/porta` `{aberta}` | porta só dono/autorizado e não banido |
| `GET /api/perfil/{id_ou_nick}` | inspecionar personagem |
| `POST /api/reportar` `{alvo_id,motivo,detalhe}` · `POST /api/bloquear` `{alvo_id}` | moderação do jogador |
| `POST/GET /api/guildas`, `POST /api/guildas/entrar` `{nome}` | guildas |
| `GET/POST /api/leilao`, `POST /api/leilao/{id}/comprar` | leilão de itens |
| `GET/POST /api/correio` `{para_nick_ou_id,assunto,texto,ouro}` | correio (ouro sai de quem envia, entra em quem recebe) |
| `GET /api/ranking?mundo=` · `/api/eventos` · `/api/conquistas` | ranking/eventos/conquistas |
| `GET /api/loja-cosmetica` · `POST /api/loja-cosmetica/comprar` `{item_id}` | loja cosmética (ouro do jogo) |
| `GET /api/status` | → `{ok,versao,online_pvp,online_pve,temporada}` (site usa) |
| `GET /admin` | painel administrador HTML (PT-BR, escuro/dourado) |
| Admin (`X-Admin-Token`): `GET /api/admin/resumo` · `/jogadores` · `/reports` · `/backup` (baixa JSON, sem hash de senha) | |
| Admin: `POST /api/admin/banir` `{personagem_id,motivo}` · `/desbanir` · `/evento` `{titulo,texto}` · `/temporada` `{nome}` | |

### Decisões que o cliente precisa saber
- **Ouro e inventário são do servidor.** O `ouro` enviado em `/api/posicao` é ignorado
  (senão qualquer cliente se dá ouro); troca/leilão/correio/casa/loja mexem no ouro real.
  `xp`/`nivel` em `/api/posicao` só sobem, nunca descem.
- Sem `/api/entrar`, as rotas de jogo usam o **primeiro personagem da conta** (fallback).
- Anti-cheat de posição tem folga de burst de 12 tiles (polling rápido não pune);
  acima disso, > 12 tiles/s = rejeitado e flag gravada (visível no admin).
- Nick é único global; personagem banido recebe 403 em qualquer rota de jogo.

## Teste

```bash
python3 tests/test_server.py
```
Sobe o servidor numa porta livre com banco temporário e testa ponta a ponta:
register/login, personagens PvP/PvE, amigos, party XP dividido, troca,
casa (lance/compra/permissão/porta/kick/banir/revenda), perfil/report/block,
guilda, leilão, correio, ranking, loja, admin (resumo/reports/evento/temporada/
backup/ban) e anti-cheat de teleporte. **57 checks** na v1.0.0.

© H4YZ1N · @XzFelipeZs
