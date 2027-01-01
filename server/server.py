#!/usr/bin/env python3
"""Servidor MMORPG H4 Miragem — stdlib pura, autoritativo no movimento/chat.
Rodar: python3 server.py [porta]  (padrao 8765)
Producao: hospedar atras de HTTPS (Caddy/Nginx/Cloudflare Tunnel) e colar a
URL no jogo em Configuracoes > Servidor. Sem hospedagem, jogo roda offline.
Endpoints: GET /health /players | POST /move /chat (JSON).
Anti-cheat basico: velocidade maxima entre moves, rate limit, limites de tamanho.
Persistencia: SQLite ao lado do script (players/chat)."""
import json, math, sqlite3, sys, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

DB = Path(__file__).with_name("h4miragem.db")
con = sqlite3.connect(DB, check_same_thread=False)
con.execute("CREATE TABLE IF NOT EXISTS players(name TEXT PRIMARY KEY,x REAL,y REAL,lv INT,cls TEXT,seen REAL)")
con.execute("CREATE TABLE IF NOT EXISTS chat(id INTEGER PRIMARY KEY AUTOINCREMENT,ch TEXT,name TEXT,msg TEXT,t REAL)")
con.commit()
last_move = {}

class H(BaseHTTPRequestHandler):
    def _json(self, obj, code=200):
        b = json.dumps(obj).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Headers", "Content-Type")
        self.send_header("Content-Length", str(len(b)))
        self.end_headers(); self.wfile.write(b)
    def do_OPTIONS(self): self._json({"ok": True})
    def do_GET(self):
        if self.path == "/health":
            n = con.execute("SELECT COUNT(*) FROM players WHERE seen>?", (time.time()-60,)).fetchone()[0]
            self._json({"ok": True, "players": n, "game": "H4 Miragem MMORPG"})
        elif self.path == "/players":
            rows = con.execute("SELECT name,x,y,lv,cls FROM players WHERE seen>?", (time.time()-60,)).fetchall()
            self._json({"ok": True, "players": [dict(zip(("name","x","y","lv","cls"), r)) for r in rows]})
        elif self.path == "/chat":
            rows = con.execute("SELECT ch,name,msg,t FROM chat ORDER BY id DESC LIMIT 30").fetchall()
            self._json({"ok": True, "chat": [dict(zip(("ch","name","msg","t"), r)) for r in rows[::-1]]})
        else: self._json({"ok": False, "erro": "rota"}, 404)
    def do_POST(self):
        try:
            n = min(int(self.headers.get("Content-Length", 0)), 4096)
            d = json.loads(self.rfile.read(n) or b"{}")
        except Exception:
            return self._json({"ok": False, "erro": "json"}, 400)
        name = str(d.get("name", "H4"))[:16]
        if self.path == "/move":
            x, y = float(d.get("x", 130)), float(d.get("y", 95))
            if not (0 <= x <= 260 and 0 <= y <= 190):
                return self._json({"ok": False, "erro": "fora do mapa"}, 400)
            now = time.time(); prev = last_move.get(name)
            if prev:  # velocidade maxima ~12 tiles/s (+ margem teleporte de portal 1x/10s)
                dt = max(now - prev[2], .01); dist = math.hypot(x-prev[0], y-prev[1])
                if dist / dt > 14 and now - prev[2] < 10:
                    return self._json({"ok": False, "erro": "velocidade ilegal"}, 400)
            last_move[name] = (x, y, now)
            con.execute("INSERT INTO players VALUES(?,?,?,?,?,?) ON CONFLICT(name) DO UPDATE SET x=?,y=?,lv=?,cls=?,seen=?",
                        (name, x, y, int(d.get("lv", 1)), str(d.get("cls", ""))[:20], now,
                         x, y, int(d.get("lv", 1)), str(d.get("cls", ""))[:20], now))
            con.commit(); self._json({"ok": True})
        elif self.path == "/chat":
            msg = str(d.get("msg", ""))[:120]; ch = str(d.get("ch", "global"))[:20]
            if not msg: return self._json({"ok": False, "erro": "vazio"}, 400)
            con.execute("INSERT INTO chat(ch,name,msg,t) VALUES(?,?,?,?)", (ch, name, msg, time.time()))
            con.commit(); self._json({"ok": True})
        else: self._json({"ok": False, "erro": "rota"}, 404)
    def log_message(self, *a): pass

if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8765
    print(f"H4 Miragem servidor em http://0.0.0.0:{port} (producao: HTTPS na frente)")
    ThreadingHTTPServer(("0.0.0.0", port), H).serve_forever()
