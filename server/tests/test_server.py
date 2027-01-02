#!/usr/bin/env python3
"""Teste de integracao do servidor H4 Miragem. Roda: python3 tests/test_server.py"""
import json, os, socket, subprocess, sys, tempfile, time, urllib.request, urllib.error

AQUI = os.path.dirname(os.path.abspath(__file__))
SERVER = os.path.join(AQUI, "..", "server.py")
checks = 0

def ok(cond, nome):
    global checks
    checks += 1
    if not cond:
        print(f"FALHOU: {nome}"); sys.exit(1)
    print(f"  ok {checks:02d} - {nome}")

def porta_livre():
    s = socket.socket(); s.bind(("127.0.0.1", 0)); p = s.getsockname()[1]; s.close(); return p

def main():
    porta = porta_livre()
    base = f"http://127.0.0.1:{porta}"
    tmp = tempfile.mkdtemp(prefix="h4teste-")
    env = {**os.environ, "PORT": str(porta), "H4_ADMIN_TOKEN": "token-admin-teste",
           "H4_DB": os.path.join(tmp, "teste.db")}
    proc = subprocess.Popen([sys.executable, SERVER], env=env,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    def req(metodo, path, body=None, token=None, admin=None):
        r = urllib.request.Request(base + path, method=metodo,
            data=json.dumps(body).encode() if body is not None else None,
            headers={"Content-Type": "application/json",
                     **({"Authorization": f"Bearer {token}"} if token else {}),
                     **({"X-Admin-Token": admin} if admin else {})})
        try:
            with urllib.request.urlopen(r, timeout=5) as resp:
                return resp.status, json.loads(resp.read() or b"{}")
        except urllib.error.HTTPError as e:
            return e.code, json.loads(e.read() or b"{}")
    try:
        for _ in range(50):
            try:
                st, d = req("GET", "/api/status")
                if st == 200: break
            except Exception: time.sleep(0.1)
        ok(d["ok"] and d["online_pvp"] == 0, f"status no ar (porta {porta}, versao {d['versao']})")

        # auth
        st, a = req("POST", "/api/register", {"usuario": "felipe", "email": "f@exemplo.com", "senha": "senha123"})
        ok(st == 200 and a["token"] and a["usuario"]["usuario"] == "felipe", "register usuario A")
        st, b = req("POST", "/api/register", {"usuario": "amigo", "email": "a@exemplo.com", "senha": "senha456"})
        ok(st == 200 and b["token"], "register usuario B")
        st, _ = req("POST", "/api/register", {"usuario": "felipe", "email": "outro@exemplo.com", "senha": "senha123"})
        ok(st == 409, "register duplicado -> 409")
        st, _ = req("POST", "/api/login", {"usuario_ou_email": "felipe", "senha": "errada"})
        ok(st == 401, "login senha errada -> 401")
        st, login = req("POST", "/api/login", {"usuario_ou_email": "f@exemplo.com", "senha": "senha123"})
        ok(st == 200 and login["token"], "login por email")
        ta, tb = a["token"], b["token"]

        # personagens pvp + pve
        roupa = {"cor_cabelo": "#111111", "cor_roupa": "#aa0000", "cor_calca": "#0000aa", "estilo": "guerreiro"}
        st, pa = req("POST", "/api/personagens", {"nick": "HeroiA", "mundo": "pvp", "classe": "cavaleiro", "roupa": roupa}, ta)
        ok(st == 201 and pa["id"].startswith("H4-") and pa["ouro"] == 500 and pa["roupa"]["cor_roupa"] == "#aa0000",
           f"personagem PvP criado {pa['id']} ouro inicial 500")
        st, pb = req("POST", "/api/personagens", {"nick": "HeroiB", "mundo": "pvp", "classe": "mago", "roupa": roupa}, tb)
        ok(st == 201 and pb["id"] != pa["id"], f"personagem B criado {pb['id']}")
        st, pve = req("POST", "/api/personagens", {"nick": "HeroiPve", "mundo": "pve", "classe": "arqueiro", "roupa": roupa}, ta)
        ok(st == 201 and pve["mundo"] == "pve", "personagem PvE criado")
        st, _ = req("POST", "/api/personagens", {"nick": "HeroiA", "mundo": "pve", "classe": "mago", "roupa": roupa}, tb)
        ok(st == 409, "nick duplicado -> 409")
        st, me = req("GET", "/api/me", token=ta)
        ok(st == 200 and len(me["personagens"]) == 2, "/api/me lista 2 personagens de A")
        st, ent = req("POST", "/api/entrar", {"personagem_id": pa["id"]}, ta)
        ok(st == 200 and ent["personagem"]["online"], "A entrou no mundo")
        st, _ = req("POST", "/api/entrar", {"personagem_id": pb["id"]}, tb)
        ok(st == 200, "B entrou no mundo")

        # posicao + anti-cheat
        st, d = req("POST", "/api/posicao", {"x": 513, "y": 512, "z": 7, "hp": 100, "mp": 50}, ta)
        ok(st == 200, "posicao normal aceita")
        st, d = req("POST", "/api/posicao", {"x": 900, "y": 900, "z": 7}, ta)
        ok(st == 400 and d.get("flag"), "anti-cheat: teleporte rejeitado com flag")
        st, d = req("POST", "/api/chat", {"canal": "global", "texto": "salve!"}, ta)
        ok(st == 201, "chat global enviado")
        st, mundo = req("GET", "/api/mundo?mundo=pvp", token=tb)
        ok(len(mundo["online"]) == 2 and mundo["chat"][-1]["texto"] == "salve!", "mundo: 2 online + chat")

        # amigos
        st, _ = req("POST", "/api/amigos", {"nick_ou_id": "HeroiB"}, ta)
        ok(st == 201, "pedido de amizade por nick")
        st, _ = req("POST", "/api/amigos/aceitar", {"de_id": pa["id"]}, tb)
        ok(st == 200, "amizade aceita")
        st, amigos = req("GET", "/api/amigos", token=ta)
        ok(len(amigos["amigos"]) == 1 and amigos["amigos"][0]["nick"] == "HeroiB", "lista de amigos")

        # party + XP dividido (so quem deu dano, perto, online)
        st, party = req("POST", "/api/party/criar", {}, ta)
        ok(st == 201 and party["party_id"], "party criada")
        req("POST", "/api/party/convidar", {"nick_ou_id": pb["id"]}, ta)
        st, aceita = req("POST", "/api/party/aceitar", {}, tb)
        ok(st == 200 and len(aceita["membros"]) == 2, "party com 2 membros")
        req("POST", "/api/posicao", {"x": 516, "y": 512, "z": 7}, tb)  # perto de A (513,512)
        st, xp = req("POST", "/api/party/xp", {"inimigo": "orc", "xp": 100,
                     "participantes": [pa["id"], pb["id"]], "dano": {pa["id"]: 60, pb["id"]: 40}}, ta)
        ok(st == 200 and xp["distribuido"] == {pa["id"]: 50, pb["id"]: 50}, f"party XP 100 dividido 50/50: {xp['distribuido']}")
        st, xp2 = req("POST", "/api/party/xp", {"inimigo": "slime", "xp": 90,
                      "participantes": [pa["id"], pb["id"]], "dano": {pa["id"]: 90, pb["id"]: 0}}, ta)
        ok(xp2["distribuido"] == {pa["id"]: 90}, "sem dano = sem XP")

        # troca de itens + ouro
        st, troca = req("POST", "/api/troca/propor",
                        {"para_id": pb["id"], "oferece": [{"item": "pocao-de-vida", "qtd": 2}],
                         "pede": [{"item": "pao", "qtd": 1}], "ouro": 50}, ta)
        ok(st == 201, "troca proposta")
        st, aceita = req("POST", "/api/troca/aceitar", {"troca_id": troca["troca_id"]}, tb)
        inv_b = {i["item"]: i["qtd"] for i in aceita["personagem"]["inventario"]}
        ok(st == 200 and inv_b["pocao-de-vida"] == 7 and inv_b["pao"] == 2 and aceita["personagem"]["ouro"] == 550,
           f"troca aceita: B pocao=7 pao=2 ouro=550")

        # casas: lance, compra, permissao, porta, kick, banir, vender
        st, casas = req("GET", "/api/casas?mundo=pvp", token=ta)
        casa = casas["casas"][0]
        ok(len(casas["casas"]) == 20 and casa["dono"] is None and casa["porta_fechada"],
           f"20 casas PvP geradas, {casa['id']} preco {casa['preco']}")
        st, d = req("POST", f"/api/casas/{casa['id']}/lance", {"valor": 350}, ta)
        ok(st == 200 and d["casa"]["lance_atual"] == 350 and d["casa"]["lance_por"] == pa["id"], "lance de 350 registrado")
        st, d = req("POST", f"/api/casas/{casa['id']}/comprar", {}, ta)
        ok(st == 200 and d["casa"]["dono"] == pa["id"] and d["personagem"]["ouro"] == 100,
           "casa comprada pelo lance (450-350=100 de ouro)")
        st, _ = req("POST", f"/api/casas/{casa['id']}/porta", {"aberta": True}, tb)
        ok(st == 403, "sem permissao nao abre a porta")
        req("POST", f"/api/casas/{casa['id']}/permissoes",
            {"nick_ou_id": "HeroiB", "abrir_porta": True, "pegar_itens": False, "abrir_bau": True, "total": False}, ta)
        st, d = req("POST", f"/api/casas/{casa['id']}/porta", {"aberta": True}, tb)
        ok(st == 200 and not d["casa"]["porta_fechada"], "amigo autorizado abriu a porta")
        req("POST", f"/api/casas/{casa['id']}/kick", {"nick_ou_id": pb["id"]}, ta)
        st, _ = req("POST", f"/api/casas/{casa['id']}/porta", {"aberta": False}, tb)
        ok(st == 403, "kick removeu a permissao")
        req("POST", f"/api/casas/{casa['id']}/permissoes", {"nick_ou_id": pb["id"], "total": True}, ta)
        req("POST", f"/api/casas/{casa['id']}/banir", {"nick_ou_id": pb["id"]}, ta)
        st, _ = req("POST", f"/api/casas/{casa['id']}/porta", {"aberta": False}, tb)
        ok(st == 403, "banido da casa nao abre a porta")
        req("POST", f"/api/casas/{casa['id']}/vender", {"preco": 400}, ta)
        st, d = req("POST", f"/api/casas/{casa['id']}/comprar", {}, tb)
        ok(st == 200 and d["casa"]["dono"] == pb["id"], "B comprou a casa revendida por 400")

        # perfil / report / block
        st, perfil = req("GET", "/api/perfil/HeroiA", token=tb)
        ok(st == 200 and perfil["id"] == pa["id"] and perfil["online"], "perfil por nick")
        st, _ = req("POST", "/api/reportar", {"alvo_id": pa["id"], "motivo": "ofensa", "detalhe": "chat"}, tb)
        ok(st == 201, "report registrado")
        st, _ = req("POST", "/api/bloquear", {"alvo_id": pa["id"]}, tb)
        st2, amigos = req("GET", "/api/amigos", token=tb)
        ok(st == 200 and amigos["amigos"] == [], "bloquear removeu a amizade")

        # guilda, leilao, correio, ranking, loja, conquistas
        st, g = req("POST", "/api/guildas", {"nome": "Lendas H4"}, ta)
        ok(st == 201, "guilda criada")
        st, _ = req("POST", "/api/guildas/entrar", {"nome": "Lendas H4"}, tb)
        st2, gs = req("GET", "/api/guildas", token=ta)
        ok(st == 200 and gs["guildas"][0]["membros"] == 2, "guilda com 2 membros")
        st, leilao = req("POST", "/api/leilao", {"item": "pocao-de-vida", "qtd": 1, "preco": 40}, ta)
        ok(st == 201, "item anunciado no leilao")
        st, compra = req("POST", f"/api/leilao/{leilao['leilao_id']}/comprar", {}, tb)
        ok(st == 200 and compra["preco"] == 40, "leilao comprado por 40")
        st, _ = req("POST", "/api/correio",
                    {"para_nick_ou_id": "HeroiB", "assunto": "oi", "texto": "toma 10", "ouro": 10}, ta)
        st2, correio = req("GET", "/api/correio", token=tb)
        ok(st == 201 and correio["correio"][0]["ouro"] == 10, "correio com ouro entregue")
        st, ranking = req("GET", "/api/ranking?mundo=pvp", token=ta)
        ok(st == 200 and ranking["ranking"][0]["nick"] == "HeroiA", "ranking PvP (A na frente pelo XP)")
        st, eventos = req("GET", "/api/eventos", token=ta)
        ok(st == 200 and len(eventos["eventos"]) >= 1, "eventos listados")
        st, conquistas = req("GET", "/api/conquistas", token=ta)
        ok(any(c["desbloqueada"] for c in conquistas["conquistas"]), "conquistas desbloqueadas")
        st, loja = req("GET", "/api/loja-cosmetica", token=ta)
        ok(st == 200 and len(loja["loja"]) == 6, "loja cosmetica com 6 itens")
        st, compra = req("POST", "/api/loja-cosmetica/comprar", {"item_id": "capa-dourada"}, ta)
        ok(st == 200 and compra["ouro"] == loja["ouro"] - 300, f"cosmetico comprado (ouro {loja['ouro']}->{compra['ouro']})")

        # admin
        st, _ = req("GET", "/api/admin/resumo")
        ok(st == 401, "admin sem token -> 401")
        adm = "token-admin-teste"
        st, resumo = req("GET", "/api/admin/resumo", admin=adm)
        ok(st == 200 and resumo["usuarios"] == 2 and resumo["personagens"] == 3 and resumo["reports"] == 1
           and resumo["flags_anti_cheat"] == 1, f"admin resumo: {resumo}")
        st, jogadores = req("GET", "/api/admin/jogadores", admin=adm)
        ok(st == 200 and len(jogadores["jogadores"]) == 3, "admin lista jogadores")
        st, reports = req("GET", "/api/admin/reports", admin=adm)
        ok(st == 200 and reports["reports"][0]["motivo"] == "ofensa", "admin ve reports")
        st, _ = req("POST", "/api/admin/evento", {"titulo": "Invasao Orc", "texto": "Hoje as 20h"}, admin=adm)
        ok(st == 201, "admin publicou evento")
        st, _ = req("POST", "/api/admin/temporada", {"nome": "Temporada 2"}, admin=adm)
        st2, status = req("GET", "/api/status")
        ok(st == 200 and status["temporada"] == "Temporada 2" and status["online_pvp"] == 2,
           "status reflete temporada + online")
        st, backup = req("GET", "/api/admin/backup", admin=adm)
        ok(st == 200 and len(backup["tabelas"]["personagens"]) == 3
           and "senha_hash" not in backup["tabelas"]["usuarios"][0], "backup JSON sem hash de senha")
        st, _ = req("POST", "/api/admin/banir", {"personagem_id": pb["id"], "motivo": "teste"}, admin=adm)
        st2, _ = req("POST", "/api/posicao", {"x": 517, "y": 512, "z": 7}, tb)
        ok(st == 200 and st2 == 403, "banido nao joga (403)")
        st, _ = req("POST", "/api/admin/desbanir", {"personagem_id": pb["id"]}, admin=adm)
        ok(st == 200, "desbanido")

        # painel admin HTML + CORS
        with urllib.request.urlopen(base + "/admin", timeout=5) as resp:
            html = resp.read().decode()
        ok("Painel Administrador" in html and "Banir" in html, "GET /admin entrega painel HTML")
        print(f"\nTODOS OS {checks} CHECKS PASSARAM")
    finally:
        proc.terminate()
        try: proc.wait(timeout=5)
        except Exception: proc.kill()

if __name__ == "__main__":
    main()
