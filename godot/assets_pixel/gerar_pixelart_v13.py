#!/usr/bin/env python3
# H4 Miragem v13 - personagens/NPCs em pixel-art original estilo classico
# (referencia de estilo: sprites 2D top-down tipo Tibia/ArtStation 2BK35v;
#  arte desenhada por codigo aqui, nenhum asset copiado). © H4YZ1N
# Grade logica 24x32 ampliada x2 (NEAREST) -> 48x64, contorno escuro,
# cores chapadas com 3 tons, outfit/mochila/arma por profissao.
import base64, json, os
from PIL import Image, ImageDraw

BASE = os.path.dirname(os.path.abspath(__file__))
OUT = (24, 18, 28, 255)

def shade(c, f):
    return tuple(max(0, min(255, int(v * f))) for v in c)

class Tela:
    def __init__(self):
        self.im = Image.new("RGBA", (24, 32), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im)
    def r(self, x, y, w, h, c):
        self.d.rectangle([x, y, x + w - 1, y + h - 1], fill=c + (255,))
    def p(self, pts, c):
        self.d.polygon(pts, fill=c + (255,))
    def px(self, x, y, c):
        self.d.point((x, y), fill=c + (255,))
    def fim(self):
        a = self.im.load()
        solid = [[a[x, y][3] > 0 for x in range(24)] for y in range(32)]
        for y in range(32):
            for x in range(24):
                if not solid[y][x] and any(
                        0 <= x + dx < 24 and 0 <= y + dy < 32 and solid[y + dy][x + dx]
                        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    a[x, y] = OUT
        return self.im.resize((48, 64), Image.NEAREST)

PELE = (232, 184, 144)
PELE2 = (198, 142, 102)
PELE3 = (150, 102, 70)

def personagem(direcao="down", passo=0, ataque=False, pele=PELE, cabelo=(74, 48, 30),
               estilo_cabelo="curto", torso=(150, 158, 172), pernas=(58, 62, 78),
               botas=(52, 36, 24), capa=None, avental=None, chapeu=None, capuz=None,
               elmo=False, barba=None, arma=None, escudo=False, mochila=None,
               vestido=False, cruz=False, cinto=(74, 50, 30)):
    t = Tela()
    bob = -1 if passo in (1, 3) else 0
    # capa atras (so frente/costas)
    if capa and direcao in ("down", "up"):
        t.p([(6, 9 + bob), (17, 9 + bob), (20, 30), (3, 30)], capa)
        t.p([(6, 9 + bob), (9, 9 + bob), (6, 30), (3, 30)], shade(capa, 0.68))
        t.p([(15, 9 + bob), (17, 9 + bob), (20, 30), (17, 30)], shade(capa, 1.2))
        t.r(6, 9 + bob, 12, 2, shade(capa, 1.3))
    if capa and direcao in ("left", "right"):
        s = 1 if direcao == "right" else -1
        cx = 11 - s * 4
        t.p([(cx, 9 + bob), (cx + s * 3, 9 + bob), (cx - s * 2, 29), (cx - s * 5, 29)], capa)
    # mochila (costas/lado)
    if mochila and direcao == "up":
        t.r(7, 12 + bob, 10, 10, mochila); t.r(7, 12 + bob, 10, 3, shade(mochila, 1.25))
        t.r(9, 17 + bob, 6, 4, shade(mochila, 0.75)); t.r(11, 15 + bob, 2, 2, (216, 176, 72))
    # pernas com passo alternado
    lp = [0, -2, 0, 2][passo]; rp = -lp
    if vestido:
        t.p([(8, 18 + bob), (15, 18 + bob), (18, 29), (5, 29)], torso)
        t.p([(8, 18 + bob), (11, 18 + bob), (9, 29), (5, 29)], shade(torso, 0.75))
        t.r(8, 29, 3, 2, botas); t.r(13, 29, 3, 2, botas)
    elif direcao in ("left", "right"):
        s = 1 if direcao == "right" else -1
        for off, cor in ((lp, shade(pernas, 0.8)), (rp, pernas)):
            x = 10 + s * off
            t.r(x, 21 + bob, 4, 7, cor)
            t.r(x + (1 if s > 0 else -1), 28, 4, 3, botas)
    else:
        t.r(8, 21 + bob + max(0, lp), 3, 7 - max(0, lp), pernas)
        t.r(13, 21 + bob + max(0, rp), 3, 7 - max(0, rp), shade(pernas, 0.85))
        t.r(7, 28 + max(0, lp), 4, 3, botas); t.r(13, 28 + max(0, rp), 4, 3, botas)
        t.r(7, 28 + max(0, lp), 4, 1, shade(botas, 1.4))
        t.r(13, 28 + max(0, rp), 4, 1, shade(botas, 1.4))
    # torso / outfit
    t.r(7, 12 + bob, 10, 10, torso)
    t.r(7, 12 + bob, 3, 10, shade(torso, 0.72))
    t.r(14, 12 + bob, 3, 10, shade(torso, 1.16))
    t.r(7, 12 + bob, 10, 2, shade(torso, 1.28))          # ombros
    t.r(10, 14 + bob, 4, 6, shade(torso, 0.9))            # peito
    if avental:
        t.r(9, 14 + bob, 6, 9, avental); t.r(9, 14 + bob, 2, 9, shade(avental, 0.75))
        t.r(10, 17 + bob, 4, 3, shade(avental, 1.18))     # bolso
    if cruz:
        t.r(11, 14 + bob, 2, 6, (206, 40, 52)); t.r(9, 15 + bob, 6, 2, (206, 40, 52))
    t.r(7, 20 + bob, 10, 2, cinto); t.r(11, 20 + bob, 2, 2, (216, 176, 72))
    # bracos (balanco oposto as pernas)
    ab = [0, 1, 0, -1][passo]
    if direcao in ("left", "right"):
        s = 1 if direcao == "right" else -1
        t.r(10 - s * 2, 13 + bob - ab, 3, 7, shade(torso, 0.8))
        t.r(11 + s * 2, 13 + bob + ab, 3, 7, torso)
        t.r(11 + s * 2, 20 + bob + ab, 3, 2, pele)
    else:
        t.r(4, 13 + bob + ab, 3, 7, shade(torso, 0.85)); t.r(4, 20 + bob + ab, 3, 2, pele)
        ay = 16 + bob if ataque else 13 + bob - ab
        t.r(17, ay, 3, 7, shade(torso, 0.85)); t.r(17, ay + 7, 3, 2, pele)
    # cabeca
    hx = 8 if direcao in ("down", "up") else (9 if direcao == "right" else 7)
    t.r(hx, 3 + bob, 8, 9, pele)
    t.r(hx, 3 + bob, 2, 9, shade(pele, 0.86))
    t.r(hx + 6, 3 + bob, 2, 9, shade(pele, 1.06))
    if direcao == "down":
        t.px(hx + 2, 7 + bob, (30, 24, 30)); t.px(hx + 5, 7 + bob, (30, 24, 30))
        t.r(hx + 3, 10 + bob, 2, 1, shade(pele, 0.6))
        t.px(hx + 1, 9 + bob, shade(pele, 0.92)); t.px(hx + 6, 9 + bob, shade(pele, 0.92))
    elif direcao in ("left", "right"):
        ex = hx + (5 if direcao == "right" else 2)
        t.px(ex, 7 + bob, (30, 24, 30))
    if barba and direcao != "up":
        t.r(hx, 8 + bob, 8, 5, barba); t.r(hx + 2, 13 + bob, 4, 3, barba)
        t.r(hx, 8 + bob, 2, 5, shade(barba, 0.75))
        if direcao == "down":
            t.px(hx + 2, 7 + bob, (30, 24, 30)); t.px(hx + 5, 7 + bob, (30, 24, 30))
    # cabelo / chapeu / capuz / elmo
    if capuz:
        t.p([(hx - 1, 2 + bob), (hx + 9, 2 + bob), (hx + 10, 12 + bob),
             (hx + 7, 12 + bob), (hx + 7, 4 + bob), (hx + 1, 4 + bob),
             (hx + 1, 12 + bob), (hx - 2, 12 + bob)], capuz)
        t.r(hx - 1, 2 + bob, 10, 2, shade(capuz, 1.25))
        if direcao == "up":
            t.r(hx, 4 + bob, 8, 8, shade(capuz, 0.85))
    elif elmo:
        t.r(hx - 1, 1 + bob, 10, 6, (168, 176, 188))
        t.r(hx - 1, 1 + bob, 10, 2, (212, 220, 232))
        t.r(hx - 1, 6 + bob, 2, 5, (140, 148, 162)); t.r(hx + 7, 6 + bob, 2, 5, (140, 148, 162))
        t.r(hx + 3, 0 + bob, 2, 2, (196, 44, 44))
        if direcao == "down":
            t.r(hx + 3, 6 + bob, 2, 4, (150, 158, 172))
    elif chapeu:
        t.p([(hx + 4, 0 + bob), (hx + 9, 5 + bob), (hx - 1, 5 + bob)], chapeu)
        t.r(hx - 2, 5 + bob, 12, 2, shade(chapeu, 0.78))
        t.r(hx + 1, 4 + bob, 6, 1, shade(chapeu, 1.3))
    elif cabelo:
        if direcao == "up":
            t.r(hx, 2 + bob, 8, 10, cabelo); t.r(hx, 2 + bob, 8, 2, shade(cabelo, 1.25))
            if estilo_cabelo == "longo":
                t.r(hx - 1, 6 + bob, 10, 9, cabelo)
        else:
            t.r(hx - 1, 2 + bob, 10, 4, cabelo)
            t.r(hx - 1, 2 + bob, 10, 1, shade(cabelo, 1.3))
            t.r(hx - 1, 5 + bob, 2, 4, cabelo); t.r(hx + 7, 5 + bob, 2, 4, cabelo)
            if estilo_cabelo == "longo":
                t.r(hx - 2, 5 + bob, 3, 10, cabelo); t.r(hx + 7, 5 + bob, 3, 10, cabelo)
            elif estilo_cabelo == "moicano":
                t.r(hx + 3, 0 + bob, 2, 3, shade(cabelo, 1.2))
            elif estilo_cabelo == "careca":
                t.r(hx, 3 + bob, 8, 1, shade(pele, 1.08))
    # escudo no braco esquerdo
    if escudo and direcao in ("down", "left"):
        ex = 1 if direcao == "down" else 3
        t.p([(ex, 13 + bob), (ex + 5, 13 + bob), (ex + 5, 20 + bob),
             (ex + 2, 23 + bob), (ex, 20 + bob)], (150, 158, 172))
        t.p([(ex + 1, 14 + bob), (ex + 4, 14 + bob), (ex + 4, 19 + bob),
             (ex + 2, 21 + bob), (ex + 1, 19 + bob)], (40, 84, 180))
        t.px(ex + 2, 16 + bob, (230, 240, 255))
    # arma na mao direita
    if arma:
        if ataque:
            t.d.line([(19, 22), (23, 12)], fill=(212, 220, 232, 255), width=2)
            t.d.line([(17, 20), (20, 22)], fill=(216, 176, 72, 255), width=1)
        elif arma == "espada":
            t.d.line([(19, 22 + bob), (22, 13 + bob)], fill=(212, 220, 232, 255), width=2)
            t.d.line([(18, 20 + bob), (21, 22 + bob)], fill=(216, 176, 72, 255), width=1)
            t.px(19, 23 + bob, (110, 76, 44))
        elif arma == "machado":
            t.d.line([(20, 24 + bob), (21, 14 + bob)], fill=(110, 76, 44, 255), width=2)
            t.p([(20, 12 + bob), (23, 13 + bob), (23, 17 + bob), (20, 18 + bob)], (168, 176, 188))
        elif arma == "martelo":
            t.d.line([(20, 24 + bob), (21, 15 + bob)], fill=(110, 76, 44, 255), width=2)
            t.r(18, 11 + bob, 6, 4, (120, 126, 138)); t.r(18, 11 + bob, 6, 1, (180, 188, 200))
        elif arma == "cajado":
            t.d.line([(20, 30), (20, 9 + bob)], fill=(110, 76, 44, 255), width=2)
            t.d.ellipse([18, 4 + bob, 22, 8 + bob], fill=(120, 220, 255, 255))
            t.px(20, 6 + bob, (240, 252, 255))
        elif arma == "lanca":
            t.d.line([(20, 30), (20, 7 + bob)], fill=(110, 76, 44, 255), width=2)
            t.p([(19, 7 + bob), (21, 7 + bob), (20, 2 + bob)], (212, 220, 232))
        elif arma == "arco":
            for j in range(14):
                x = 19 + int(3 * (1 - abs(j - 6.5) / 6.5))
                t.px(x, 10 + j + bob, (110, 76, 44)); t.px(x + 1, 10 + j + bob, (88, 58, 34))
            t.d.line([(19, 10 + bob), (19, 23 + bob)], fill=(235, 230, 215, 255), width=1)
        elif arma == "picareta":
            t.d.line([(20, 24 + bob), (21, 15 + bob)], fill=(110, 76, 44, 255), width=2)
            t.d.arc([16, 10 + bob, 24, 18 + bob], 200, 340, fill=(150, 158, 172, 255), width=2)
        elif arma == "vara":
            t.d.line([(19, 22 + bob), (23, 8 + bob)], fill=(88, 58, 34, 255), width=1)
            t.d.line([(23, 8 + bob), (23, 16 + bob)], fill=(235, 230, 215, 255), width=1)
            t.px(23, 17 + bob, (216, 60, 60))
        elif arma == "livro":
            t.r(17, 16 + bob, 6, 7, (120, 40, 60)); t.r(18, 17 + bob, 4, 5, (240, 234, 214))
    return t.fim()

JOGADOR = dict(pele=PELE, cabelo=(52, 36, 24), torso=(178, 186, 200),
               pernas=(48, 56, 84), capa=(28, 84, 224), arma="espada",
               escudo=True, mochila=(150, 104, 58))

# arquetipos NPC por profissao (outfit proprio de cada um)
ARQUETIPOS = {
    "npc_anciao": dict(pele=PELE2, cabelo=None, barba=(206, 206, 212),
        torso=(122, 96, 66), pernas=(92, 74, 52), arma="cajado"),
    "npc_mercador": dict(pele=PELE, cabelo=(40, 32, 28), torso=(52, 128, 76),
        pernas=(96, 72, 44), chapeu=(176, 132, 52), mochila=(150, 104, 58)),
    "npc_ferreiro": dict(pele=PELE2, cabelo=None, barba=(60, 44, 34),
        torso=(120, 84, 56), pernas=(74, 60, 48), avental=(92, 64, 42), arma="martelo"),
    "npc_guarda": dict(pele=PELE, cabelo=None, elmo=True, torso=(150, 158, 172),
        pernas=(70, 76, 92), capa=(168, 40, 44), arma="lanca", escudo=True),
    "npc_curandeira": dict(pele=PELE, cabelo=(196, 150, 84), estilo_cabelo="longo",
        torso=(238, 234, 226), pernas=(200, 196, 188), capuz=(226, 220, 208),
        cruz=True, vestido=True),
    "npc_mago": dict(pele=PELE, cabelo=None, barba=(210, 210, 216),
        torso=(96, 52, 160), pernas=(70, 40, 120), chapeu=(96, 52, 160), arma="cajado"),
    "npc_aldeao": dict(pele=PELE, cabelo=(52, 38, 26), torso=(168, 120, 66),
        pernas=(104, 82, 56)),
    "npc_aldeia": dict(pele=PELE, cabelo=(120, 66, 34), estilo_cabelo="longo",
        torso=(176, 84, 96), pernas=(140, 66, 78), vestido=True),
    "npc_banqueiro": dict(pele=PELE, cabelo=(30, 28, 34), torso=(44, 52, 92),
        pernas=(36, 40, 64), cinto=(216, 176, 72), arma="livro"),
    "npc_taverneiro": dict(pele=PELE2, cabelo=(90, 58, 34), barba=(90, 58, 34),
        torso=(150, 96, 54), pernas=(96, 70, 46), avental=(226, 218, 200)),
    "npc_pescador": dict(pele=PELE3, cabelo=(36, 30, 26), torso=(70, 120, 140),
        pernas=(84, 96, 90), chapeu=(206, 178, 110), arma="vara"),
    "npc_lenhador": dict(pele=PELE2, cabelo=(70, 44, 28), barba=(70, 44, 28),
        torso=(120, 52, 44), pernas=(80, 66, 48), arma="machado"),
    "npc_mineiro": dict(pele=PELE3, cabelo=(44, 36, 30), torso=(96, 88, 78),
        pernas=(70, 62, 54), elmo=True, arma="picareta"),
    "npc_alquimista": dict(pele=PELE, cabelo=(60, 120, 90), estilo_cabelo="longo",
        torso=(52, 110, 96), pernas=(44, 84, 74), capuz=(40, 92, 80), arma="livro"),
    "npc_sacerdote": dict(pele=PELE, cabelo=(210, 206, 196), torso=(236, 230, 214),
        pernas=(210, 202, 182), capa=(216, 176, 72), cruz=True, arma="cajado"),
    "npc_arqueira": dict(pele=PELE2, cabelo=(160, 84, 40), estilo_cabelo="longo",
        torso=(74, 120, 62), pernas=(84, 70, 48), capuz=(58, 96, 50), arma="arco"),
    "npc_capitao": dict(pele=PELE, cabelo=None, elmo=True, torso=(60, 72, 120),
        pernas=(48, 56, 92), capa=(28, 84, 180), arma="espada", escudo=True),
    "npc_cigana": dict(pele=PELE3, cabelo=(28, 22, 26), estilo_cabelo="longo",
        torso=(150, 44, 110), pernas=(110, 36, 88), vestido=True, arma="livro"),
    "npc_ferreira": dict(pele=PELE2, cabelo=(176, 70, 36), estilo_cabelo="longo",
        torso=(110, 78, 54), pernas=(74, 60, 48), avental=(80, 56, 38), arma="martelo"),
    "npc_cacadora": dict(pele=PELE, cabelo=(210, 190, 140), estilo_cabelo="longo",
        torso=(190, 200, 210), pernas=(120, 140, 160), capuz=(226, 234, 242), arma="arco"),
    "npc_marinheiro": dict(pele=PELE3, cabelo=(36, 30, 26), barba=(150, 150, 156),
        torso=(52, 84, 140), pernas=(66, 74, 96), chapeu=(40, 60, 110)),
    "npc_herbalista": dict(pele=PELE2, cabelo=(90, 60, 90), estilo_cabelo="longo",
        torso=(104, 130, 70), pernas=(84, 104, 58), vestido=True, mochila=(120, 96, 54)),
    "npc_mercador_deserto": dict(pele=PELE3, cabelo=None, barba=(36, 30, 26),
        torso=(222, 196, 150), pernas=(196, 168, 122), capuz=(240, 224, 186)),
    "npc_guia": dict(pele=PELE, cabelo=(84, 58, 34), torso=(96, 116, 64),
        pernas=(88, 74, 50), chapeu=(120, 96, 54), arma="arco", mochila=(130, 100, 60)),
}

# npc_id (sistemas1024) -> arquetipo
NPC_SPRITE = {
    "ancia_luma": "npc_anciao", "comerciante_capital": "npc_mercador",
    "ferreiro_capital": "npc_ferreiro", "maga_capital": "npc_mago",
    "cacadora_neve": "npc_cacadora", "guia_floresta": "npc_guia",
    "marinheiro_porto": "npc_marinheiro", "ferreira_vulcao": "npc_ferreira",
    "mercador_oasis": "npc_mercador_deserto", "herbalista_pantano": "npc_herbalista",
    "banqueiro_capital": "npc_banqueiro", "taverneiro_capital": "npc_taverneiro",
    "sacerdote_capital": "npc_sacerdote", "capitao_capital": "npc_capitao",
    "pescador_porto": "npc_pescador", "lenhador_floresta": "npc_lenhador",
    "mineiro_vulcao": "npc_mineiro", "alquimista_pantano": "npc_alquimista",
    "arqueira_neve": "npc_arqueira", "cigana_oasis": "npc_cigana",
    "prefeito_colinas": "npc_banqueiro", "ferreiro_colinas": "npc_ferreiro",
    "mercadora_rio": "npc_mercador", "pescador_rio": "npc_pescador",
    "capitao_costa": "npc_capitao", "mercador_costa": "npc_marinheiro",
    "fazendeira_campo": "npc_aldeia", "taverneiro_campo": "npc_taverneiro",
    "mineiro_chefe": "npc_mineiro", "ferreira_minas": "npc_ferreira",
    "aldeao": "npc_aldeao", "aldeia": "npc_aldeia", "guarda": "npc_guarda",
    "ivo": "npc_guarda", "lia": "npc_arqueira", "sibila": "npc_mago",
    "zefa": "npc_curandeira",
}

def salvar(im, sub, nome):
    p = os.path.join(BASE, sub, nome)
    im.save(p, optimize=True)
    with open(p, "rb") as f:
        b64 = base64.b64encode(f.read()).decode()
    with open(p + ".b64", "w") as f:
        f.write(b64)
    return p

def main():
    os.makedirs(os.path.join(BASE, "personagens"), exist_ok=True)
    os.makedirs(os.path.join(BASE, "jogador"), exist_ok=True)
    # jogador: 4 direcoes x 4 passos + idle + attack
    salvar(personagem("down", 0, **JOGADOR), "personagens", "jogador_capa_azul.png")
    salvar(personagem("down", 0, **JOGADOR), "jogador", "idle.png")
    salvar(personagem("down", 0, ataque=True, **JOGADOR), "jogador", "attack.png")
    for direcao in ("down", "up", "left", "right"):
        for passo in range(4):
            salvar(personagem(direcao, passo, **JOGADOR), "jogador",
                   f"{direcao}_{passo}.png")
    # NPCs
    for nome, kw in ARQUETIPOS.items():
        salvar(personagem("down", 0, **kw), "personagens", f"{nome}.png")
    # atlas de prova (fundo xadrez, ampliado x3)
    nomes = ["jogador_capa_azul"] + list(ARQUETIPOS)
    cols, cel = 6, 48 * 3
    linhas = (len(nomes) + cols - 1) // cols
    atlas = Image.new("RGB", (cols * cel, linhas * (64 * 3 + 22)), (38, 42, 52))
    from PIL import ImageDraw as D, ImageFont
    d = D.Draw(atlas)
    try:
        fonte = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 20)
    except Exception:
        fonte = ImageFont.load_default()
    for i, nome in enumerate(nomes):
        im = Image.open(os.path.join(BASE, "personagens", nome + ".png"))
        im = im.resize((cel, 64 * 3), Image.NEAREST)
        x, y = (i % cols) * cel, (i // cols) * (64 * 3 + 22)
        atlas.paste(im, (x, y), im)
        d.text((x + 6, y + 64 * 3 + 2), nome.replace("npc_", ""), font=fonte,
               fill=(235, 238, 245))
    atlas.save(os.path.join(BASE, "personagens_atlas.png"), optimize=True)
    # manifest: npcs por id
    mp = os.path.join(BASE, "manifest.json")
    man = json.load(open(mp))
    man["sprites"]["npcs"] = {k: f"personagens/{v}.png" for k, v in NPC_SPRITE.items()}
    man["sprites"]["jogador"] = "personagens/jogador_capa_azul.png"
    man["sprites"]["npc"] = "personagens/npc_aldeao.png"
    man["nota"] = ("v13 pixel-art original estilo classico (gerar_pixelart_v13.py); "
                   "referencia de estilo ArtStation 2BK35v, nenhum asset copiado. "
                   "© H4YZ1N")
    json.dump(man, open(mp, "w"), indent=1, ensure_ascii=False)
    print("OK jogador 18 frames, arquetipos", len(ARQUETIPOS),
          "npc_ids", len(NPC_SPRITE), "atlas", atlas.size)

if __name__ == "__main__":
    main()
