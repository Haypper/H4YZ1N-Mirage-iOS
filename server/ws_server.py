#!/usr/bin/env python3
"""H4 Miragem — servidor WebSocket autoritativo (stdlib pura, sem pip).
Rodar: python3 ws_server.py [porta=8766]
Produção: atrás de proxy WSS (Caddy/Nginx/Cloudflare Tunnel). Sem hospedagem
pública não há jogadores reais simultâneos — o cliente diz isso na tela.
Autoritativo: conta (PBKDF2), personagem/inventário/ouro no SQLite, movimento
com velocidade máxima, combate/loot/XP calculados no servidor, chat, party/guild.
"""
import base64, hashlib, json, math, os, random, socket, sqlite3, struct, threading, time
from pathlib import Path

DB = Path(__file__).with_name("h4miragem_ws.db")
db = sqlite3.connect(DB, check_same_thread=False); lock = threading.Lock()
db.executescript("""
CREATE TABLE IF NOT EXISTS accounts(user TEXT PRIMARY KEY,salt BLOB,hash BLOB);
CREATE TABLE IF NOT EXISTS chars(user TEXT PRIMARY KEY,name TEXT,cls TEXT,look TEXT,x REAL,y REAL,lv INT,xp INT,gold INT,hp INT,mp INT,inv TEXT,guild TEXT,party TEXT);
CREATE TABLE IF NOT EXISTS chat(id INTEGER PRIMARY KEY AUTOINCREMENT,ch TEXT,name TEXT,msg TEXT,t REAL);
"""); db.commit()
CLASSES = {"guerreiro":(150,40,20),"cavaleiro":(190,45,16),"arqueiro":(115,60,18),
           "mago":(100,120,15),"druida":(125,100,14),"paladino":(165,80,17)}
# criaturas autoritativas (posição em tiles, mapa 260x190)
MON = []
for i,(kind,x,y,hp,xp,gold) in enumerate([
 ("slime",120,80,40,12,8),("slime",140,110,40,12,8),("wolf",60,40,80,30,20),
 ("scorpion",210,140,90,35,28),("ghost",40,150,100,45,40),("orc",180,60,140,60,55),
 ("dragon",235,30,900,500,900)]):
    MON.append(dict(id=i,kind=kind,x=x,y=y,hp=hp,maxhp=hp,xp=xp,gold=gold,respawn=0))
clients = {}  # conn -> char dict

def pw_hash(pw, salt): return hashlib.pbkdf2_hmac("sha256", pw.encode(), salt, 120_000)
def pub(c): return {k:c[k] for k in ("id","name","cls","look","x","y","lv","hp","mp","guild")}
def save(c):
    with lock:
        db.execute("UPDATE chars SET x=?,y=?,lv=?,xp=?,gold=?,hp=?,mp=?,inv=?,guild=?,party=? WHERE user=?",
                   (c["x"],c["y"],c["lv"],c["xp"],c["gold"],c["hp"],c["mp"],json.dumps(c["inv"]),c["guild"],c["party"],c["user"]))
        db.commit()

class WS:
    def __init__(self, conn): self.c = conn; self.buf = b""; self.send_lock = threading.Lock()
    def handshake(self):
        data = b""
        while b"\r\n\r\n" not in data:
            chunk = self.c.recv(4096)
            if not chunk: return False
            data += chunk
        key = ""
        for line in data.decode(errors="ignore").split("\r\n"):
            if line.lower().startswith("sec-websocket-key:"): key = line.split(":",1)[1].strip()
        if not key: return False
        accept = base64.b64encode(hashlib.sha1((key+"258EAFA5-E914-47DA-95CA-C5AB0DC85B11").encode()).digest()).decode()
        self.c.sendall(f"HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: {accept}\r\n\r\n".encode())
        return True
    def recv(self):
        while len(self.buf) < 2:
            d = self.c.recv(4096)
            if not d: return None
            self.buf += d
        b0,b1 = self.buf[0],self.buf[1]; op = b0 & 15; ln = b1 & 127; off = 2
        if ln == 126:
            while len(self.buf) < 4: self.buf += self.c.recv(4096)
            ln = struct.unpack(">H", self.buf[2:4])[0]; off = 4
        elif ln == 127:
            while len(self.buf) < 10: self.buf += self.c.recv(4096)
            ln = struct.unpack(">Q", self.buf[2:10])[0]; off = 10
        masked = b1 & 128
        if masked:
            while len(self.buf) < off+4: self.buf += self.c.recv(4096)
            mask = self.buf[off:off+4]; off += 4
        while len(self.buf) < off+ln:
            d = self.c.recv(65536)
            if not d: return None
            self.buf += d
        payload = bytearray(self.buf[off:off+ln]); self.buf = self.buf[off+ln:]
        if masked:
            for i in range(ln): payload[i] ^= mask[i % 4]
        if op == 8: return None
        if op == 9: self._frame(10, bytes(payload)); return self.recv()
        return payload.decode(errors="ignore")
    def _frame(self, op, payload):
        head = bytes([128|op])
        if len(payload) < 126: head += bytes([len(payload)])
        elif len(payload) < 65536: head += bytes([126]) + struct.pack(">H", len(payload))
        else: head += bytes([127]) + struct.pack(">Q", len(payload))
        with self.send_lock: self.c.sendall(head + payload)
    def send(self, obj): self._frame(1, json.dumps(obj).encode())

def broadcast(obj, near=None):
    for ws,c in list(clients.items()):
        if near and math.hypot(c["x"]-near[0], c["y"]-near[1]) > 60: continue
        try: ws.send(obj)
        except Exception: pass

def snapshot(c):
    players = [pub(o) for o in clients.values() if math.hypot(o["x"]-c["x"], o["y"]-c["y"]) <= 60]
    mons = [dict(id=m["id"],kind=m["kind"],x=m["x"],y=m["y"],hp=m["hp"]) for m in MON if m["hp"]>0]
    return {"t":"snapshot","players":players,"monsters":mons,"you":pub(c)}

def handle(conn, addr):
    ws = WS(conn); char = None
    try:
        if not ws.handshake(): return
        last_move = time.time(); last_atk = 0
        while True:
            raw = ws.recv()
            if raw is None: break
            try: d = json.loads(raw)
            except Exception: continue
            t = d.get("t")
            if t in ("register","login"):
                user = str(d.get("user",""))[:24].strip(); pw = str(d.get("pass",""))
                if len(user) < 3 or len(pw) < 4: ws.send({"t":"error","msg":"usuário 3+ e senha 4+"}); continue
                with lock:
                    row = db.execute("SELECT salt,hash FROM accounts WHERE user=?", (user,)).fetchone()
                    if t == "register":
                        if row: ws.send({"t":"error","msg":"usuário já existe"}); continue
                        salt = os.urandom(16)
                        db.execute("INSERT INTO accounts VALUES(?,?,?)", (user,salt,pw_hash(pw,salt)))
                        cls = d.get("cls") if d.get("cls") in CLASSES else "guerreiro"
                        hp,mp,_ = CLASSES[cls]
                        db.execute("INSERT INTO chars VALUES(?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
                            (user,str(d.get("name",user))[:16],cls,str(d.get("look","#7b2cff"))[:9],130,95,1,0,100,hp,mp,json.dumps({"pocao_vida":2}),"",""))
                        db.commit()
                    elif not row or pw_hash(pw,row[0]) != row[1]:
                        ws.send({"t":"error","msg":"usuário/senha inválidos"}); continue
                    r = db.execute("SELECT name,cls,look,x,y,lv,xp,gold,hp,mp,inv,guild,party FROM chars WHERE user=?",(user,)).fetchone()
                char = dict(zip(("name","cls","look","x","y","lv","xp","gold","hp","mp","inv","guild","party"),r))
                char.update(user=user,id=user,inv=json.loads(char["inv"] or "{}"))
                clients[ws] = char
                ws.send({"t":"welcome","you":pub(char),"online":len(clients)})
                ws.send(snapshot(char)); broadcast(snapshot(char),(char["x"],char["y"]))
            elif not char:
                ws.send({"t":"error","msg":"faça login primeiro"})
            elif t == "move":
                x,y = float(d.get("x",char["x"])), float(d.get("y",char["y"]))
                now = time.time(); dt = max(now-last_move,.01)
                if not (0 <= x <= 260 and 0 <= y <= 190): continue
                if math.hypot(x-char["x"],y-char["y"]) / dt > 14:  # velocidade ilegal: ignora
                    ws.send({"t":"error","msg":"movimento recusado (velocidade)"}); continue
                char["x"],char["y"] = x,y; last_move = now
                broadcast(snapshot(char),(x,y))
            elif t == "attack":
                now = time.time()
                if now-last_atk < .8: continue
                last_atk = now
                m = next((m for m in MON if m["id"]==d.get("monster") and m["hp"]>0), None)
                if not m or math.hypot(m["x"]-char["x"],m["y"]-char["y"]) > 3: continue
                dmg = CLASSES[char["cls"]][2] + char["lv"]*2 + random.randint(0,6)
                m["hp"] -= dmg
                if m["hp"] <= 0:
                    m["respawn"] = now+30; char["xp"] += m["xp"]; char["gold"] += m["gold"]
                    item = {"slime":"gosma","wolf":"pele_lobo","dragon":"escama_dragao"}.get(m["kind"])
                    if item: char["inv"][item] = char["inv"].get(item,0)+1
                    while char["xp"] >= char["lv"]*100: char["xp"] -= char["lv"]*100; char["lv"] += 1
                    save(char); ws.send({"t":"loot","xp":m["xp"],"gold":m["gold"],"item":item})
                broadcast(snapshot(char),(char["x"],char["y"]))
            elif t == "chat":
                msg = str(d.get("msg",""))[:120]; ch = str(d.get("ch","global"))[:20]
                if msg:
                    with lock:
                        db.execute("INSERT INTO chat(ch,name,msg,t) VALUES(?,?,?,?)",(ch,char["name"],msg,time.time())); db.commit()
                    broadcast({"t":"chat","ch":ch,"from":char["name"],"msg":msg})
            elif t in ("guild","party"):
                char[t] = str(d.get("name",""))[:24]; save(char); ws.send(snapshot(char))
            elif t == "save": save(char); ws.send({"t":"saved"})
    except Exception:
        pass
    finally:
        if char: save(char)
        clients.pop(ws,None)
        try: conn.close()
        except Exception: pass

def respawn_loop():
    while True:
        now = time.time()
        for m in MON:
            if m["hp"] <= 0 and m["respawn"] and now >= m["respawn"]: m["hp"] = m["maxhp"]
        time.sleep(2)

if __name__ == "__main__":
    import sys
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8766
    threading.Thread(target=respawn_loop,daemon=True).start()
    srv = socket.socket(socket.AF_INET,socket.SOCK_STREAM)
    srv.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR,1)
    srv.bind(("0.0.0.0",port)); srv.listen(64)
    print(f"H4 Miragem WS autoritativo em ws://0.0.0.0:{port} (produção: WSS na frente)",flush=True)
    while True:
        c,a = srv.accept(); threading.Thread(target=handle,args=(c,a),daemon=True).start()
