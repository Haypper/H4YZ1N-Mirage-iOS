#!/usr/bin/env python3
"""H4 Miragem — servidor online + admin. Python 3 stdlib somente.

Uso:  PORT=8765 H4_ADMIN_TOKEN=segredo python3 server.py
Banco: h4miragem.db ao lado deste arquivo (cria sozinho; H4_DB sobrescreve).
Contrato de API: ver README.md.
"""
import hashlib, hmac, json, math, os, re, secrets, sqlite3, threading, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, parse_qs, unquote

BASE = os.path.dirname(os.path.abspath(__file__))
DB_PATH = os.environ.get("H4_DB", os.path.join(BASE, "h4miragem.db"))
VERSAO = "1.0.0"
LOCK = threading.RLock()

LOJA = [
    {"id": "capa-dourada", "nome": "Capa Dourada", "preco": 300, "tipo": "capa"},
    {"id": "aura-fogo", "nome": "Aura de Fogo", "preco": 500, "tipo": "aura"},
    {"id": "montaria-lobo", "nome": "Montaria Lobo Cinzento", "preco": 1200, "tipo": "montaria"},
    {"id": "titulo-lenda", "nome": "Título: Lenda Viva", "preco": 800, "tipo": "titulo"},
    {"id": "roupa-real", "nome": "Roupa Real Roxa", "preco": 450, "tipo": "roupa"},
    {"id": "pet-dragaozinho", "nome": "Pet Dragãozinho", "preco": 900, "tipo": "pet"},
]
CONQUISTAS_CATALOGO = [
    {"id": "primeiros-passos", "nome": "Primeiros Passos", "descricao": "Criar um personagem"},
    {"id": "primeira-casa", "nome": "Lar Doce Lar", "descricao": "Comprar uma casa"},
    {"id": "em-familia", "nome": "Em Família", "descricao": "Entrar ou criar uma guilda"},
    {"id": "comerciante", "nome": "Comerciante", "descricao": "Vender/comprar no leilão ou trocar itens"},
    {"id": "nivel-10", "nome": "Veterano", "descricao": "Alcançar o nível 10"},
    {"id": "social", "nome": "Social", "descricao": "Fazer um amigo"},
]

SCHEMA = """
CREATE TABLE IF NOT EXISTS usuarios(id INTEGER PRIMARY KEY AUTOINCREMENT, usuario TEXT UNIQUE COLLATE NOCASE,
 email TEXT UNIQUE COLLATE NOCASE, senha_hash TEXT, salt TEXT, criado REAL);
CREATE TABLE IF NOT EXISTS sessoes(token TEXT PRIMARY KEY, usuario_id INTEGER, personagem_id TEXT, criado REAL);
CREATE TABLE IF NOT EXISTS personagens(id TEXT PRIMARY KEY, usuario_id INTEGER, nick TEXT UNIQUE COLLATE NOCASE,
 mundo TEXT, classe TEXT, roupa TEXT, nivel INTEGER DEFAULT 1, xp INTEGER DEFAULT 0, ouro INTEGER DEFAULT 500,
 hp INTEGER DEFAULT 100, mp INTEGER DEFAULT 50, x REAL DEFAULT 512, y REAL DEFAULT 512, z INTEGER DEFAULT 7,
 guild TEXT, online INTEGER DEFAULT 0, ultimo_pos REAL, banido INTEGER DEFAULT 0, motivo_ban TEXT, criado REAL);
CREATE TABLE IF NOT EXISTS inventario(personagem_id TEXT, item TEXT, qtd INTEGER, PRIMARY KEY(personagem_id,item));
CREATE TABLE IF NOT EXISTS amigos(de_id TEXT, para_id TEXT, status TEXT, PRIMARY KEY(de_id,para_id));
CREATE TABLE IF NOT EXISTS parties(id INTEGER PRIMARY KEY AUTOINCREMENT, lider_id TEXT, criado REAL);
CREATE TABLE IF NOT EXISTS party_membros(party_id INTEGER, personagem_id TEXT UNIQUE, PRIMARY KEY(party_id,personagem_id));
CREATE TABLE IF NOT EXISTS party_convites(party_id INTEGER, de_id TEXT, para_id TEXT, PRIMARY KEY(party_id,para_id));
CREATE TABLE IF NOT EXISTS trocas(id INTEGER PRIMARY KEY AUTOINCREMENT, de_id TEXT, para_id TEXT,
 oferece TEXT, pede TEXT, ouro INTEGER DEFAULT 0, status TEXT DEFAULT 'pendente', criado REAL);
CREATE TABLE IF NOT EXISTS casas(id TEXT PRIMARY KEY, mundo TEXT, nome TEXT, x REAL, y REAL, z INTEGER,
 tamanho TEXT, preco INTEGER, dono TEXT, lance_atual INTEGER DEFAULT 0, lance_por TEXT,
 porta_fechada INTEGER DEFAULT 1, a_venda INTEGER DEFAULT 0);
CREATE TABLE IF NOT EXISTS casa_permissoes(casa_id TEXT, personagem_id TEXT, abrir_porta INTEGER DEFAULT 0,
 pegar_itens INTEGER DEFAULT 0, abrir_bau INTEGER DEFAULT 0, total INTEGER DEFAULT 0, PRIMARY KEY(casa_id,personagem_id));
CREATE TABLE IF NOT EXISTS casa_banidos(casa_id TEXT, personagem_id TEXT, PRIMARY KEY(casa_id,personagem_id));
CREATE TABLE IF NOT EXISTS chat(id INTEGER PRIMARY KEY AUTOINCREMENT, de_id TEXT, de_nick TEXT, canal TEXT,
 texto TEXT, mundo TEXT, ts REAL);
CREATE TABLE IF NOT EXISTS reports(id INTEGER PRIMARY KEY AUTOINCREMENT, de_id TEXT, alvo_id TEXT, motivo TEXT, detalhe TEXT, ts REAL);
CREATE TABLE IF NOT EXISTS bloqueios(de_id TEXT, alvo_id TEXT, PRIMARY KEY(de_id,alvo_id));
CREATE TABLE IF NOT EXISTS guildas(nome TEXT PRIMARY KEY COLLATE NOCASE, lider_id TEXT, criado REAL);
CREATE TABLE IF NOT EXISTS leilao(id INTEGER PRIMARY KEY AUTOINCREMENT, vendedor_id TEXT, item TEXT, qtd INTEGER,
 preco INTEGER, status TEXT DEFAULT 'ativo', criado REAL);
CREATE TABLE IF NOT EXISTS correio(id INTEGER PRIMARY KEY AUTOINCREMENT, de_id TEXT, para_id TEXT, assunto TEXT,
 texto TEXT, ouro INTEGER DEFAULT 0, lida INTEGER DEFAULT 0, ts REAL);
CREATE TABLE IF NOT EXISTS eventos(id INTEGER PRIMARY KEY AUTOINCREMENT, titulo TEXT, texto TEXT, ts REAL);
CREATE TABLE IF NOT EXISTS conquistas(personagem_id TEXT, conquista_id TEXT, ts REAL, PRIMARY KEY(personagem_id,conquista_id));
CREATE TABLE IF NOT EXISTS cosmeticos(personagem_id TEXT, item_id TEXT, PRIMARY KEY(personagem_id,item_id));
CREATE TABLE IF NOT EXISTS flags(id INTEGER PRIMARY KEY AUTOINCREMENT, personagem_id TEXT, tipo TEXT, detalhe TEXT, ts REAL);
CREATE TABLE IF NOT EXISTS config(chave TEXT PRIMARY KEY, valor TEXT);
"""

def db():
    con = sqlite3.connect(DB_PATH, timeout=10)
    con.row_factory = sqlite3.Row
    return con

def init_db():
    con = db(); con.executescript(SCHEMA)
    if not con.execute("SELECT 1 FROM config WHERE chave='temporada'").fetchone():
        con.execute("INSERT INTO config VALUES('temporada','Temporada 1')")
    if not con.execute("SELECT 1 FROM eventos").fetchone():
        con.execute("INSERT INTO eventos(titulo,texto,ts) VALUES(?,?,?)",
                    ("Bem-vindo ao H4 Miragem", "Servidor online no ar. Boa caçada!", time.time()))
    # Casas deterministicas: 20 por mundo, preco por tamanho.
    tamanhos = [("pequena", 300), ("media", 800), ("grande", 2000), ("mansao", 5000)]
    nomes = ["Casa da Praça", "Casa do Rio", "Casa da Colina", "Casa do Mercado", "Casa da Ponte",
             "Casa do Bosque", "Casa da Torre", "Casa do Porto", "Casa da Estrada", "Casa do Templo"]
    for mundo in ("pvp", "pve"):
        for i in range(20):
            tam, preco = tamanhos[i % 4]
            con.execute("INSERT OR IGNORE INTO casas(id,mundo,nome,x,y,z,tamanho,preco,dono,porta_fechada) VALUES(?,?,?,?,?,?,?, ?,NULL,1)",
                        (f"casa-{mundo}-{i+1:02d}", mundo, f"{nomes[i % len(nomes)]} {i+1}",
                         480 + (i % 5) * 16, 470 + (i // 5) * 18, 7, tam, preco))
    con.commit(); con.close()

class Erro(Exception):
    def __init__(self, status, msg): self.status, self.msg = status, msg

def hash_senha(senha, salt):
    return hashlib.pbkdf2_hmac("sha256", senha.encode(), bytes.fromhex(salt), 120_000).hex()

def novo_id_personagem(con):
    while True:
        pid = "H4-" + "".join(secrets.choice("ABCDEFGHJKLMNPQRSTUVWXYZ23456789") for _ in range(6))
        if not con.execute("SELECT 1 FROM personagens WHERE id=?", (pid,)).fetchone():
            return pid

def inv_lista(con, pid):
    return [{"item": r["item"], "qtd": r["qtd"]} for r in
            con.execute("SELECT item,qtd FROM inventario WHERE personagem_id=? AND qtd>0 ORDER BY item", (pid,))]

def inv_qtd(con, pid, item):
    r = con.execute("SELECT qtd FROM inventario WHERE personagem_id=? AND item=?", (pid, item)).fetchone()
    return r["qtd"] if r else 0

def inv_mexe(con, pid, item, delta):
    q = inv_qtd(con, pid, item) + delta
    if q < 0: raise Erro(400, f"item insuficiente: {item}")
    con.execute("INSERT INTO inventario VALUES(?,?,?) ON CONFLICT(personagem_id,item) DO UPDATE SET qtd=?",
                (pid, item, q, q))

def conquista(con, pid, cid):
    con.execute("INSERT OR IGNORE INTO conquistas VALUES(?,?,?)", (pid, cid, time.time()))

def pers_dict(con, r, completo=True):
    d = {"id": r["id"], "nick": r["nick"], "mundo": r["mundo"], "classe": r["classe"],
         "roupa": json.loads(r["roupa"] or "{}"), "nivel": r["nivel"], "xp": r["xp"], "ouro": r["ouro"],
         "hp": r["hp"], "mp": r["mp"], "x": r["x"], "y": r["y"], "z": r["z"],
         "guild": r["guild"], "online": bool(r["online"])}
    if completo:
        d["inventario"] = inv_lista(con, r["id"])
        d["conquistas"] = [c["conquista_id"] for c in
                           con.execute("SELECT conquista_id FROM conquistas WHERE personagem_id=?", (r["id"],))]
    return d

def casa_dict(con, r):
    d = {"id": r["id"], "mundo": r["mundo"], "nome": r["nome"], "x": r["x"], "y": r["y"], "z": r["z"],
         "tamanho": r["tamanho"], "preco": r["preco"], "dono": r["dono"],
         "lance_atual": r["lance_atual"], "lance_por": r["lance_por"],
         "porta_fechada": bool(r["porta_fechada"]), "a_venda": bool(r["a_venda"])}
    d["permissoes"] = [{"personagem_id": p["personagem_id"], "abrir_porta": bool(p["abrir_porta"]),
                        "pegar_itens": bool(p["pegar_itens"]), "abrir_bau": bool(p["abrir_bau"]),
                        "total": bool(p["total"])} for p in
                       con.execute("SELECT * FROM casa_permissoes WHERE casa_id=?", (r["id"],))]
    return d

def achar_personagem(con, nick_ou_id):
    if not nick_ou_id: raise Erro(400, "nick_ou_id obrigatorio")
    r = con.execute("SELECT * FROM personagens WHERE id=? OR nick=? COLLATE NOCASE",
                    (str(nick_ou_id), str(nick_ou_id))).fetchone()
    if not r: raise Erro(404, "personagem nao encontrado")
    return r

def itens_validos(lista):
    out = []
    for it in lista or []:
        if not isinstance(it, dict) or not it.get("item"): raise Erro(400, "item invalido")
        q = int(it.get("qtd", 1))
        if q <= 0: raise Erro(400, "qtd invalida")
        out.append({"item": str(it["item"]), "qtd": q})
    return out

class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    def log_message(self, *a): pass

    # ---------- infra ----------
    def responder(self, status, obj, download=None):
        corpo = json.dumps(obj, ensure_ascii=False).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(corpo)))
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Headers", "Authorization, Content-Type, X-Admin-Token")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
        if download: self.send_header("Content-Disposition", f'attachment; filename="{download}"')
        self.end_headers(); self.wfile.write(corpo)

    def responder_html(self, html):
        corpo = html.encode()
        self.send_response(200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(corpo)))
        self.send_header("Access-Control-Allow-Origin", "*")
        self.end_headers(); self.wfile.write(corpo)

    def do_OPTIONS(self):
        self.send_response(204)
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Headers", "Authorization, Content-Type, X-Admin-Token")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
        self.send_header("Content-Length", "0"); self.end_headers()

    def corpo_json(self):
        n = int(self.headers.get("Content-Length") or 0)
        if not n: return {}
        try: return json.loads(self.rfile.read(n) or b"{}")
        except Exception: raise Erro(400, "JSON invalido")

    def auth(self, con):
        h = self.headers.get("Authorization") or ""
        token = h[7:].strip() if h.lower().startswith("bearer ") else ""
        s = con.execute("SELECT * FROM sessoes WHERE token=?", (token,)).fetchone() if token else None
        if not s: raise Erro(401, "nao autenticado")
        u = con.execute("SELECT * FROM usuarios WHERE id=?", (s["usuario_id"],)).fetchone()
        return u, s

    def meu_personagem(self, con, u, s):
        r = None
        if s["personagem_id"]:
            r = con.execute("SELECT * FROM personagens WHERE id=? AND usuario_id=?",
                            (s["personagem_id"], u["id"])).fetchone()
        if not r:  # fallback: primeiro personagem da conta (cliente que nao chamou /entrar)
            r = con.execute("SELECT * FROM personagens WHERE usuario_id=? ORDER BY criado LIMIT 1",
                            (u["id"],)).fetchone()
        if not r: raise Erro(400, "crie um personagem e entre no mundo primeiro")
        if r["banido"]: raise Erro(403, f"personagem banido: {r['motivo_ban'] or 'sem motivo'}")
        return r

    def admin_ok(self):
        esperado = os.environ.get("H4_ADMIN_TOKEN", "")
        if not esperado: raise Erro(503, "H4_ADMIN_TOKEN nao configurado no servidor")
        if not hmac.compare_digest(self.headers.get("X-Admin-Token") or "", esperado):
            raise Erro(401, "token admin invalido")

    def do_GET(self): self.despachar("GET")
    def do_POST(self): self.despachar("POST")

    def despachar(self, metodo):
        with LOCK:
            con = db()
            try:
                self.rota(con, metodo)
            except Erro as e:
                con.rollback(); self.responder(e.status, {"erro": e.msg})
            except Exception as e:  # nunca derruba o servidor por uma rota
                con.rollback(); self.responder(500, {"erro": f"erro interno: {e}"})
            finally:
                con.close()

    def rota(self, con, metodo):
        url = urlparse(self.path)
        path, q = url.path.rstrip("/") or "/", {k: v[0] for k, v in parse_qs(url.query).items()}
        b = self.corpo_json() if metodo == "POST" else {}

        # ---------- publico / site ----------
        if metodo == "GET" and path in ("/", "/api/status"):
            if path == "/": return self.responder_html(PAGINA_RAIZ)
            cont = {m: con.execute("SELECT COUNT(*) c FROM personagens WHERE mundo=? AND online=1", (m,)).fetchone()["c"]
                    for m in ("pvp", "pve")}
            temp = con.execute("SELECT valor FROM config WHERE chave='temporada'").fetchone()["valor"]
            return self.responder(200, {"ok": True, "versao": VERSAO, "online_pvp": cont["pvp"],
                                        "online_pve": cont["pve"], "temporada": temp})
        if metodo == "GET" and path == "/admin":
            return self.responder_html(PAGINA_ADMIN)

        # ---------- auth ----------
        if metodo == "POST" and path == "/api/register":
            usuario, email, senha = (str(b.get("usuario") or "").strip(), str(b.get("email") or "").strip(),
                                     str(b.get("senha") or ""))
            if len(usuario) < 3: raise Erro(400, "usuario precisa de 3+ caracteres")
            if "@" not in email or "." not in email.split("@")[-1]: raise Erro(400, "email invalido")
            if len(senha) < 4: raise Erro(400, "senha precisa de 4+ caracteres")
            if con.execute("SELECT 1 FROM usuarios WHERE usuario=? OR email=?", (usuario, email)).fetchone():
                raise Erro(409, "usuario ou email ja existe")
            salt = secrets.token_hex(16)
            cur = con.execute("INSERT INTO usuarios(usuario,email,senha_hash,salt,criado) VALUES(?,?,?,?,?)",
                              (usuario, email, hash_senha(senha, salt), salt, time.time()))
            return self._sessao(con, cur.lastrowid, usuario, email)
        if metodo == "POST" and path == "/api/login":
            login, senha = str(b.get("usuario_ou_email") or ""), str(b.get("senha") or "")
            u = con.execute("SELECT * FROM usuarios WHERE usuario=? OR email=?", (login, login)).fetchone()
            if not u or not hmac.compare_digest(hash_senha(senha, u["salt"]), u["senha_hash"]):
                raise Erro(401, "usuario/email ou senha incorretos")
            return self._sessao(con, u["id"], u["usuario"], u["email"])

        # ---------- admin ----------
        if path.startswith("/api/admin/"):
            self.admin_ok()
            return self.rota_admin(con, metodo, path, b)

        # daqui pra baixo exige login
        u, s = self.auth(con)
        if metodo == "GET" and path == "/api/me":
            ps = con.execute("SELECT * FROM personagens WHERE usuario_id=? ORDER BY criado", (u["id"],)).fetchall()
            return self.responder(200, {"usuario": {"id": u["id"], "usuario": u["usuario"], "email": u["email"]},
                                        "personagens": [pers_dict(con, p) for p in ps]})
        if path == "/api/personagens" and metodo == "GET":
            ps = con.execute("SELECT * FROM personagens WHERE usuario_id=? ORDER BY criado", (u["id"],)).fetchall()
            return self.responder(200, {"personagens": [pers_dict(con, p) for p in ps]})
        if path == "/api/personagens" and metodo == "POST":
            nick = str(b.get("nick") or "").strip()
            mundo = str(b.get("mundo") or "").lower()
            if len(nick) < 3 or len(nick) > 24: raise Erro(400, "nick precisa de 3 a 24 caracteres")
            if mundo not in ("pvp", "pve"): raise Erro(400, "mundo deve ser pvp ou pve")
            if con.execute("SELECT 1 FROM personagens WHERE nick=?", (nick,)).fetchone():
                raise Erro(409, "nick ja existe")
            roupa = b.get("roupa") or {}
            roupa = {"cor_cabelo": roupa.get("cor_cabelo", "#3b2a1a"), "cor_roupa": roupa.get("cor_roupa", "#7a4a21"),
                     "cor_calca": roupa.get("cor_calca", "#2e3a5c"), "estilo": roupa.get("estilo", "padrao")}
            pid = novo_id_personagem(con)
            x0 = 512 if mundo == "pvp" else 520
            con.execute("INSERT INTO personagens(id,usuario_id,nick,mundo,classe,roupa,ouro,x,y,z,criado) VALUES(?,?,?,?,?,?,500,?,?,7,?)",
                        (pid, u["id"], nick, mundo, str(b.get("classe") or "cavaleiro"),
                         json.dumps(roupa), x0, 512, time.time()))
            for item, qtd in (("espada-de-madeira", 1), ("pocao-de-vida", 5), ("pao", 3)):
                con.execute("INSERT INTO inventario VALUES(?,?,?)", (pid, item, qtd))
            conquista(con, pid, "primeiros-passos"); con.commit()
            r = con.execute("SELECT * FROM personagens WHERE id=?", (pid,)).fetchone()
            return self.responder(201, pers_dict(con, r))
        if metodo == "POST" and path == "/api/entrar":
            r = con.execute("SELECT * FROM personagens WHERE id=? AND usuario_id=?",
                            (str(b.get("personagem_id") or ""), u["id"])).fetchone()
            if not r: raise Erro(404, "personagem nao encontrado nesta conta")
            if r["banido"]: raise Erro(403, f"personagem banido: {r['motivo_ban'] or 'sem motivo'}")
            con.execute("UPDATE sessoes SET personagem_id=? WHERE token=?", (r["id"], s["token"]))
            con.execute("UPDATE personagens SET online=1 WHERE id=?", (r["id"],)); con.commit()
            r = con.execute("SELECT * FROM personagens WHERE id=?", (r["id"],)).fetchone()
            return self.responder(200, {"personagem": pers_dict(con, r),
                                        "mundo_estado": self.estado_mundo(con, r["mundo"])})
        if metodo == "POST" and path == "/api/sair":
            p = self.meu_personagem(con, u, s)
            con.execute("UPDATE personagens SET online=0 WHERE id=?", (p["id"],)); con.commit()
            return self.responder(200, {"ok": True})

        p = self.meu_personagem(con, u, s)  # personagem ativo p/ o resto
        return self.rota_jogo(con, metodo, path, q, b, u, s, p)

    def _sessao(self, con, uid, usuario, email):
        token = secrets.token_urlsafe(32)
        con.execute("INSERT INTO sessoes VALUES(?,?,NULL,?)", (token, uid, time.time())); con.commit()
        self.responder(200, {"token": token, "usuario": {"id": uid, "usuario": usuario, "email": email}})

    # ---------- mundo ----------
    def estado_mundo(self, con, mundo):
        con.execute("UPDATE personagens SET online=0 WHERE online=1 AND ultimo_pos IS NOT NULL AND ultimo_pos < ?", (time.time()-45,)); con.commit()
        online = [pers_dict(con, r, completo=False) for r in con.execute(
            "SELECT * FROM personagens WHERE mundo=? AND online=1 AND banido=0 ORDER BY nick", (mundo,))]
        chat = [{"de": r["de_nick"], "de_id": r["de_id"], "canal": r["canal"], "texto": r["texto"], "ts": r["ts"]}
                for r in con.execute("SELECT * FROM chat WHERE mundo=? ORDER BY id DESC LIMIT 50", (mundo,))][::-1]
        eventos = [{"id": r["id"], "titulo": r["titulo"], "texto": r["texto"], "ts": r["ts"]}
                   for r in con.execute("SELECT * FROM eventos ORDER BY id DESC LIMIT 20")]
        return {"online": online, "chat": chat, "eventos": eventos}

    def rota_jogo(self, con, metodo, path, q, b, u, s, p):
        pid = p["id"]
        if metodo == "POST" and path == "/api/posicao":
            x, y, z = float(b.get("x", p["x"])), float(b.get("y", p["y"])), int(b.get("z", p["z"]))
            agora = time.time()
            if p["ultimo_pos"]:
                dt = max(agora - p["ultimo_pos"], 0.001)
                dist = math.hypot(x - p["x"], y - p["y"])
                # anti-cheat: >12 tiles/s (com folga de burst de 12 tiles) = teleporte
                if dist > 12 and dist / dt > 12:
                    con.execute("INSERT INTO flags(personagem_id,tipo,detalhe,ts) VALUES(?,?,?,?)",
                                (pid, "teleporte", f"{dist:.0f} tiles em {dt:.2f}s", agora)); con.commit()
                    return self.responder(400, {"erro": "teleporte detectado (anti-cheat)", "flag": True})
            xp = max(p["xp"], int(b.get("xp", p["xp"])))
            nivel = max(p["nivel"], int(b.get("nivel", p["nivel"])), 1 + xp // 100)
            if nivel >= 10: conquista(con, pid, "nivel-10")
            # ouro NAO vem do cliente (servidor e autoridade: troca/leilao/correio/casa)
            con.execute("UPDATE personagens SET x=?,y=?,z=?,hp=?,mp=?,xp=?,nivel=?,online=1,ultimo_pos=? WHERE id=?",
                        (x, y, z, int(b.get("hp", p["hp"])), int(b.get("mp", p["mp"])), xp, nivel, agora, pid))
            con.commit()
            r = con.execute("SELECT * FROM personagens WHERE id=?", (pid,)).fetchone()
            return self.responder(200, {"ok": True, "personagem": pers_dict(con, r)})
        if metodo == "GET" and path == "/api/mundo":
            mundo = q.get("mundo", p["mundo"]).lower()
            if mundo not in ("pvp", "pve"): raise Erro(400, "mundo deve ser pvp ou pve")
            return self.responder(200, self.estado_mundo(con, mundo))
        if metodo == "POST" and path == "/api/chat":
            texto = str(b.get("texto") or b.get("descricao") or "").strip()[:300]
            if not texto: raise Erro(400, "texto vazio")
            canal = str(b.get("canal") or "global")
            con.execute("INSERT INTO chat(de_id,de_nick,canal,texto,mundo,ts) VALUES(?,?,?,?,?,?)",
                        (pid, p["nick"], canal, texto, p["mundo"], time.time()))
            con.execute("UPDATE personagens SET online=1 WHERE id=?", (pid,)); con.commit()
            return self.responder(201, {"ok": True, "de": p["nick"], "canal": canal, "texto": texto})

        # ---------- amigos / perfil / report / block ----------
        if path == "/api/amigos" and metodo == "GET":
            aceitos, pendentes = [], []
            for r in con.execute("SELECT * FROM amigos WHERE de_id=? OR para_id=?", (pid, pid)):
                outro = r["para_id"] if r["de_id"] == pid else r["de_id"]
                o = con.execute("SELECT * FROM personagens WHERE id=?", (outro,)).fetchone()
                if not o: continue
                item = {"id": o["id"], "nick": o["nick"], "online": bool(o["online"]), "nivel": o["nivel"]}
                (aceitos if r["status"] == "aceito" else pendentes).append(
                    {**item, "direcao": "recebido" if r["para_id"] == pid else "enviado"})
            return self.responder(200, {"amigos": aceitos, "pendentes": pendentes})
        if path == "/api/amigos" and metodo == "POST":
            alvo = achar_personagem(con, b.get("nick_ou_id"))
            if alvo["id"] == pid: raise Erro(400, "nao da pra adicionar voce mesmo")
            if con.execute("SELECT 1 FROM bloqueios WHERE de_id=? AND alvo_id=?", (alvo["id"], pid)).fetchone():
                raise Erro(403, "este jogador bloqueou voce")
            con.execute("INSERT OR IGNORE INTO amigos VALUES(?,?,'pendente')", (pid, alvo["id"])); con.commit()
            return self.responder(201, {"ok": True, "para": alvo["nick"], "status": "pendente"})
        if metodo == "POST" and path == "/api/amigos/aceitar":
            de = achar_personagem(con, b.get("de_id") or b.get("nick_ou_id"))
            cur = con.execute("UPDATE amigos SET status='aceito' WHERE de_id=? AND para_id=?", (de["id"], pid))
            if not cur.rowcount: raise Erro(404, "pedido de amizade nao encontrado")
            conquista(con, pid, "social"); conquista(con, de["id"], "social"); con.commit()
            return self.responder(200, {"ok": True, "amigo": de["nick"]})
        m = re.match(r"^/api/perfil/(.+)$", path)
        if metodo == "GET" and m:
            r = achar_personagem(con, unquote(m.group(1)))
            d = pers_dict(con, r)
            return self.responder(200, {k: d[k] for k in
                ("id", "nick", "classe", "nivel", "mundo", "roupa", "guild", "conquistas", "online")})
        if metodo == "POST" and path == "/api/reportar":
            alvo = achar_personagem(con, b.get("alvo_id"))
            motivo = str(b.get("motivo") or "").strip()
            if not motivo: raise Erro(400, "motivo obrigatorio")
            con.execute("INSERT INTO reports(de_id,alvo_id,motivo,detalhe,ts) VALUES(?,?,?,?,?)",
                        (pid, alvo["id"], motivo, str(b.get("detalhe") or ""), time.time())); con.commit()
            return self.responder(201, {"ok": True})
        if metodo == "POST" and path == "/api/bloquear":
            alvo = achar_personagem(con, b.get("alvo_id"))
            con.execute("INSERT OR IGNORE INTO bloqueios VALUES(?,?)", (pid, alvo["id"]))
            con.execute("DELETE FROM amigos WHERE (de_id=? AND para_id=?) OR (de_id=? AND para_id=?)",
                        (pid, alvo["id"], alvo["id"], pid)); con.commit()
            return self.responder(200, {"ok": True, "bloqueado": alvo["nick"]})

        # ---------- party ----------
        if metodo == "POST" and path == "/api/party/criar":
            con.execute("DELETE FROM party_membros WHERE personagem_id=?", (pid,))
            cur = con.execute("INSERT INTO parties(lider_id,criado) VALUES(?,?)", (pid, time.time()))
            con.execute("INSERT INTO party_membros VALUES(?,?)", (cur.lastrowid, pid)); con.commit()
            return self.responder(201, {"ok": True, "party_id": cur.lastrowid, "lider": pid, "membros": [pid]})
        if metodo == "POST" and path == "/api/party/convidar":
            alvo = achar_personagem(con, b.get("nick_ou_id"))
            pm = con.execute("SELECT party_id FROM party_membros WHERE personagem_id=?", (pid,)).fetchone()
            if not pm: raise Erro(400, "crie uma party primeiro")
            con.execute("INSERT OR REPLACE INTO party_convites VALUES(?,?,?)", (pm["party_id"], pid, alvo["id"]))
            con.commit()
            return self.responder(201, {"ok": True, "convidado": alvo["nick"], "party_id": pm["party_id"]})
        if metodo == "POST" and path == "/api/party/aceitar":
            cv = con.execute("SELECT * FROM party_convites WHERE para_id=? ORDER BY party_id DESC", (pid,)).fetchone()
            if b.get("party_id"):
                cv = con.execute("SELECT * FROM party_convites WHERE para_id=? AND party_id=?",
                                 (pid, int(b["party_id"]))).fetchone()
            if not cv: raise Erro(404, "nenhum convite de party")
            con.execute("DELETE FROM party_membros WHERE personagem_id=?", (pid,))
            con.execute("INSERT INTO party_membros VALUES(?,?)", (cv["party_id"], pid))
            con.execute("DELETE FROM party_convites WHERE para_id=?", (pid,)); con.commit()
            membros = [r["personagem_id"] for r in
                       con.execute("SELECT personagem_id FROM party_membros WHERE party_id=?", (cv["party_id"],))]
            return self.responder(200, {"ok": True, "party_id": cv["party_id"], "membros": membros})
        if metodo == "POST" and path == "/api/party/xp":
            total = int(b.get("xp") or 0)
            if total <= 0: raise Erro(400, "xp deve ser positivo")
            dano = b.get("dano") or {}
            candidatos = [str(x) for x in (b.get("participantes") or [pid])]
            elegiveis = []
            for cid in candidatos:
                r = con.execute("SELECT * FROM personagens WHERE id=?", (cid,)).fetchone()
                if not r or not r["online"] or r["banido"]: continue
                if float(dano.get(cid, 0) or 0) <= 0: continue
                if r["z"] != p["z"] or math.hypot(r["x"] - p["x"], r["y"] - p["y"]) > 15: continue
                elegiveis.append(cid)
            if not elegiveis: raise Erro(400, "nenhum participante elegivel (online, perto <=15 tiles, com dano)")
            base, resto = divmod(total, len(elegiveis))
            distribuido = {}
            for i, cid in enumerate(elegiveis):
                ganho = base + (resto if i == 0 else 0)
                distribuido[cid] = ganho
                r = con.execute("SELECT xp,nivel FROM personagens WHERE id=?", (cid,)).fetchone()
                novo_xp = r["xp"] + ganho
                con.execute("UPDATE personagens SET xp=?, nivel=? WHERE id=?",
                            (novo_xp, max(r["nivel"], 1 + novo_xp // 100), cid))
            con.commit()
            return self.responder(200, {"ok": True, "inimigo": b.get("inimigo"), "distribuido": distribuido})

        # ---------- troca ----------
        if metodo == "GET" and path == "/api/troca":
            rows = con.execute("SELECT * FROM trocas WHERE de_id=? OR para_id=? ORDER BY id DESC LIMIT 30",
                               (pid, pid)).fetchall()
            return self.responder(200, {"trocas": [
                {"id": r["id"], "de_id": r["de_id"], "para_id": r["para_id"],
                 "oferece": json.loads(r["oferece"]), "pede": json.loads(r["pede"]),
                 "ouro": r["ouro"], "status": r["status"]} for r in rows]})
        if metodo == "POST" and path == "/api/troca/propor":
            alvo = achar_personagem(con, b.get("para_id") or b.get("nick_ou_id"))
            oferece, pede = itens_validos(b.get("oferece")), itens_validos(b.get("pede"))
            ouro = int(b.get("ouro") or 0)
            if ouro < 0 or ouro > p["ouro"]: raise Erro(400, "ouro insuficiente")
            for it in oferece:
                if inv_qtd(con, pid, it["item"]) < it["qtd"]: raise Erro(400, f"voce nao tem {it['item']} x{it['qtd']}")
            cur = con.execute("INSERT INTO trocas(de_id,para_id,oferece,pede,ouro,criado) VALUES(?,?,?,?,?,?)",
                              (pid, alvo["id"], json.dumps(oferece), json.dumps(pede), ouro, time.time()))
            con.commit()
            return self.responder(201, {"ok": True, "troca_id": cur.lastrowid, "status": "pendente"})
        if metodo == "POST" and path == "/api/troca/aceitar":
            t = con.execute("SELECT * FROM trocas WHERE id=? AND para_id=? AND status='pendente'",
                            (int(b.get("troca_id") or 0), pid)).fetchone()
            if not t: raise Erro(404, "troca pendente nao encontrada")
            de = con.execute("SELECT * FROM personagens WHERE id=?", (t["de_id"],)).fetchone()
            oferece, pede = json.loads(t["oferece"]), json.loads(t["pede"])
            if de["ouro"] < t["ouro"]: raise Erro(400, "proponente sem ouro suficiente")
            for it in oferece:
                if inv_qtd(con, de["id"], it["item"]) < it["qtd"]: raise Erro(400, "proponente sem o item oferecido")
            for it in pede:
                if inv_qtd(con, pid, it["item"]) < it["qtd"]: raise Erro(400, f"voce nao tem {it['item']} x{it['qtd']}")
            for it in oferece: inv_mexe(con, de["id"], it["item"], -it["qtd"]); inv_mexe(con, pid, it["item"], it["qtd"])
            for it in pede: inv_mexe(con, pid, it["item"], -it["qtd"]); inv_mexe(con, de["id"], it["item"], it["qtd"])
            con.execute("UPDATE personagens SET ouro=ouro-? WHERE id=?", (t["ouro"], de["id"]))
            con.execute("UPDATE personagens SET ouro=ouro+? WHERE id=?", (t["ouro"], pid))
            con.execute("UPDATE trocas SET status='aceita' WHERE id=?", (t["id"],))
            conquista(con, pid, "comerciante"); conquista(con, de["id"], "comerciante"); con.commit()
            r = con.execute("SELECT * FROM personagens WHERE id=?", (pid,)).fetchone()
            return self.responder(200, {"ok": True, "troca_id": t["id"], "personagem": pers_dict(con, r)})

        # ---------- casas ----------
        if metodo == "GET" and path == "/api/casas":
            mundo = q.get("mundo", p["mundo"]).lower()
            rows = con.execute("SELECT * FROM casas WHERE mundo=? ORDER BY id", (mundo,)).fetchall()
            return self.responder(200, {"casas": [casa_dict(con, r) for r in rows]})
        m = re.match(r"^/api/casas/([^/]+)/(lance|comprar|vender|transferir|permissoes|kick|banir|porta)$", path)
        if metodo == "POST" and m:
            casa = con.execute("SELECT * FROM casas WHERE id=?", (unquote(m.group(1)),)).fetchone()
            if not casa: raise Erro(404, "casa nao encontrada")
            acao = m.group(2)
            perm = con.execute("SELECT * FROM casa_permissoes WHERE casa_id=? AND personagem_id=?",
                               (casa["id"], pid)).fetchone()
            banido_casa = con.execute("SELECT 1 FROM casa_banidos WHERE casa_id=? AND personagem_id=?",
                                      (casa["id"], pid)).fetchone()
            eh_dono = casa["dono"] == pid
            def exige_dono():
                if not eh_dono: raise Erro(403, "so o dono da casa pode fazer isso")
            if acao == "lance":
                valor = int(b.get("valor") or 0)
                if casa["dono"] and not casa["a_venda"]: raise Erro(400, "casa nao esta a venda")
                if valor <= casa["lance_atual"]: raise Erro(400, "lance deve superar o lance atual")
                if valor > p["ouro"]: raise Erro(400, "ouro insuficiente para o lance")
                con.execute("UPDATE casas SET lance_atual=?, lance_por=? WHERE id=?", (valor, pid, casa["id"]))
            elif acao == "comprar":
                if eh_dono: raise Erro(400, "a casa ja e sua")
                if casa["dono"] and not casa["a_venda"]: raise Erro(400, "casa nao esta a venda")
                preco = casa["preco"]
                if casa["lance_por"] == pid and casa["lance_atual"] > preco: preco = casa["lance_atual"]
                if preco > p["ouro"]: raise Erro(400, "ouro insuficiente")
                con.execute("UPDATE personagens SET ouro=ouro-? WHERE id=?", (preco, pid))
                if casa["dono"]:
                    con.execute("UPDATE personagens SET ouro=ouro+? WHERE id=?", (preco, casa["dono"]))
                con.execute("UPDATE casas SET dono=?, a_venda=0, lance_atual=0, lance_por=NULL, porta_fechada=1 WHERE id=?",
                            (pid, casa["id"]))
                con.execute("DELETE FROM casa_permissoes WHERE casa_id=?", (casa["id"],))
                conquista(con, pid, "primeira-casa")
            elif acao == "vender":
                exige_dono(); preco = int(b.get("preco") or 0)
                if preco <= 0: raise Erro(400, "preco invalido")
                con.execute("UPDATE casas SET preco=?, a_venda=1 WHERE id=?", (preco, casa["id"]))
            elif acao == "transferir":
                exige_dono(); alvo = achar_personagem(con, b.get("para_nick_ou_id"))
                con.execute("UPDATE casas SET dono=?, a_venda=0 WHERE id=?", (alvo["id"], casa["id"]))
                con.execute("DELETE FROM casa_permissoes WHERE casa_id=?", (casa["id"],))
            elif acao == "permissoes":
                exige_dono(); alvo = achar_personagem(con, b.get("nick_ou_id"))
                total = 1 if b.get("total") else 0
                con.execute("INSERT INTO casa_permissoes VALUES(?,?,?,?,?,?) ON CONFLICT(casa_id,personagem_id) "
                            "DO UPDATE SET abrir_porta=?,pegar_itens=?,abrir_bau=?,total=?",
                            (casa["id"], alvo["id"], 1 if ((b.get("abrir_porta") or b.get("porta")) or total) else 0,
                             1 if ((b.get("pegar_itens") or b.get("itens")) or total) else 0,
                             1 if ((b.get("abrir_bau") or b.get("bau")) or total) else 0, total,
                             1 if ((b.get("abrir_porta") or b.get("porta")) or total) else 0,
                             1 if ((b.get("pegar_itens") or b.get("itens")) or total) else 0,
                             1 if ((b.get("abrir_bau") or b.get("bau")) or total) else 0, total))
                con.execute("DELETE FROM casa_banidos WHERE casa_id=? AND personagem_id=?", (casa["id"], alvo["id"]))
            elif acao in ("kick", "banir"):
                exige_dono(); alvo = achar_personagem(con, b.get("nick_ou_id"))
                con.execute("DELETE FROM casa_permissoes WHERE casa_id=? AND personagem_id=?", (casa["id"], alvo["id"]))
                if acao == "banir":
                    con.execute("INSERT OR IGNORE INTO casa_banidos VALUES(?,?)", (casa["id"], alvo["id"]))
            elif acao == "porta":
                pode = eh_dono or (perm and (perm["abrir_porta"] or perm["total"]))
                if banido_casa or not pode: raise Erro(403, "sem permissao para abrir a porta")
                aberta = bool(b.get("aberta"))
                con.execute("UPDATE casas SET porta_fechada=? WHERE id=?", (0 if aberta else 1, casa["id"]))
            con.commit()
            casa = con.execute("SELECT * FROM casas WHERE id=?", (casa["id"],)).fetchone()
            r = con.execute("SELECT * FROM personagens WHERE id=?", (pid,)).fetchone()
            return self.responder(200, {"ok": True, "casa": casa_dict(con, casa), "personagem": pers_dict(con, r)})

        # ---------- guildas ----------
        if path == "/api/guildas" and metodo == "GET":
            gs = []
            for g in con.execute("SELECT * FROM guildas ORDER BY nome"):
                membros = con.execute("SELECT COUNT(*) c FROM personagens WHERE guild=?", (g["nome"],)).fetchone()["c"]
                gs.append({"nome": g["nome"], "lider_id": g["lider_id"], "membros": membros})
            return self.responder(200, {"guildas": gs})
        if path == "/api/guildas" and metodo == "POST":
            nome = str(b.get("nome") or b.get("temporada") or "").strip()
            if len(nome) < 3: raise Erro(400, "nome da guilda precisa de 3+ caracteres")
            if con.execute("SELECT 1 FROM guildas WHERE nome=?", (nome,)).fetchone():
                raise Erro(409, "guilda ja existe")
            con.execute("INSERT INTO guildas VALUES(?,?,?)", (nome, pid, time.time()))
            con.execute("UPDATE personagens SET guild=? WHERE id=?", (nome, pid))
            conquista(con, pid, "em-familia"); con.commit()
            return self.responder(201, {"ok": True, "guilda": {"nome": nome, "lider_id": pid, "membros": 1}})
        if metodo == "POST" and path == "/api/guildas/entrar":
            nome = str(b.get("nome") or b.get("temporada") or "")
            g = con.execute("SELECT * FROM guildas WHERE nome=?", (nome,)).fetchone()
            if not g: raise Erro(404, "guilda nao encontrada")
            con.execute("UPDATE personagens SET guild=? WHERE id=?", (g["nome"], pid))
            conquista(con, pid, "em-familia"); con.commit()
            return self.responder(200, {"ok": True, "guild": g["nome"]})

        # ---------- leilao ----------
        if metodo == "GET" and path == "/api/leilao":
            rows = con.execute("SELECT * FROM leilao WHERE status='ativo' ORDER BY id DESC").fetchall()
            return self.responder(200, {"leilao": [
                {"id": r["id"], "vendedor_id": r["vendedor_id"], "item": r["item"], "qtd": r["qtd"],
                 "preco": r["preco"], "status": r["status"]} for r in rows]})
        if metodo == "POST" and path == "/api/leilao":
            item, qtd, preco = str(b.get("item") or ""), int(b.get("qtd") or 1), int(b.get("preco") or 0)
            if not item or qtd <= 0 or preco <= 0: raise Erro(400, "item/qtd/preco invalidos")
            if inv_qtd(con, pid, item) < qtd: raise Erro(400, "voce nao tem esse item")
            inv_mexe(con, pid, item, -qtd)
            cur = con.execute("INSERT INTO leilao(vendedor_id,item,qtd,preco,criado) VALUES(?,?,?,?,?)",
                              (pid, item, qtd, preco, time.time())); con.commit()
            return self.responder(201, {"ok": True, "leilao_id": cur.lastrowid})
        m = re.match(r"^/api/leilao/(\d+)/comprar$", path)
        if metodo == "POST" and m:
            a = con.execute("SELECT * FROM leilao WHERE id=? AND status='ativo'", (int(m.group(1)),)).fetchone()
            if not a: raise Erro(404, "anuncio nao encontrado")
            if a["vendedor_id"] == pid: raise Erro(400, "nao da pra comprar o proprio anuncio")
            if a["preco"] > p["ouro"]: raise Erro(400, "ouro insuficiente")
            con.execute("UPDATE personagens SET ouro=ouro-? WHERE id=?", (a["preco"], pid))
            con.execute("UPDATE personagens SET ouro=ouro+? WHERE id=?", (a["preco"], a["vendedor_id"]))
            inv_mexe(con, pid, a["item"], a["qtd"])
            con.execute("UPDATE leilao SET status='vendido' WHERE id=?", (a["id"],))
            conquista(con, pid, "comerciante"); conquista(con, a["vendedor_id"], "comerciante"); con.commit()
            return self.responder(200, {"ok": True, "item": a["item"], "qtd": a["qtd"], "preco": a["preco"]})

        # ---------- correio ----------
        if metodo == "GET" and path == "/api/correio":
            rows = con.execute("SELECT * FROM correio WHERE para_id=? ORDER BY id DESC LIMIT 50", (pid,)).fetchall()
            return self.responder(200, {"correio": [
                {"id": r["id"], "de_id": r["de_id"], "assunto": r["assunto"], "texto": r["texto"],
                 "ouro": r["ouro"], "lida": bool(r["lida"]), "ts": r["ts"]} for r in rows]})
        if metodo == "POST" and path == "/api/correio":
            alvo = achar_personagem(con, b.get("para_nick_ou_id"))
            ouro = int(b.get("ouro") or 0)
            if ouro < 0 or ouro > p["ouro"]: raise Erro(400, "ouro insuficiente")
            con.execute("UPDATE personagens SET ouro=ouro-? WHERE id=?", (ouro, pid))
            con.execute("UPDATE personagens SET ouro=ouro+? WHERE id=?", (ouro, alvo["id"]))
            cur = con.execute("INSERT INTO correio(de_id,para_id,assunto,texto,ouro,ts) VALUES(?,?,?,?,?,?)",
                              (pid, alvo["id"], str(b.get("assunto") or ""), str(b.get("texto") or b.get("descricao") or ""), ouro, time.time()))
            con.commit()
            return self.responder(201, {"ok": True, "correio_id": cur.lastrowid})

        # ---------- ranking / eventos / conquistas / loja ----------
        if metodo == "GET" and path == "/api/ranking":
            mundo = q.get("mundo", p["mundo"]).lower()
            rows = con.execute("SELECT * FROM personagens WHERE mundo=? AND banido=0 ORDER BY nivel DESC, xp DESC LIMIT 100",
                               (mundo,)).fetchall()
            return self.responder(200, {"ranking": [
                {"posicao": i + 1, "id": r["id"], "nick": r["nick"], "classe": r["classe"],
                 "nivel": r["nivel"], "xp": r["xp"], "guild": r["guild"]} for i, r in enumerate(rows)]})
        if metodo == "GET" and path == "/api/eventos":
            return self.responder(200, {"eventos": self.estado_mundo(con, p["mundo"])["eventos"]})
        if metodo == "GET" and path == "/api/conquistas":
            minhas = {r["conquista_id"] for r in
                      con.execute("SELECT conquista_id FROM conquistas WHERE personagem_id=?", (pid,))}
            return self.responder(200, {"conquistas": [
                {**c, "desbloqueada": c["id"] in minhas} for c in CONQUISTAS_CATALOGO]})
        if metodo == "GET" and path == "/api/loja-cosmetica":
            tenho = {r["item_id"] for r in con.execute("SELECT item_id FROM cosmeticos WHERE personagem_id=?", (pid,))}
            return self.responder(200, {"loja": [{**i, "comprado": i["id"] in tenho} for i in LOJA],
                                        "ouro": p["ouro"]})
        if metodo == "POST" and path == "/api/loja-cosmetica/comprar":
            item = next((i for i in LOJA if i["id"] == b.get("item_id")), None)
            if not item: raise Erro(404, "item cosmetico nao encontrado")
            if con.execute("SELECT 1 FROM cosmeticos WHERE personagem_id=? AND item_id=?", (pid, item["id"])).fetchone():
                raise Erro(409, "voce ja tem esse cosmetico")
            if item["preco"] > p["ouro"]: raise Erro(400, "ouro insuficiente")
            con.execute("UPDATE personagens SET ouro=ouro-? WHERE id=?", (item["preco"], pid))
            con.execute("INSERT INTO cosmeticos VALUES(?,?)", (pid, item["id"])); con.commit()
            return self.responder(200, {"ok": True, "item": item, "ouro": p["ouro"] - item["preco"]})

        if metodo == "POST" and path == "/api/pvp/atacar":
            if p["mundo"] != "pvp": raise Erro(403, "mundo PvE: sem ataque a jogador")
            alvo = achar_personagem(con, b.get("alvo_id") or b.get("alvo"))
            if alvo["mundo"] != "pvp" or not alvo["online"] or alvo["banido"]:
                raise Erro(400, "alvo nao esta online no mundo PvP")
            if alvo["z"] != p["z"] or math.hypot(alvo["x"]-p["x"], alvo["y"]-p["y"]) > 2.6:
                raise Erro(400, "alvo longe demais")
            dano = max(1, 5 + p["nivel"] * 2)
            hp = max(0, alvo["hp"] - dano)
            morreu = hp == 0
            if morreu: hp = 100  # renasce na praca com HP cheio
            con.execute("UPDATE personagens SET hp=? WHERE id=?", (hp, alvo["id"]))
            con.execute("INSERT INTO chat(de_id,de_nick,canal,texto,mundo,ts) VALUES(?,?,?,?,?,?)",
                        (pid, p["nick"], "pvp", f"[PvP] {p['nick']} causou {dano} em {alvo['nick']}" + (" e venceu!" if morreu else ""), "pvp", time.time()))
            con.commit()
            return self.responder(200, {"ok": True, "dano": dano, "alvo_hp": hp, "morreu": morreu, "alvo": alvo["nick"]})

        raise Erro(404, "rota nao encontrada")

    # ---------- admin ----------
    def rota_admin(self, con, metodo, path, b):
        if metodo == "GET" and path == "/api/admin/resumo":
            def conta(sql): return con.execute(sql).fetchone()["c"]
            return self.responder(200, {
                "usuarios": conta("SELECT COUNT(*) c FROM usuarios"),
                "personagens": conta("SELECT COUNT(*) c FROM personagens"),
                "online_pvp": conta("SELECT COUNT(*) c FROM personagens WHERE mundo='pvp' AND online=1"),
                "online_pve": conta("SELECT COUNT(*) c FROM personagens WHERE mundo='pve' AND online=1"),
                "reports": conta("SELECT COUNT(*) c FROM reports"),
                "flags_anti_cheat": conta("SELECT COUNT(*) c FROM flags"),
                "banidos": conta("SELECT COUNT(*) c FROM personagens WHERE banido=1"),
                "guildas": conta("SELECT COUNT(*) c FROM guildas"),
                "temporada": con.execute("SELECT valor FROM config WHERE chave='temporada'").fetchone()["valor"]})
        if metodo == "GET" and path == "/api/admin/jogadores":
            rows = con.execute("SELECT * FROM personagens ORDER BY criado").fetchall()
            return self.responder(200, {"jogadores": [
                {**pers_dict(con, r), "banido": bool(r["banido"]), "motivo_ban": r["motivo_ban"],
                 "flags": con.execute("SELECT COUNT(*) c FROM flags WHERE personagem_id=?", (r["id"],)).fetchone()["c"]}
                for r in rows]})
        if metodo == "GET" and path == "/api/admin/reports":
            rows = con.execute("SELECT * FROM reports ORDER BY id DESC LIMIT 100").fetchall()
            return self.responder(200, {"reports": [dict(r) for r in rows]})
        if metodo == "POST" and path in ("/api/admin/banir", "/api/admin/desbanir"):
            alvo = achar_personagem(con, b.get("personagem_id") or b.get("alvo") or b.get("nick"))
            if path.endswith("banir"):
                con.execute("UPDATE personagens SET banido=1, online=0, motivo_ban=? WHERE id=?",
                            (str(b.get("motivo") or "banido pela moderacao"), alvo["id"]))
            else:
                con.execute("UPDATE personagens SET banido=0, motivo_ban=NULL WHERE id=?", (alvo["id"],))
            con.commit()
            return self.responder(200, {"ok": True, "personagem_id": alvo["id"],
                                        "banido": path.endswith("banir")})
        if metodo == "POST" and path == "/api/admin/evento":
            titulo, texto = str(b.get("titulo") or "").strip(), str(b.get("texto") or b.get("descricao") or "").strip()
            if not titulo: raise Erro(400, "titulo obrigatorio")
            cur = con.execute("INSERT INTO eventos(titulo,texto,ts) VALUES(?,?,?)", (titulo, texto, time.time()))
            con.commit()
            return self.responder(201, {"ok": True, "evento_id": cur.lastrowid})
        if metodo == "POST" and path == "/api/admin/temporada":
            nome = str(b.get("nome") or b.get("temporada") or "").strip()
            if not nome: raise Erro(400, "nome obrigatorio")
            con.execute("INSERT INTO config VALUES('temporada',?) ON CONFLICT(chave) DO UPDATE SET valor=?",
                        (nome, nome)); con.commit()
            return self.responder(200, {"ok": True, "temporada": nome})
        if metodo == "GET" and path == "/api/admin/backup":
            tabelas = [r["name"] for r in con.execute(
                "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'")]
            dump = {t: [dict(r) for r in con.execute(f"SELECT * FROM {t}")] for t in tabelas}
            # nunca exporta hash de senha no backup
            for u in dump.get("usuarios", []): u.pop("senha_hash", None); u.pop("salt", None)
            return self.responder(200, {"backup_em": time.time(), "versao": VERSAO, "tabelas": dump},
                                  download="h4miragem-backup.json")
        raise Erro(404, "rota admin nao encontrada")

PAGINA_RAIZ = """<!doctype html><html lang="pt-BR"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1"><title>H4 Miragem — Servidor</title>
<style>body{background:#0d0a06;color:#f3e5c3;font-family:system-ui,sans-serif;text-align:center;padding:48px 16px}
h1{color:#e8b64c}code{background:#241a0d;padding:2px 8px;border-radius:6px}a{color:#e8b64c}</style></head>
<body><h1>⚔️ H4 Miragem</h1><p>Servidor online no ar.</p>
<p>Status: <code>/api/status</code> · Admin: <a href="/admin">/admin</a></p></body></html>"""

PAGINA_ADMIN = """<!doctype html><html lang="pt-BR"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1"><title>H4 Miragem — Admin</title>
<style>
body{background:#0d0a06;color:#f3e5c3;font-family:system-ui,sans-serif;margin:0;padding:20px}
h1,h2{color:#e8b64c} .card{background:#1a130a;border:1px solid #4a3517;border-radius:12px;padding:16px;margin:14px 0}
input,button{background:#241a0d;color:#f3e5c3;border:1px solid #6b4e1e;border-radius:8px;padding:9px 12px;margin:4px 4px 4px 0}
button{cursor:pointer;background:#6b4e1e;font-weight:600} button:hover{background:#8a6526}
table{width:100%;border-collapse:collapse;font-size:14px} td,th{border-bottom:1px solid #3a2a12;padding:6px;text-align:left}
pre{white-space:pre-wrap;word-break:break-word;font-size:13px} .erro{color:#ff8a7a}
</style></head><body>
<h1>⚔️ H4 Miragem — Painel Administrador</h1>
<div class="card"><h2>Login admin</h2>
<input id="token" type="password" placeholder="Token admin (H4_ADMIN_TOKEN)" size="38">
<button onclick="entrar()">Entrar</button> <span id="msg"></span></div>
<div class="card"><h2>Resumo</h2><pre id="resumo">—</pre>
<button onclick="carregar()">Atualizar tudo</button>
<button onclick="backup()">Baixar backup JSON</button></div>
<div class="card"><h2>Jogadores</h2><div id="jogadores">—</div></div>
<div class="card"><h2>Reports</h2><div id="reports">—</div></div>
<div class="card"><h2>Ações</h2>
<input id="alvo" placeholder="ID do personagem (H4-XXXXXX)" size="26">
<input id="motivo" placeholder="Motivo do ban" size="26">
<button onclick="banir(true)">Banir</button><button onclick="banir(false)">Desbanir</button><br>
<input id="evTitulo" placeholder="Título do evento" size="26">
<input id="evTexto" placeholder="Texto do evento" size="40">
<button onclick="evento()">Publicar evento</button><br>
<input id="temporada" placeholder="Nova temporada (ex.: Temporada 2)" size="32">
<button onclick="novaTemporada()">Trocar temporada</button></div>
<script>
const $=id=>document.getElementById(id);
const tok=()=>sessionStorage.getItem('h4admin')||'';
async function api(path,opts={}){const r=await fetch(path,{...opts,headers:{'Content-Type':'application/json','X-Admin-Token':tok()}});
 const d=await r.json().catch(()=>({})); if(!r.ok) throw new Error(d.erro||('HTTP '+r.status)); return d;}
function entrar(){sessionStorage.setItem('h4admin',$('token').value.trim());carregar();}
async function carregar(){try{
 $('resumo').textContent=JSON.stringify(await api('/api/admin/resumo'),null,2);
 const j=await api('/api/admin/jogadores');
 $('jogadores').innerHTML='<table><tr><th>ID</th><th>Nick</th><th>Mundo</th><th>Nv</th><th>Ouro</th><th>Online</th><th>Banido</th><th>Flags</th></tr>'+
  j.jogadores.map(p=>`<tr><td>${p.id}</td><td>${p.nick}</td><td>${p.mundo}</td><td>${p.nivel}</td><td>${p.ouro}</td><td>${p.online?'sim':'não'}</td><td>${p.banido?'SIM':'-'}</td><td>${p.flags}</td></tr>`).join('')+'</table>';
 const r=await api('/api/admin/reports');
 $('reports').innerHTML=r.reports.length?'<table><tr><th>De</th><th>Alvo</th><th>Motivo</th><th>Detalhe</th></tr>'+
  r.reports.map(x=>`<tr><td>${x.de_id}</td><td>${x.alvo_id}</td><td>${x.motivo}</td><td>${x.detalhe||''}</td></tr>`).join('')+'</table>':'Nenhum report.';
 $('msg').textContent='✓ conectado';$('msg').className='';
}catch(e){$('msg').textContent='Erro: '+e.message;$('msg').className='erro';}}
async function banir(b){try{await api(b?'/api/admin/banir':'/api/admin/desbanir',{method:'POST',
 body:JSON.stringify({personagem_id:$('alvo').value.trim(),motivo:$('motivo').value})});carregar();}
 catch(e){alert(e.message);}}
async function evento(){try{await api('/api/admin/evento',{method:'POST',
 body:JSON.stringify({titulo:$('evTitulo').value,texto:$('evTexto').value})});alert('Evento publicado!');}
 catch(e){alert(e.message);}}
async function novaTemporada(){try{await api('/api/admin/temporada',{method:'POST',
 body:JSON.stringify({nome:$('temporada').value})});carregar();}catch(e){alert(e.message);}}
async function backup(){try{const d=await api('/api/admin/backup');
 const a=document.createElement('a');a.href=URL.createObjectURL(new Blob([JSON.stringify(d,null,2)],{type:'application/json'}));
 a.download='h4miragem-backup.json';a.click();}catch(e){alert(e.message);}}
if(tok())carregar();
</script></body></html>"""

def main():
    init_db()
    porta = int(os.environ.get("PORT", "8765"))
    srv = ThreadingHTTPServer(("0.0.0.0", porta), Handler)
    print(f"H4 Miragem servidor v{VERSAO} na porta {porta} (banco: {DB_PATH})", flush=True)
    srv.serve_forever()

if __name__ == "__main__":
    main()
