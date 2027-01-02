class_name Mapa1024
extends RefCounted
## H4 Miragem — mapa ORIGINAL 1024x1024, 16 andares (z0..z15), estilo
## MMORPG 2D top-down classico. © H4YZ1N · @xzfelipezs.
## Nenhum dado, mapa, sprite ou codigo da CipSoft: geracao procedural
## deterministica propria (seed fixa, ruido de valor), 100% offline,
## sem arquivo pack — bioma_em(x,y,z) e analitico O(1), entao o mapa
## inteiro custa 0 bytes no IPA e nao ha pack pra falhar no carregamento.
##
## Andares: z0 topo de torre/pico · z1-z2 torres · z3 picos · z4 montanha
## z5 colinas altas · z6 telhados/muralhas/colinas · z7 SUPERFICIE (18 cidades)
## z8-z9 cavernas · z10-z11 masmorras · z12 catacumbas · z13 gruta de cristal
## z14 lava · z15 fundo (boss). Cada andar do subsolo (z8-z15) tem 1 cidade
## subterranea de verdade (muralha/portoes/praca/ruas/casas) ligada por
## corredor andavel ao hub (531,530), o pouso da escada da Capital.
##
## API (outros setores):
##   carregar() -> bool            carregado() -> bool
##   bioma_em(x,y,z) -> int        tile_em = alias
##   andavel(x,y,z) -> bool        (agua/lava/parede/montanha/arvore bloqueiam)
##   nome_bioma(x,y,z) -> String   cidade_mais_perto(x,y) -> String ("" se longe)
##   cidade_subterranea_mais_perto(x,y,z) -> String ("" se longe/outro andar)
##   todas_cidades() -> [{nome,x,y,z,raio,subterranea},...] (18 + 8 = 26)
##   casa_em(x,y,z=7) -> Dictionary  casa no tile (z7 superficie, z8-15 subsolo)
##   portal_em(x,y,z) -> int       andar destino ou -1
##   portal_destino(x,y,z) -> Vector3i  tile de pouso ou (-1,-1,-1)
##   CIDADES: [[nome,x,y,raio],...]  SPAWN: Vector3 (x,0,y) na Capital, z7
##   CIDADES_SUBTERRANEAS: [[nome,x,y,z,raio],...] 1 por andar z8..z15
##   HUNTS: [[nome,x,y,z,raio,[criaturas]],...] spawns por andar
##   BIOMA_NOME / BIOMA_COR / BIOMA_ANDAVEL indexados pelo id do tile.

const LARGURA := 1024
const ALTURA := 1024
const ANDARES := 16
const CHUNK := 32
const ANDAR_SUPERFICIE := 7
const SPAWN := Vector3(512, 0, 528)
const SEED := 20270101

# ids de tile
const T_AGUA := 0
const T_GRAMA := 1
const T_FLORESTA := 2
const T_DESERTO := 3
const T_PANTANO := 4
const T_NEVE := 5
const T_VULCANICO := 6
const T_CAMPO := 7
const T_CAVERNA := 8
const T_MASMORRA := 9
const T_LAVA := 10
const T_CRISTAL_CHAO := 11
const T_TELHADO := 12
const T_PAVIMENTO := 13
const T_PRAIA := 14
const T_MONTANHA := 15
const T_PAREDE := 16
const T_MADEIRA := 17
const T_CATACUMBA := 18
const T_FUNDO := 19
const T_ESCADA_DESCE := 20
const T_ESCADA_SOBE := 21
const T_ARVORE := 22
const T_ROCHA := 23
const T_MURALHA := 24
const T_COLINA := 25
const T_PONTE := 26
const T_ESTRADA := 27
const T_GELO := 28
const T_CRISTAL_SOLIDO := 30
const T_VAZIO := 31

const BIOMA_NOME := ["Agua", "Planicie da Capital", "Floresta", "Deserto",
	"Pantano", "Neve", "Terras Vulcanicas", "Campo do Sul", "Caverna",
	"Masmorra", "Lava", "Gruta de Cristal", "Telhado", "Cidade", "Praia",
	"Montanha", "Parede", "Interior", "Catacumbas", "Fundo da Miragem",
	"Escada (desce)", "Escada (sobe)", "Arvore", "Rocha", "Muralha",
	"Colina", "Ponte", "Estrada", "Gelo", "?", "Cristal", "Vazio"]
const BIOMA_ANDAVEL := [false, true, true, true, true, true, true, true,
	true, true, false, true, false, true, true, false, false, true, true,
	true, true, true, false, false, false, true, true, true, true, false,
	false, false]
const BIOMA_COR := [Color(0.08, 0.32, 0.72), Color(0.36, 0.62, 0.28),
	Color(0.20, 0.46, 0.22), Color(0.87, 0.73, 0.44), Color(0.28, 0.42, 0.30),
	Color(0.93, 0.95, 0.98), Color(0.36, 0.27, 0.25), Color(0.46, 0.68, 0.33),
	Color(0.42, 0.36, 0.30), Color(0.45, 0.42, 0.50), Color(0.98, 0.38, 0.06),
	Color(0.42, 0.62, 0.72), Color(0.68, 0.30, 0.22), Color(0.62, 0.58, 0.52),
	Color(0.92, 0.80, 0.55), Color(0.52, 0.50, 0.52), Color(0.72, 0.60, 0.46),
	Color(0.58, 0.40, 0.24), Color(0.40, 0.38, 0.44), Color(0.20, 0.16, 0.28),
	Color(0.55, 0.42, 0.28), Color(0.62, 0.48, 0.30), Color(0.16, 0.42, 0.20),
	Color(0.34, 0.31, 0.30), Color(0.58, 0.56, 0.54), Color(0.42, 0.62, 0.30),
	Color(0.55, 0.38, 0.22), Color(0.66, 0.52, 0.34), Color(0.78, 0.90, 0.98),
	Color.MAGENTA, Color(0.55, 0.85, 0.95), Color(0.05, 0.07, 0.14)]

# nome, x, y, raio da muralha
const CIDADES := [
	["Capital Miragem", 512, 512, 48],
	["Cidade da Neve", 512, 215, 36],
	["Cidade da Floresta", 810, 260, 36],
	["Vila do Porto", 280, 270, 36],
	["Forja do Vulcao", 750, 575, 36],
	["Oasis do Sul", 260, 810, 36],
	["Porto do Pantano", 810, 810, 36],
	["Vila das Colinas", 512, 380, 30],
	["Cidade do Rio", 380, 512, 30],
	["Porto da Costa", 880, 512, 30],
	["Vila do Campo", 512, 760, 30],
	["Cidade das Minas", 180, 560, 30],
	["Vila do Norte", 350, 180, 28],
	["Cidade da Praia", 150, 360, 28],
	["Vila da Serra", 650, 180, 28],
	["Cidade do Lago", 620, 880, 28],
	["Cidade das Dunas", 150, 760, 28],
	["Porto do Sul", 880, 700, 28],
]

# nome, x, y, z, raio da muralha — 1 cidade subterranea por andar z8..z15,
# mesmo desenho das da superficie (anel c/ 4 portoes, praca, ruas em cruz,
# casas entraveis) e corredor largura 3 ate o hub (531,530) do andar.
const CIDADES_SUBTERRANEAS := [
	["Cidade das Cavernas", 430, 530, 8, 34],
	["Vila da Pedra Funda", 620, 430, 9, 32],
	["Cidade das Masmorras", 512, 620, 10, 34],
	["Porto Sem Sol", 380, 600, 11, 32],
	["Cidade dos Tumulos", 430, 512, 12, 34],
	["Vila de Cristal", 560, 560, 13, 32],
	["Forja do Abismo", 600, 600, 14, 32],
	["Capital do Fundo", 512, 430, 15, 36],
]
# hub do subsolo: pouso da escada da Capital (512+19, 512+18) em z8..z15;
# os corredores existentes ligam as escadas das 18 cidades ate aqui.
const HUB_SUBSOLO := Vector2i(531, 530)

# nome, x, y, z, raio, criaturas (nomes casam com o loot de sistemas2048.gd)
const HUNTS := [
	["Planicie dos Slimes", 512, 640, 7, 42, ["Slime", "Lobo"]],
	["Floresta dos Lobos", 720, 360, 7, 48, ["Lobo", "Aranha"]],
	["Bosque das Aranhas", 880, 420, 7, 40, ["Aranha", "Orc"]],
	["Deserto dos Escorpioes", 360, 760, 7, 46, ["Escorpiao", "Orc"]],
	["Pantano Sombrio", 720, 760, 7, 46, ["Aranha", "Fantasma"]],
	["Encosta do Vulcao", 860, 640, 7, 40, ["Orc", "Escorpiao"]],
	["Neve dos Esqueletos", 430, 300, 7, 40, ["Esqueleto", "Lobo"]],
	["Caverna dos Orcs", 620, 620, 8, 30, ["Orc", "Aranha"]],
	["Gruta dos Esqueletos", 400, 400, 8, 30, ["Esqueleto", "Slime"]],
	["Caverna Profunda", 700, 300, 9, 32, ["Orc", "Fantasma"]],
	["Masmorra Antiga", 512, 700, 10, 34, ["Esqueleto", "Fantasma"]],
	["Masmorra do Sul", 300, 600, 11, 32, ["Fantasma", "Aranha"]],
	["Catacumbas Reais", 512, 512, 12, 36, ["Esqueleto", "Fantasma"]],
	["Gruta de Cristal", 640, 640, 13, 34, ["Fantasma", "Aranha"]],
	["Rio de Lava", 700, 500, 14, 34, ["Escorpiao", "Orc"]],
	["Fundo da Miragem", 640, 512, 15, 40, ["Dragao da Miragem", "Fantasma"]],
	["Arredores da Capital", 512, 578, 7, 30, ["Lobo", "Aranha"]],
	["Mata do Norte", 350, 250, 7, 36, ["Lobo", "Aranha"]],
	["Costa dos Bandidos", 215, 360, 7, 36, ["Bandido", "Aranha"]],
	["Serra Gelada", 650, 255, 7, 36, ["Esqueleto", "Lobo"]],
	["Margem do Lago", 620, 810, 7, 36, ["Lobo", "Aranha"]],
	["Dunas do Oeste", 225, 760, 7, 36, ["Escorpiao", "Orc"]],
	["Costa do Sul", 820, 655, 7, 36, ["Orc", "Aranha"]],
]

# entradas de hunt na superficie: x, y (buraco/escada p/ z8)
const ENTRADAS := [[760, 330], [300, 760], [760, 760], [620, 430]]
# pe de montanha com escada p/ colinas/telhados (z6) e cadeia ate z3
const MONTANHAS_ESCADA := [[512, 168], [820, 612]]
# v18 dungeon: arena reservada longe de cidade/hunt em cada z8..z15;
# portal de entrada a leste da cidade subterranea do andar.
const DUNGEON_CENTRO := Vector2i(120, 120)
const DUNGEON_MEIA := 24
# v18 arena PvP offline na superficie + portal a leste da Capital
const ARENA_CENTRO := Vector2i(120, 920)
const ARENA_MEIA := 24
const ARENA_PORTAL := Vector2i(566, 512)

static func dungeon_entrada(z: int) -> Vector2i:
	for c in CIDADES_SUBTERRANEAS:
		if int(c[3]) == z:
			return Vector2i(int(c[1]) + int(c[4]) + 8, int(c[2]))
	return Vector2i(-1, -1)

static func dungeon_saida() -> Vector2i:
	return DUNGEON_CENTRO + Vector2i(0, DUNGEON_MEIA - 4)

static func arena_saida() -> Vector2i:
	return ARENA_CENTRO + Vector2i(0, ARENA_MEIA - 4)

var _pronto := false
var _portais := {}  # Vector3i origem -> Vector3i pouso

func carregado() -> bool:
	return _pronto

func carregar() -> bool:
	if _pronto:
		return true
	_portais.clear()
	for c in CIDADES:
		var cx := int(c[1]); var cy := int(c[2])
		# escada da masmorra: desce z7->z15, pouso 1 tile ao lado (escada de volta)
		for z in range(7, 15):
			_portais[Vector3i(cx + 18, cy + 18, z)] = Vector3i(cx + 19, cy + 18, z + 1)
			_portais[Vector3i(cx + 19, cy + 18, z + 1)] = Vector3i(cx + 18, cy + 18, z)
		# torre: sobe z7->z0, pouso 1 tile ao lado (escada de volta)
		for z in range(7, 0, -1):
			_portais[Vector3i(cx - 18, cy - 18, z)] = Vector3i(cx - 17, cy - 18, z - 1)
			_portais[Vector3i(cx - 17, cy - 18, z - 1)] = Vector3i(cx - 18, cy - 18, z)
	for e in ENTRADAS:
		_portais[Vector3i(int(e[0]), int(e[1]), 7)] = Vector3i(int(e[0]) + 1, int(e[1]), 8)
		_portais[Vector3i(int(e[0]) + 1, int(e[1]), 8)] = Vector3i(int(e[0]), int(e[1]), 7)
	for m in MONTANHAS_ESCADA:
		for z in range(7, 3, -1):
			_portais[Vector3i(int(m[0]), int(m[1]), z)] = Vector3i(int(m[0]) + 1, int(m[1]), z - 1)
			_portais[Vector3i(int(m[0]) + 1, int(m[1]), z - 1)] = Vector3i(int(m[0]), int(m[1]), z)
	_pronto = true
	return true

# ---------- ruido deterministico (proprio) ----------
func _hash(x: int, y: int, s: int) -> float:
	var h := x * 374761393 + y * 668265263 + s * 974634211 + SEED
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return float(h & 0xffff) / 65535.0

func _ruido(x: float, y: float, escala: float, s: int) -> float:
	var gx := x / escala; var gy := y / escala
	var ix := int(floor(gx)); var iy := int(floor(gy))
	var fx := gx - ix; var fy := gy - iy
	var sx := fx * fx * (3.0 - 2.0 * fx)
	var sy := fy * fy * (3.0 - 2.0 * fy)
	var a := _hash(ix, iy, s); var b := _hash(ix + 1, iy, s)
	var c := _hash(ix, iy + 1, s); var d := _hash(ix + 1, iy + 1, s)
	return lerpf(lerpf(a, b, sx), lerpf(c, d, sx), sy)

func _fbm(x: float, y: float, escala: float, s: int) -> float:
	return _ruido(x, y, escala, s) * 0.62 + _ruido(x, y, escala * 0.45, s + 7) * 0.38

# ---------- API ----------
func bioma_em(x: int, y: int, z: int) -> int:
	if x < 0 or y < 0 or x >= LARGURA or y >= ALTURA or z < 0 or z >= ANDARES:
		return T_AGUA if z == ANDAR_SUPERFICIE else T_VAZIO
	if not _pronto:
		carregar()
	var p := Vector3i(x, y, z)
	if _portais.has(p):
		return T_ESCADA_DESCE if (_portais[p] as Vector3i).z > z else T_ESCADA_SOBE
	if z == ANDAR_SUPERFICIE:
		return _superficie(x, y)
	if z < ANDAR_SUPERFICIE:
		return _alto(x, y, z)
	return _subsolo(x, y, z)

func tile_em(x: int, y: int, z: int) -> int:
	return bioma_em(x, y, z)

func andavel(x: int, y: int, z: int) -> bool:
	var b := bioma_em(x, y, z)
	return b < BIOMA_ANDAVEL.size() and BIOMA_ANDAVEL[b]

func nome_bioma(x: int, y: int, z: int) -> String:
	var b := bioma_em(x, y, z)
	return BIOMA_NOME[b] if b < BIOMA_NOME.size() else "?"

func portal_destino(x: int, y: int, z: int) -> Vector3i:
	if not _pronto:
		carregar()
	return _portais.get(Vector3i(x, y, z), Vector3i(-1, -1, -1))

func portal_em(x: int, y: int, z: int) -> int:
	var d := portal_destino(x, y, z)
	return d.z if d.x >= 0 else -1

func cidade_mais_perto(x: int, y: int) -> String:
	var melhor := ""
	var bd := 1 << 30
	for c in CIDADES:
		var d := (x - int(c[1])) * (x - int(c[1])) + (y - int(c[2])) * (y - int(c[2]))
		if d < bd:
			bd = d
			melhor = String(c[0])
	return melhor if bd <= 110 * 110 else ""

## Cidade subterranea mais perto NO MESMO andar (mesmo raio de 110 da
## superficie); "" se longe ou se o andar nao tem cidade subterranea.
func cidade_subterranea_mais_perto(x: int, y: int, z: int) -> String:
	var melhor := ""
	var bd := 1 << 30
	for c in CIDADES_SUBTERRANEAS:
		if int(c[3]) != z:
			continue
		var d := (x - int(c[1])) * (x - int(c[1])) + (y - int(c[2])) * (y - int(c[2]))
		if d < bd:
			bd = d
			melhor = String(c[0])
	return melhor if bd <= 110 * 110 else ""

## Todas as cidades (18 da superficie z7 + 8 subterraneas) num formato so:
## [{nome, x, y, z, raio, subterranea}, ...] — p/ mapa/HUD/NPC nao misturar
## os formatos de CIDADES [nome,x,y,raio] e CIDADES_SUBTERRANEAS [nome,x,y,z,raio].
func todas_cidades() -> Array:
	var todas := []
	for c in CIDADES:
		todas.append({"nome": String(c[0]), "x": int(c[1]), "y": int(c[2]),
			"z": ANDAR_SUPERFICIE, "raio": int(c[3]), "subterranea": false})
	for c in CIDADES_SUBTERRANEAS:
		todas.append({"nome": String(c[0]), "x": int(c[1]), "y": int(c[2]),
			"z": int(c[3]), "raio": int(c[4]), "subterranea": true})
	return todas

# ---------- cidades / casas ----------
## -1 fora da cidade; senao tile da cidade (muralha/praca/rua/casa).
func _cidade_tile(x: int, y: int, z: int) -> int:
	for c in CIDADES:
		var cx := int(c[1]); var cy := int(c[2]); var raio := int(c[3])
		var dx := x - cx; var dy := y - cy
		if dx > raio + 3 or dx < -raio - 3 or dy > raio + 3 or dy < -raio - 3:
			continue  # rejeicao por caixa (mesmo resultado, sem sqrt)
		var dist := sqrt(float(dx * dx + dy * dy))
		if dist > raio + 3.0:
			continue
		# clareiras das escadas (torre NO, masmorra SE)
		if (abs(x - (cx - 18)) <= 3 and abs(y - (cy - 18)) <= 3) \
				or (abs(x - (cx + 18)) <= 3 and abs(y - (cy + 18)) <= 3):
			return T_PAVIMENTO if z == 7 else -1
		if z == 6 and dist >= raio - 1.5 and dist <= raio + 1.5:
			return T_MURALHA  # main converte p/ colina andavel (topo da muralha)
		if z != 7 and z != 6:
			return -1
		if dist >= raio - 1.5 and dist <= raio + 1.5:
			# portoes nos 4 pontos cardeais
			if abs(dx) <= 2 or abs(dy) <= 2:
				return T_PAVIMENTO if z == 7 else T_VAZIO
			return T_MURALHA
		if dist > raio - 1.5:
			return -1
		if z == 6:
			# telhado sobre o miolo das casas; resto e vazio (ceu)
			return T_TELHADO if _casa_tile(x, y, cx, cy) >= 0 else T_VAZIO
		if dist <= 11.0:
			return T_PAVIMENTO  # praca + fonte (fonte desenhada pelo main)
		if abs(dx) <= 2 or abs(dy) <= 2:
			return T_PAVIMENTO  # ruas em cruz
		var casa := _casa_tile(x, y, cx, cy)
		if casa >= 0:
			return casa
		return T_PAVIMENTO
	return -1

## Cidade subterranea do andar z (z8..z15): mesmo desenho da superficie —
## muralha em anel com 4 portoes andaveis, praca e ruas em cruz de
## pavimento, casas entraveis via _casa_tile (centro generalizado) e
## pavimento fora das casas. -1 fora da cidade. Tem prioridade sobre
## hunt/pilar/lava/cristal/rocha do subsolo (ver _subsolo); os portais
## existentes continuam por cima (bioma_em checa portal antes).
func _cidade_subterranea_tile(x: int, y: int, z: int) -> int:
	for c in CIDADES_SUBTERRANEAS:
		if int(c[3]) != z:
			continue
		var cx := int(c[1]); var cy := int(c[2]); var raio := int(c[4])
		var dx := x - cx; var dy := y - cy
		if dx > raio + 3 or dx < -raio - 3 or dy > raio + 3 or dy < -raio - 3:
			continue  # rejeicao por caixa (mesmo resultado, sem sqrt)
		var dist := sqrt(float(dx * dx + dy * dy))
		if dist > raio + 3.0:
			continue
		if dist >= raio - 1.5 and dist <= raio + 1.5:
			# muralha de rocha em anel; portoes nos 4 pontos cardeais
			if abs(dx) <= 2 or abs(dy) <= 2:
				return T_PAVIMENTO
			return T_MURALHA
		if dist > raio - 1.5:
			return -1
		if dist <= 11.0:
			return T_PAVIMENTO  # praca
		if abs(dx) <= 2 or abs(dy) <= 2:
			return T_PAVIMENTO  # ruas em cruz (portao -> praca)
		var casa := _casa_tile(x, y, cx, cy)
		if casa >= 0:
			return casa  # parede / interior de madeira / porta sul
		return T_PAVIMENTO  # fora da casa: pavimento
	return -1

## Lotes de casa 9x8: pegada 7x5 ENTRAVEL (v10.2): parede no perimetro,
## interior de madeira andavel, porta aberta na fachada sul. O telhado e
## overlay desenhado pelo main (some quando o jogador esta dentro).
## -1 = quintal/rua.
func _casa_tile(x: int, y: int, cx: int, cy: int) -> int:
	var lx := x - cx; var ly := y - cy
	if abs(lx) <= 13 and abs(ly) <= 13:
		return -1  # entorno da praca livre
	var px := ((lx % 9) + 9) % 9
	var py := ((ly % 8) + 8) % 8
	if px >= 7 or py >= 5:
		return -1
	if px == 3 and py == 4:
		return T_MADEIRA  # porta aberta na fachada sul (entra andando)
	if px == 0 or px == 6 or py == 0 or py == 4:
		return T_PAREDE  # perimetro (janela na fachada)
	return T_MADEIRA  # interior: piso de madeira andavel

## Casa que contem o tile: {} ou {cidade, cx, cy, z, ox, oy, px, py} com
## ox/oy = canto NO da pegada 7x5. z=7 (padrao) = cidades da superficie;
## z8..z15 = cidade subterranea daquele andar.
func casa_em(x: int, y: int, z: int = ANDAR_SUPERFICIE) -> Dictionary:
	var lista: Array = CIDADES if z == ANDAR_SUPERFICIE else CIDADES_SUBTERRANEAS
	for c in lista:
		var cx := int(c[1]); var cy := int(c[2])
		var raio := int(c[3]) if z == ANDAR_SUPERFICIE else int(c[4])
		if z != ANDAR_SUPERFICIE and int(c[3]) != z:
			continue
		var lx := x - cx; var ly := y - cy
		if lx * lx + ly * ly > raio * raio:
			continue
		if abs(lx) <= 13 and abs(ly) <= 13:
			continue
		if abs(lx) <= 2 or abs(ly) <= 2:
			continue  # ruas em cruz nao sao casa
		var px := ((lx % 9) + 9) % 9
		var py := ((ly % 8) + 8) % 8
		if px < 7 and py < 5:
			return {"cidade": String(c[0]), "cx": cx, "cy": cy, "z": z,
				"ox": x - px, "oy": y - py, "px": px, "py": py}
	return {}

func _torre_tile(x: int, y: int, z: int) -> int:
	# torre de cada cidade: quadrado encolhendo conforme sobe (z6..z0)
	for c in CIDADES:
		var tx := int(c[1]) - 18; var ty := int(c[2]) - 18
		var meia := 6 + z  # z6 -> 12, z0 -> 6 (torre de verdade, nao um tile)
		if abs(x - tx) <= meia and abs(y - ty) <= meia:
			if abs(x - tx) == meia or abs(y - ty) == meia:
				return T_PAREDE
			return T_MADEIRA if z >= 4 else T_PAVIMENTO
	return -1

# ---------- superficie z7 ----------
func _superficie(x: int, y: int) -> int:
	# v18 arena PvP: anel de muralha, chao de pavimento, pilares
	if abs(x - ARENA_CENTRO.x) <= ARENA_MEIA and abs(y - ARENA_CENTRO.y) <= ARENA_MEIA:
		if abs(x - ARENA_CENTRO.x) == ARENA_MEIA or abs(y - ARENA_CENTRO.y) == ARENA_MEIA:
			return T_MURALHA
		if (abs(x - ARENA_CENTRO.x) == 12 and abs(y - ARENA_CENTRO.y) == 12):
			return T_PAREDE
		return T_PAVIMENTO
	if abs(x - ARENA_PORTAL.x) <= 2 and abs(y - ARENA_PORTAL.y) <= 2:
		return T_PAVIMENTO
	var cidade := _cidade_tile(x, y, 7)
	if cidade >= 0:
		return cidade
	# ilha: oceano na borda, praia na costa
	var nx := (x - 512.0) / 505.0; var ny := (y - 512.0) / 505.0
	var r := sqrt(nx * nx + ny * ny) + (_fbm(x, y, 130.0, 11) - 0.5) * 0.34
	if r > 1.0:
		return T_AGUA
	# estradas Capital -> cidades (ponte sobre agua)
	var estrada := _estrada(x, y)
	# regioes com fronteira ondulada
	var jx := x + (_fbm(x, y, 120.0, 21) - 0.5) * 170.0
	var jy := y + (_fbm(x, y, 120.0, 31) - 0.5) * 170.0
	var b := T_GRAMA
	if jy < 320.0 and jx > 360.0 and jx < 670.0:
		b = T_NEVE
	elif jx > 660.0 and jy < 450.0:
		b = T_FLORESTA
	elif jx > 670.0 and jy < 720.0:
		b = T_VULCANICO
	elif jx < 400.0 and jy > 660.0:
		b = T_DESERTO
	elif jx > 650.0 and jy > 670.0:
		b = T_PANTANO
	elif jy > 660.0:
		b = T_CAMPO
	elif jx < 380.0 and jy < 450.0:
		b = T_FLORESTA if _fbm(x, y, 90.0, 41) > 0.55 else T_GRAMA
	# crateras / lago de lava do vulcao
	var dv := Vector2(x - 845, y - 520).length()
	if dv < 17.0:
		b = T_LAVA
	elif dv < 70.0:
		b = T_VULCANICO
	# montanhas (bloqueiam; colina z6 por cima, escada no pe)
	if _montanha(x, y) > 0.58:
		b = T_MONTANHA
	# lagos e rio
	if b != T_LAVA and b != T_MONTANHA:
		if _fbm(x, y, 58.0, 51) > 0.80 or absf(_fbm(x, y, 190.0, 61) - 0.5) < 0.011:
			b = T_GELO if b == T_NEVE else T_AGUA
	if r > 0.925 and b != T_MONTANHA and b != T_LAVA:
		b = T_PRAIA if b != T_NEVE else T_NEVE
	# estradas de terra saindo dos 4 portoes da Capital
	if (abs(x - 512) <= 1 and y >= 512 and y <= 650) \
			or (abs(x - 512) <= 1 and y <= 512 and y >= 380) \
			or (abs(y - 512) <= 1 and x >= 512 and x <= 650) \
			or (abs(y - 512) <= 1 and x <= 512 and x >= 380):
		if b != T_LAVA and b != T_MONTANHA:
			return T_PONTE if b == T_AGUA else T_ESTRADA
	if estrada:
		return T_PONTE if b == T_AGUA else T_ESTRADA
	# arvores (bloqueiam, como no classico) — fora de cidade/estrada
	var dens := 0.0
	match b:
		T_FLORESTA: dens = 0.24
		T_PANTANO: dens = 0.11
		T_NEVE: dens = 0.08
		T_GRAMA: dens = 0.07
		T_CAMPO: dens = 0.09
	if dens > 0.0 and _hash(x, y, 71) < dens:
		return T_ARVORE
	return b

func _montanha(x: int, y: int) -> float:
	# cordilheiras: norte, nordeste, oeste, cone do vulcao
	var m := 0.0
	if y > 105 and y < 215 and x > 290 and x < 760:
		m = maxf(m, 1.0 - absf(y - 160.0) / 55.0)
	if x > 740 and x < 920 and y > 280 and y < 450:
		m = maxf(m, 0.85 - absf(y - 365.0) / 110.0)
	if x > 105 and x < 230 and y > 420 and y < 640:
		m = maxf(m, 0.85 - absf(x - 165.0) / 70.0)
	var dv := Vector2(x - 845, y - 520).length()
	if dv >= 17.0 and dv < 95.0:
		m = maxf(m, 1.0 - (dv - 17.0) / 78.0)
	if m <= 0.0:
		return 0.0
	return m * (0.55 + _fbm(x, y, 46.0, 81) * 0.65)

func _estrada(x: int, y: int) -> bool:
	var cap := Vector2(512, 512)
	var p := Vector2(x, y)
	for i in range(1, CIDADES.size()):
		var destino := Vector2(int(CIDADES[i][1]), int(CIDADES[i][2]))
		# rejeicao por caixa do segmento (+3): fora dela nao e estrada
		if x < minf(cap.x, destino.x) - 3.0 or x > maxf(cap.x, destino.x) + 3.0 \
				or y < minf(cap.y, destino.y) - 3.0 \
				or y > maxf(cap.y, destino.y) + 3.0:
			continue
		var ab := destino - cap
		var t := clampf((p - cap).dot(ab) / ab.length_squared(), 0.0, 1.0)
		if (cap + ab * t).distance_squared_to(p) < 6.5:
			return true
	return false

# ---------- alto z0..z6 ----------
func _alto(x: int, y: int, z: int) -> int:
	var torre := _torre_tile(x, y, z)
	if torre >= 0:
		return torre
	if z == 6:
		var cidade := _cidade_tile(x, y, 6)
		if cidade == T_TELHADO:
			return T_TELHADO
		if cidade == T_MURALHA:
			return T_COLINA  # topo da muralha andavel
	if z >= 2:
		# colina/montanha encolhe conforme sobe: z6 encosta, z3 pico
		var limiar := 0.42 + float(6 - z) * 0.13
		if _montanha(x, y) > limiar:
			return T_COLINA  # encosta/pico andavel (montanha bloqueia so no z7)
		# clareira da escada da montanha
		for m in MONTANHAS_ESCADA:
			if abs(x - int(m[0])) <= 2 and abs(y - int(m[1])) <= 2:
				return T_COLINA
	return T_VAZIO

# ---------- subsolo z8..z15 ----------
func _subsolo(x: int, y: int, z: int) -> int:
	if x < 4 or y < 4 or x >= LARGURA - 4 or y >= ALTURA - 4:
		return T_ROCHA
	var chao := T_CAVERNA
	match z:
		10, 11: chao = T_MASMORRA
		12: chao = T_CATACUMBA
		13: chao = T_CRISTAL_CHAO
		14: chao = T_VULCANICO
		15: chao = T_FUNDO
	# v18 arena de dungeon do andar (reservada, sem hunt/cidade)
	if abs(x - DUNGEON_CENTRO.x) <= DUNGEON_MEIA and abs(y - DUNGEON_CENTRO.y) <= DUNGEON_MEIA:
		if abs(x - DUNGEON_CENTRO.x) == DUNGEON_MEIA or abs(y - DUNGEON_CENTRO.y) == DUNGEON_MEIA:
			return T_MURALHA
		if abs(x - DUNGEON_CENTRO.x) == 12 and abs(y - DUNGEON_CENTRO.y) == 12:
			return T_PAREDE
		return chao
	var entrada_dg := dungeon_entrada(z)
	if entrada_dg.x >= 0 and abs(x - entrada_dg.x) <= 2 and abs(y - entrada_dg.y) <= 2:
		return T_PAVIMENTO
	# cidade subterranea do andar tem prioridade sobre hunt/pilar/lava/
	# cristal/rocha; o corredor dela (pavimento) vem logo depois.
	var cidade_sub := _cidade_subterranea_tile(x, y, z)
	if cidade_sub >= 0:
		return cidade_sub
	if _corredor_subterranea(x, y, z):
		return T_PAVIMENTO
	# corredores ligando escadas das cidades (via hub da Capital) + salas de hunt
	if _sala_hunt(x, y, z) and x % 12 == 0 and y % 12 == 0 and not _corredor(x, y):
		return T_PAREDE  # pilares/tumulos dentro da sala de hunt
	if _corredor(x, y):
		return chao  # corredor garantido de verdade: sem cristal fechando
	if _sala_hunt(x, y, z):
		return _detalhe_subsolo(x, y, z, chao, true)
	# parede por tema
	var n := _fbm(x, y, 52.0, 100 + z * 13)
	match z:
		8, 9:
			if n > 0.54:
				return T_ROCHA
			if z == 8 and _fbm(x, y, 60.0, 201) > 0.82:
				return T_AGUA  # lago subterraneo
		10, 11:
			# salas de tijolo: grade de paredes com vao deterministico
			if (x % 26 == 0 and _hash(x / 26, y / 26, z) > 0.25) \
					or (y % 26 == 0 and _hash(x / 26, y / 26, z + 3) > 0.25):
				return T_PAREDE
			if n > 0.66:
				return T_ROCHA
		12:
			if (x % 18 == 0 or y % 18 == 0) and _hash(x / 6, y / 6, z) > 0.35:
				return T_PAREDE
			if n > 0.70:
				return T_ROCHA
		13:
			if n > 0.62:
				return T_CRISTAL_SOLIDO
			if n < 0.38:
				return T_ROCHA
		14:
			if n > 0.58:
				return T_LAVA
			if n < 0.34:
				return T_ROCHA
		15:
			if absf(_fbm(x, y, 150.0, 301) - 0.5) < 0.02 or n > 0.68:
				return T_LAVA
			if n < 0.34:
				return T_ROCHA
	return _detalhe_subsolo(x, y, z, chao, false)

func _detalhe_subsolo(x: int, y: int, z: int, chao: int, garantido: bool) -> int:
	# lava/cristal decorativos mesmo em area garantida, sem fechar a passagem
	if z == 14 and not garantido and _hash(x, y, 401) > 0.93:
		return T_LAVA
	if z == 13 and _hash(x, y, 402) > 0.96:
		return T_CRISTAL_SOLIDO
	return chao

func _corredor(x: int, y: int) -> bool:
	# L: horizontal ate x=531 (escada Capital+1), vertical ate y=530; largura 3
	for c in CIDADES:
		var ex := int(c[1]) + 19; var ey := int(c[2]) + 18
		if abs(y - ey) <= 1 and x >= mini(ex, 531) and x <= maxi(ex, 531):
			return true
		if abs(x - 531) <= 1 and y >= mini(ey, 530) and y <= maxi(ey, 530):
			return true
		if abs(x - ex) <= 2 and abs(y - ey) <= 2:
			return true
	for e in ENTRADAS:
		if abs(x - (int(e[0]) + 1)) <= 2 and abs(y - int(e[1])) <= 2:
			return true
	return false

# segmentos de corredor largura 3 (centro +-1)
func _seg_h(x: int, y: int, yy: int, x1: int, x2: int) -> bool:
	return abs(y - yy) <= 1 and x >= mini(x1, x2) and x <= maxi(x1, x2)

func _seg_v(x: int, y: int, xx: int, y1: int, y2: int) -> bool:
	return abs(x - xx) <= 1 and y >= mini(y1, y2) and y <= maxi(y1, y2)

## Corredor andavel (pavimento, largura 3) da cidade subterranea do andar
## ate o hub (531,530): L horizontal+vertical entrando pelo portao do eixo
## dominante (hub a leste/oeste -> portao E/O; ao norte/sul -> portao N/S),
## entao escada da superficie -> corredor existente -> hub -> este corredor
## -> portao -> rua em cruz -> praca, sem cruzar a muralha fora do portao.
## Excecao geometrica: cidade colada na diagonal do hub (Vila de Cristal
## z13, centro a 29/30 do hub com raio 32) nao admite L de 1 curva sem
## furar a muralha — o cotovelo cairia dentro da cidade. Nesse caso a
## linha de aproximacao sai pra fora da muralha (raio+4) e o corredor faz
## uma curva a mais, ainda entrando so pelo portao.
func _corredor_subterranea(x: int, y: int, z: int) -> bool:
	for c in CIDADES_SUBTERRANEAS:
		if int(c[3]) != z:
			continue
		var cx := int(c[1]); var cy := int(c[2]); var raio := int(c[4])
		var hx := HUB_SUBSOLO.x; var hy := HUB_SUBSOLO.y
		var dxh := hx - cx; var dyh := hy - cy
		if abs(dxh) >= abs(dyh):
			# portao leste/oeste: vertical na coluna do hub + horizontal
			# na linha do centro (eixo do portao) ate a praca
			if abs(dxh) > raio + 3:
				return _seg_v(x, y, hx, hy, cy) or _seg_h(x, y, cy, hx, cx)
			var ax := cx + (raio + 4) * (1 if dxh >= 0 else -1)
			return _seg_h(x, y, hy, hx, ax) or _seg_v(x, y, ax, hy, cy) \
				or _seg_h(x, y, cy, ax, cx)
		# portao norte/sul: horizontal na linha do hub + vertical na
		# coluna do centro (eixo do portao) ate a praca
		if abs(dyh) > raio + 3:
			return _seg_h(x, y, hy, hx, cx) or _seg_v(x, y, cx, hy, cy)
		var ay := cy + (raio + 4) * (1 if dyh >= 0 else -1)
		return _seg_v(x, y, hx, hy, ay) or _seg_h(x, y, ay, hx, cx) \
			or _seg_v(x, y, cx, ay, cy)
	return false

func _sala_hunt(x: int, y: int, z: int) -> bool:
	for h in HUNTS:
		if int(h[3]) != z:
			continue
		var dx := x - int(h[1]); var dy := y - int(h[2])
		var raio := int(h[4])
		if dx > raio or dx < -raio or dy > raio or dy < -raio:
			continue
		if dx * dx + dy * dy <= raio * raio:
			return true
	return false
