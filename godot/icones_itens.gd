class_name IconesItens
extends RefCounted
## H4 Miragem v16 — icone procedural UNICO por item (© H4YZ1N · @xzfelipezs).
## Arte 100% nossa, desenhada pixel a pixel em codigo (nada copiado).
## Cada item ganha modelo proprio em 48x48 pixel-art:
##   forma   = base do nome (Espada != Adaga != Sabre != Machado Duplo !=
##             Foice != Alabarda != Besta != Zarabatana != Orbe; Elmo != Coroa
##             != Capuz != Mascara; Escudo Torre != Redondo != Broquel; ...)
##   cor     = material/meio do nome (Ferro, Cristal, Sombra, Couro, ...)
##   acento  = epiteto do nome (da Miragem, do Vulcao, da Neve, ...)
##   detalhe = emblema/gema/runas/textura/salpicos deterministicos do hash
##             do id (mesmo id = mesmo icone, sempre)
##   brilho  = tier 0..9 (trim, gema, halo e faiscas nos tiers altos)
## Uso: var icones = preload("res://icones_itens.gd").new()
##      var tex: Texture2D = icones.icone(id, Sistemas1024.item_def(id))
## Cache interno com teto de 600 texturas (limpa tudo ao passar).

const TAM := 48
const CACHE_MAX := 600

var _cache := {}

# estado do desenho atual (evita passar 10 parametros pra cada forma)
var img: Image
var cor: Color          # cor principal (material)
var claro: Color
var escuro: Color
var acento: Color       # cor do epiteto
var gema: Color         # cor da gema/emblema (hash)
var tier := 0
var h := 0              # hash do id
var h2 := 0             # segundo hash (mais entropia p/ detalhes)
var nome := ""
var tipo := ""
var base := ""          # base do nome ("Espada", "Escudo Torre", ...)
var material := ""      # meio do nome ("Cristal", "Couro", "Lobo", ...)
var ancora := Vector2(24, 24)  # onde o emblema/gema encaixa
var com_emblema := true
var _caixa_cache := Rect2i(8, 8, 32, 32)

const MADEIRA := Color(0.48, 0.30, 0.16)
const MADEIRA_CLARA := Color(0.64, 0.43, 0.24)
const COURO_ESC := Color(0.36, 0.23, 0.14)
const PAPEL := Color(0.94, 0.90, 0.78)
const OSSO_COR := Color(0.92, 0.89, 0.80)
const CONTORNO := Color(0.10, 0.08, 0.07)

# material/meio -> cor base (mineral, tecido, criatura, comida, bebida...)
const MATERIAIS := {
	"Ferro": "8b929e", "Aco": "b9c4d4", "Bronze": "b07a3f", "Cobre": "c46a42",
	"Prata": "d7dde6", "Ouro": "e8b93c", "Cristal": "7fd4e8",
	"Obsidiana": "3a2f4a", "Osso": "e6e0cc", "Gelo": "a8e2f2",
	"Fogo": "e05a26", "Sombra": "4a3a66", "Luz": "f2e3a0", "Pedra": "8a8578",
	"Marfim": "f0e8d4", "Ametista": "9a5fd0", "Esmeralda": "2fae6a",
	"Rubi": "c22a44", "Madeira": "8a5a30", "Couro": "9a6a42",
	"Linho": "d8cba8", "La": "b8a888", "Seda": "d86aa8", "Veludo": "7a2a52",
	"Algodao": "e8e4da", "Pele": "a87a52", "Escama": "3f8a6a",
	"Malha": "9aa2ae", "Pluma": "e8eef4",
	"Lobo": "7d7a72", "Urso": "6e4a2f", "Aranha": "4a3566",
	"Dragao": "b83a2a", "Goblin": "6f9e4a", "Orc": "4a7d35",
	"Troll": "5e7a5a", "Vampiro": "7d2438", "Fantasma": "bcd2e8",
	"Pantano": "5a7a3a", "Neve": "eef2f5", "Deserto": "d9b36a",
	"Caverna": "6a6258", "Rio": "3a7ab8", "Serra": "7a8a72",
	"Vulcao": "c94f26", "Lago": "3a9ab8",
	"Cogumelo": "c4a882", "Erva": "5da33c", "Mel": "e8a82a",
	"Queijo": "f0c84a", "Peixe": "7ab8c8", "Carne": "b84a3a",
	"Fruta": "d84a6a", "Raiz": "a87a4a", "Flor": "e88ab8", "Noz": "8a6238",
	"Grao": "d9b36a", "Leite": "f4f0e6", "Ovo": "f0e0b8",
	"Pimenta": "c22a2a", "Sal": "f2f2ee", "Acucar": "f6eef2",
	"Milho": "f0c83a", "Batata": "c8a468", "Tomate": "d83a2a",
	"Cebola": "e2d4e8",
	"Laranja": "f08a2a", "Uva": "7a3a8a", "Maca": "c82a3a",
	"Limao": "e8e04a", "Hortela": "4ab87a", "Morango": "e03a5a",
	"Abacaxi": "e8c83a", "Manga": "f0a83a", "Pera": "b8d86a",
	"Pessego": "f0a878", "Canela": "a85a32", "Gengibre": "d9b878",
	"Coco": "f0ead8", "Banana": "f0d84a", "Maracuja": "e8b82a",
	"Goiaba": "e88a9a",
}

# epiteto -> cor de acento (trim, emblema, fitas, liquido, recheio...)
const EPITETOS := {
	"Vale": "5da33c", "Miragem": "2ab8c8", "Fundo": "5a3a8a",
	"Caverna": "8a7a5a", "Rio": "3a7ab8", "Serra": "7a9a6a",
	"Porto": "2a6a9a", "Neve": "cfe8f4", "Pantano": "6a8a3a",
	"Vulcao": "e05a26", "Dunas": "e0b86a", "Lago": "3a9ab8",
	"Floresta": "2f7a3a", "Capital": "e8b93c", "Minas": "9a7a4a",
	"Abismo": "3a2a5e", "Tumulos": "8a8a92", "Aurora": "f0a86a",
	"Crepusculo": "b84a7a", "Vigia": "4a6a8a", "Costa": "3ab8a8",
	"Campo": "a8c84a", "Colinas": "8ab85a", "Norte": "7ab8d8",
}

const GEMAS := ["c22a44", "2fae6a", "2a6ad8", "9a5fd0", "e8a82a",
	"2ab8c8", "e8eef4", "e05a9a"]

# bases conhecidas (mais longas primeiro p/ "Escudo Torre" vencer "Escudo")
const BASES := [
	"Machado Lenheiro", "Fragmento Poderoso", "Chifre Cerimonial",
	"Mascara Festiva", "Chapeu Festivo", "Luvas Festivas", "Coroa Floral",
	"Asa Cosmetica", "Rabo Cosmetico", "Chifre Decorativo",
	"Armadura Pesada", "Armadura Leve", "Peitoral Largo", "Manto Longo",
	"Machado Duplo", "Elmo Fechado", "Escudo Torre", "Escudo Redondo",
	"Escudo Largo", "Livro Arcano", "Manual Arcano", "Livro Runico",
	"Cristal Arcano", "Oleo Arcano", "Po Arcano", "Selo Forjado",
	"Gema Arcana", "Nucleo Arcano", "Pedra Angular", "Coroa Partida",
	"Espelho Antigo", "Mapa Rasgado", "Arco Longo", "Bota Alta",
	"Bota Curta", "Botas Leves", "Botas Pesadas", "Sandalia Alta",
	"Calca Larga", "Calca Justa", "Calca Curta", "Calca Longa",
	"Calca Reforcada", "Saia Reforcada", "Saia Longa", "Saia Curta",
	"Anel Largo", "Anel Fino", "Anel Duplo", "Anel Alto",
	"Chave Grande", "Chave Pequena", "Chave Dupla", "Chave Mestra",
	"Chave Antiga", "Chave Nova", "Chave Longa", "Chave Curta",
	"Chave Redonda", "Foice Curta", "Vara Longa", "Corda Grossa",
	"Capa Curta", "Capa Longa",
	"Espadao", "Espada", "Lamina", "Sabre", "Adaga", "Machadinha",
	"Machado", "Foice", "Alabarda", "Clava", "Maca", "Martelo",
	"Mangual", "Porrete", "Arco", "Besta", "Funda", "Zarabatana",
	"Cajado", "Varinha", "Cetro", "Orbe",
	"Armadura", "Cota", "Peitoral", "Tunica", "Manto", "Couraca",
	"Gibao", "Veste", "Colete", "Casaco",
	"Elmo", "Capacete", "Capuz", "Coroa", "Tiara", "Mascara",
	"Chapeu", "Diadema", "Bandana", "Casco", "Gorro",
	"Escudo", "Broquel", "Pavese", "Tomo", "Grimorio", "Codice",
	"Botas", "Botina", "Coturno", "Sandalia", "Sapato",
	"Calca", "Calcao", "Anel", "Alianca", "Sinete", "Aro",
	"Pele", "Presa", "Garra", "Chifre", "Escama", "Pena", "Osso",
	"Olho", "Asa", "Cauda", "Veneno", "Teia", "Couro", "Dente",
	"Pelagem", "Pluma",
	"Sopa", "Assado", "Torta", "Bolo", "Pao", "Queijo", "Ensopado",
	"Salada", "Doce", "Biscoito", "Carne", "Peixe", "Fruta",
	"Mingau", "Pastel", "Farofa",
	"Suco", "Cha", "Cafe", "Refresco", "Tonico", "Elixir", "Caldo",
	"Garapa", "Licor", "Infusao", "Hidromel", "Vinho", "Cerveja",
	"Leite",
	"Picareta", "Pa", "Enxada", "Alicate", "Serra", "Tesoura",
	"Rede", "Armadilha", "Lamparina", "Balde", "Faca",
	"Chave",
	"Fragmento", "Reliquia", "Amuleto", "Selo", "Estandarte",
	"Totem", "Idolo", "Medalhao", "Urna",
	"Tapete", "Mesa", "Cadeira", "Estante", "Quadro", "Vaso",
	"Estatua", "Bau", "Cama", "Almofada", "Cortina", "Espelho",
	"Relogio", "Trofeu", "Banco", "Prateleira",
	"Capa", "Cachecol", "Oculos", "Ombreira", "Aura",
	"Imbuicao", "Essencia", "Runa",
	"Livro", "Cronica", "Tratado", "Diario", "Romance", "Bestiario",
	"Atlas", "Pergaminho", "Carta", "Mapa", "Receita", "Bilhete",
	"Pagina", "Folha",
]

# itens fixos (ITENS) cujo nome nao segue "Base de Material Epiteto"
const FIXOS := {
	"moeda": "Moeda", "pocao_vida": "PocaoVida",
	"pocao_vida_grande": "PocaoVidaGrande", "pocao_mana": "PocaoMana",
	"pocao_mana_grande": "PocaoManaGrande", "pao": "Pao",
	"carne_assada": "Assado", "flecha": "Flecha",
	"espada_curta": "Adaga", "espada_longa": "Espada",
	"lamina_cristal": "Lamina", "machado_guerra": "Machado",
	"clava_pesada": "Clava", "arco_curto": "Arco",
	"cajado_miragem": "Cajado", "tunica": "Tunica",
	"cota_malha": "Cota", "armadura_placas": "Armadura Pesada",
	"escudo_madeira": "Escudo Redondo", "escudo_ferro": "Escudo",
	"sacola": "Sacola", "mochila_grande": "Mochila",
	"pele_lobo": "Pele", "presa": "Presa", "teia": "Teia",
	"capuz_bandido": "Capuz", "ferrao_escorpiao": "Ferrao",
	"pele_cobra": "Pele", "faixa_mumia": "Faixa",
	"pele_branca": "Pele", "chifre_yeti": "Chifre",
	"cristal_neve": "Cristal", "veneno_sapo": "Veneno",
	"couro_crocodilo": "Couro", "erva_pantano": "Erva",
	"escama_fogo": "Escama", "nucleo_lava": "Nucleo",
	"cauda_rato": "Cauda", "asa_morcego": "Asa", "osso": "Osso",
	"minerio_ferro": "Minerio", "olho_aranha": "Olho",
	"machado_quebrado": "MachadoQuebrado", "totem_xama": "Totem",
	"couro_troll": "Couro", "chifre_minotauro": "Chifre",
	"elmo_enferrujado": "Elmo", "carne_podre": "Carne",
	"ectoplasma": "Ectoplasma", "presa_vampiro": "Presa",
	"gema_sombria": "Gema", "cristal_miragem": "Cristal",
	"nucleo_gelo": "Nucleo", "escama_dragao": "Escama",
	"chifre_demonio": "Chifre", "coracao_lava": "Coracao",
	"escama_anciao": "Escama", "fragmento_guardiao": "Fragmento",
}

## Interface principal: icone unico do item (cacheado por id).
func icone(id: String, def: Dictionary) -> Texture2D:
	var chave := id if id != "" else String(def.get("nome", "generico"))
	if _cache.has(chave):
		return _cache[chave]
	nome = String(def.get("nome", id))
	tipo = String(def.get("tipo", ""))
	tier = clampi(int(def.get("tier", 0)), 0, 9)
	h = _hash(id + "|" + nome)
	h2 = _hash(nome + "#" + id + "#" + tipo)
	base = String(FIXOS.get(id, ""))
	if base == "":
		base = _base_do_nome(nome)
	material = _material_do_nome(nome, id)
	cor = Color.html("#" + String(MATERIAIS.get(material, "a89880")))
	# leve variacao de tom por item (mesmo material, pecas nao identicas)
	cor = cor.lerp(Color.WHITE, float(h % 5) * 0.03)
	if h2 % 3 == 0:
		cor = cor.darkened(0.06)
	claro = cor.lightened(0.32)
	escuro = cor.darkened(0.34)
	acento = _acento_do_nome(nome)
	gema = Color.html("#" + String(GEMAS[(h >> 5) % GEMAS.size()]))
	ancora = Vector2(24, 24)
	com_emblema = true
	img = Image.create(TAM, TAM, false, Image.FORMAT_RGBA8)
	_desenhar(id)
	if com_emblema and (tier >= 1 or h % 2 == 0):
		_emblema(int(ancora.x), int(ancora.y))
	_acabamento()
	_detalhe_hash()
	_brilho_tier()
	var tex := ImageTexture.create_from_image(img)
	if _cache.size() >= CACHE_MAX:
		_cache.clear()
	_cache[chave] = tex
	return tex

func _hash(txt: String) -> int:
	var v := 5381
	for i in txt.length():
		v = ((v * 33) + txt.unicode_at(i)) & 0x7fffffff
	return v

func _base_do_nome(n: String) -> String:
	for b in BASES:
		var bs := String(b)
		if n == bs or n.begins_with(bs + " "):
			return bs
	return ""

func _material_do_nome(n: String, id: String) -> String:
	# "Espada de Cristal da Miragem" -> Cristal; fixos pelo id/nome
	var palavras := n.split(" ")
	for i in range(1, palavras.size()):
		if MATERIAIS.has(palavras[i]):
			return palavras[i]
	var dicas := {
		"cristal": "Cristal", "ferro": "Ferro", "madeira": "Madeira", \
		"couro": "Couro", "pele": "Pele", "osso": "Osso", "gelo": "Gelo", \
		"neve": "Neve", "fogo": "Fogo", "lava": "Fogo", "sombra": "Sombra", \
		"malha": "Malha", "ouro": "Ouro", "miragem": "Cristal", \
		"lobo": "Lobo", "cobra": "Escama", "crocodilo": "Escama", \
		"dragao": "Dragao", "anciao": "Dragao", "demonio": "Vampiro", \
		"vampiro": "Vampiro", "yeti": "Neve", "branca": "Neve", \
		"minotauro": "Urso", "troll": "Troll", "aranha": "Aranha", \
		"morcego": "Sombra", "rato": "Lobo", "sapo": "Pantano", \
		"pantano": "Pantano", "escorpiao": "Deserto", "mumia": "Deserto", \
		"tecido": "Linho", "podre": "Pantano", "ectoplasma": "Fantasma", \
		"gema": "Ametista", "coracao": "Fogo", "capuz": "Couro", \
		"faixa": "Linho", "erva": "Erva", "veneno": "Pantano",
	}
	for k in dicas.keys():
		if String(k) in id or String(k) in n.to_lower():
			return String(dicas[k])
	return ""

func _acento_do_nome(n: String) -> Color:
	for k in EPITETOS.keys():
		if n.ends_with(" " + String(k)):
			return Color.html("#" + String(EPITETOS[k]))
	# sem epiteto (fixo): acento pelo hash, sempre vivo
	return Color.from_hsv(float(h2 % 360) / 360.0, 0.65, 0.9)

# ---------------- primitivas de desenho ----------------
func px(x: int, y: int, c: Color) -> void:
	if x >= 0 and x < TAM and y >= 0 and y < TAM:
		img.set_pixel(x, y, c)

func pxb(x: int, y: int, c: Color, a: float) -> void:
	if x < 0 or x >= TAM or y < 0 or y >= TAM:
		return
	var atual := img.get_pixel(x, y)
	if atual.a < 0.05:
		img.set_pixel(x, y, Color(c.r, c.g, c.b, a))
	else:
		img.set_pixel(x, y, atual.lerp(Color(c.r, c.g, c.b, atual.a), a))

func ret(x: int, y: int, w: int, hh: int, c: Color) -> void:
	var x0 := maxi(0, x)
	var y0 := maxi(0, y)
	var x1 := mini(TAM, x + w)
	var y1 := mini(TAM, y + hh)
	if x1 > x0 and y1 > y0:
		img.fill_rect(Rect2i(x0, y0, x1 - x0, y1 - y0), c)

func ret_o(x: int, y: int, w: int, hh: int, c: Color, esp := 2) -> void:
	ret(x, y, w, esp, c)
	ret(x, y + hh - esp, w, esp, c)
	ret(x, y, esp, hh, c)
	ret(x + w - esp, y, esp, hh, c)

func disco(cx: int, cy: int, r: int, c: Color) -> void:
	for dy in range(-r, r + 1):
		var dx := int(sqrt(float(r * r + r / 2 - dy * dy)))
		ret(cx - dx, cy + dy, dx * 2 + 1, 1, c)

func elipse(cx: int, cy: int, rx: int, ry: int, c: Color) -> void:
	for dy in range(-ry, ry + 1):
		var t := 1.05 - pow(float(dy) / float(maxi(1, ry)), 2.0)
		if t < 0.0:
			continue
		var dx := int(float(rx) * sqrt(t))
		ret(cx - dx, cy + dy, dx * 2 + 1, 1, c)

func anel(cx: int, cy: int, r: int, esp: int, c: Color) -> void:
	var r_fora := float(r) + 0.4
	var r_dentro := maxf(0.0, float(r - esp) - 0.4)
	for dy in range(-r, r + 1):
		var resto_fora := r_fora * r_fora - float(dy * dy)
		if resto_fora < 0.0:
			continue
		var dx_fora := int(sqrt(resto_fora))
		var resto_dentro := r_dentro * r_dentro - float(dy * dy)
		if resto_dentro <= 0.0:
			ret(cx - dx_fora, cy + dy, dx_fora * 2 + 1, 1, c)
		else:
			var dx_dentro := int(ceil(sqrt(resto_dentro)))
			ret(cx - dx_fora, cy + dy, dx_fora - dx_dentro + 1, 1, c)
			ret(cx + dx_dentro, cy + dy, dx_fora - dx_dentro + 1, 1, c)

func linha(x0: int, y0: int, x1: int, y1: int, esp: int, c: Color) -> void:
	var passos := maxi(absi(x1 - x0), absi(y1 - y0))
	if esp >= 3:
		passos = maxi(1, passos / 2)
	if passos == 0:
		disco(x0, y0, esp / 2, c)
		return
	for s in range(passos + 1):
		var t := float(s) / float(passos)
		var x := int(round(lerpf(float(x0), float(x1), t)))
		var y := int(round(lerpf(float(y0), float(y1), t)))
		if esp <= 1:
			px(x, y, c)
		elif esp == 2:
			ret(x - 1, y - 1, 2, 2, c)
		else:
			disco(x, y, esp / 2, c)

func curva(p0: Vector2, p1: Vector2, p2: Vector2, esp: int, c: Color) -> void:
	var anterior := p0
	for s in range(1, 25):
		var t := float(s) / 24.0
		var q := p0 * (1.0 - t) * (1.0 - t) + p1 * 2.0 * (1.0 - t) * t \
			+ p2 * t * t
		linha(int(anterior.x), int(anterior.y), int(q.x), int(q.y), esp, c)
		anterior = q

func poli(pontos: Array, c: Color) -> void:
	var min_y := TAM
	var max_y := -1
	for p in pontos:
		min_y = mini(min_y, int((p as Vector2).y))
		max_y = maxi(max_y, int((p as Vector2).y))
	for y in range(maxi(0, min_y), mini(TAM - 1, max_y) + 1):
		var cruzamentos: Array = []
		for i in pontos.size():
			var a: Vector2 = pontos[i]
			var b: Vector2 = pontos[(i + 1) % pontos.size()]
			if (a.y <= float(y) and b.y > float(y)) \
					or (b.y <= float(y) and a.y > float(y)):
				var t := (float(y) - a.y) / (b.y - a.y)
				cruzamentos.append(a.x + t * (b.x - a.x))
		cruzamentos.sort()
		var k := 0
		while k + 1 < cruzamentos.size():
			var xa := int(round(float(cruzamentos[k])))
			var xb := int(round(float(cruzamentos[k + 1])))
			ret(xa, y, xb - xa + 1, 1, c)
			k += 2

func tri(x0: int, y0: int, x1: int, y1: int, x2: int, y2: int,
		c: Color) -> void:
	poli([Vector2(x0, y0), Vector2(x1, y1), Vector2(x2, y2)], c)

func losango(cx: int, cy: int, rx: int, ry: int, c: Color) -> void:
	poli([Vector2(cx, cy - ry), Vector2(cx + rx, cy), Vector2(cx, cy + ry),
		Vector2(cx - rx, cy)], c)

func apagar_ret(x: int, y: int, w: int, hh: int) -> void:
	ret(x, y, w, hh, Color(0, 0, 0, 0))

func apagar_disco(cx: int, cy: int, r: int) -> void:
	disco(cx, cy, r, Color(0, 0, 0, 0))

func brilho_ponto(cx: int, cy: int, r: int) -> void:
	for j in range(cy - r, cy + r + 1):
		for i in range(cx - r, cx + r + 1):
			if (i - cx) * (i - cx) + (j - cy) * (j - cy) <= r * r:
				pxb(i, j, Color.WHITE, 0.35)

func faisca(cx: int, cy: int, c: Color, tam := 3) -> void:
	linha(cx - tam, cy, cx + tam, cy, 1, c)
	linha(cx, cy - tam, cx, cy + tam, 1, c)
	px(cx, cy, Color.WHITE)

# ---------------- passes finais ----------------
func _misturar(dados: PackedByteArray, idx: int, c: Color, a: float) -> void:
	dados[idx] = int(lerpf(float(dados[idx]), c.r * 255.0, a))
	dados[idx + 1] = int(lerpf(float(dados[idx + 1]), c.g * 255.0, a))
	dados[idx + 2] = int(lerpf(float(dados[idx + 2]), c.b * 255.0, a))

func _acabamento() -> void:
	# textura do material + bisel + contorno + caixa, num passe so
	var fase := h % 4
	var padrao := ""
	if material in ["Malha"]:
		padrao = "malha"
	elif material in ["Escama", "Dragao"]:
		padrao = "escama"
	elif material in ["Madeira"]:
		padrao = "veio"
	elif material in ["Cristal", "Gelo", "Ametista", "Esmeralda", "Rubi"]:
		padrao = "faceta"
	elif material in ["Couro", "Pele", "Lobo", "Urso", "Troll"]:
		padrao = "mancha"
	elif material in ["Pedra", "Caverna", "Serra", "Deserto"]:
		padrao = "grao"
	elif material in ["Seda", "Veludo", "Linho", "La", "Algodao", "Pluma"]:
		padrao = "fibra"
	elif material in ["Ferro", "Aco", "Bronze", "Cobre", "Prata", "Ouro"]:
		padrao = "metal"
	var dados := img.get_data()
	var saida := dados.duplicate()
	var min_x := TAM
	var min_y := TAM
	var max_x := -1
	var max_y := -1
	for y in TAM:
		for x in TAM:
			var idx := (y * TAM + x) * 4
			var a_cima := dados[((y - 1) * TAM + x) * 4 + 3] if y > 0 else 0
			var a_baixo := dados[((y + 1) * TAM + x) * 4 + 3] \
				if y < TAM - 1 else 0
			var a_esq := dados[(y * TAM + x - 1) * 4 + 3] if x > 0 else 0
			var a_dir := dados[(y * TAM + x + 1) * 4 + 3] \
				if x < TAM - 1 else 0
			if dados[idx + 3] <= 128:
				if a_cima > 128 or a_baixo > 128 or a_esq > 128 \
						or a_dir > 128:
					saida[idx] = 26
					saida[idx + 1] = 20
					saida[idx + 2] = 18
					saida[idx + 3] = 255
					min_x = mini(min_x, x)
					max_x = maxi(max_x, x)
					min_y = mini(min_y, y)
					max_y = maxi(max_y, y)
				continue
			min_x = mini(min_x, x)
			max_x = maxi(max_x, x)
			min_y = mini(min_y, y)
			max_y = maxi(max_y, y)
			if padrao != "" and dados[idx + 3] >= 230:
				_aplicar_padrao(saida, idx, padrao, x, y, fase)
			if a_cima < 128 or a_esq < 128:
				_misturar(saida, idx, Color.WHITE, 0.20)
			if a_baixo < 128 or a_dir < 128:
				_misturar(saida, idx, Color.BLACK, 0.28)
	img.set_data(TAM, TAM, false, Image.FORMAT_RGBA8, saida)
	_caixa_cache = Rect2i(min_x, min_y, max_x - min_x + 1,
		max_y - min_y + 1) if max_x >= 0 else Rect2i(8, 8, 32, 32)

func _aplicar_padrao(dados: PackedByteArray, idx: int, padrao: String,
		x: int, y: int, fase: int) -> void:
	match padrao:
		"malha":
			if (x + fase) % 4 == 0 and (y + fase) % 4 == 0:
				_misturar(dados, idx, Color.BLACK, 0.30)
			elif (x + y + fase) % 8 == 0:
				_misturar(dados, idx, Color.WHITE, 0.20)
		"escama":
			if (y + fase) % 5 == 4 and (x + (y / 5) * 3) % 6 < 4:
				_misturar(dados, idx, Color.BLACK, 0.28)
		"veio":
			if (x + int(sin(float(y) * 0.7 + float(fase)) * 2.0)) % 7 == 0:
				_misturar(dados, idx, Color.BLACK, 0.22)
		"faceta":
			if (x - y + fase * 3) % 11 == 0:
				_misturar(dados, idx, Color.WHITE, 0.30)
			elif (x + y) % 13 == 0:
				_misturar(dados, idx, Color.BLACK, 0.15)
		"mancha":
			if ((x * 7 + y * 13 + h) % 29) == 0:
				_misturar(dados, idx, Color.BLACK, 0.25)
		"grao":
			if ((x * 11 + y * 5 + h2) % 23) == 0:
				_misturar(dados, idx, Color.WHITE, 0.18)
			elif ((x * 3 + y * 17 + h) % 31) == 0:
				_misturar(dados, idx, Color.BLACK, 0.22)
		"fibra":
			if (x + y + fase) % 6 == 0:
				_misturar(dados, idx, Color.WHITE, 0.12)
		"metal":
			if (x - y + fase * 5) % 17 == 0:
				_misturar(dados, idx, Color.WHITE, 0.22)

func _emblema(cx: int, cy: int) -> void:
	# emblema/gema central: forma e cor deterministicas do hash
	if img.get_pixel(clampi(cx, 0, TAM - 1), clampi(cy, 0, TAM - 1)).a < 0.9:
		return
	var forma := (h >> 9) % 7
	var tam := 4 + tier / 3
	match forma:
		0:  # losango
			losango(cx, cy, tam, tam + 1, CONTORNO)
			losango(cx, cy, tam - 1, tam, gema)
			px(cx - 1, cy - 2, Color.WHITE)
		1:  # gema redonda
			disco(cx, cy, tam, CONTORNO)
			disco(cx, cy, tam - 1, gema)
			brilho_ponto(cx - 1, cy - 2, 1)
		2:  # cruz
			ret(cx - 1, cy - tam, 3, tam * 2 + 1, CONTORNO)
			ret(cx - tam, cy - 1, tam * 2 + 1, 3, CONTORNO)
			ret(cx, cy - tam + 1, 1, tam * 2 - 1, gema)
			ret(cx - tam + 1, cy, tam * 2 - 1, 1, gema)
		3:  # estrela
			faisca(cx, cy, gema, tam)
			linha(cx - tam + 1, cy - tam + 1, cx + tam - 1, cy + tam - 1, 1, gema)
			linha(cx + tam - 1, cy - tam + 1, cx - tam + 1, cy + tam - 1, 1, gema)
			disco(cx, cy, 1, Color.WHITE)
		4:  # triangulo
			tri(cx, cy - tam, cx + tam, cy + tam - 1, cx - tam, cy + tam - 1,
				CONTORNO)
			tri(cx, cy - tam + 2, cx + tam - 2, cy + tam - 2,
				cx - tam + 2, cy + tam - 2, gema)
		5:  # lua
			disco(cx, cy, tam, gema)
			disco(cx + 2, cy - 1, tam - 1, escuro)
		_:  # chama
			poli([Vector2(cx, cy - tam - 1), Vector2(cx + tam - 1, cy + 1),
				Vector2(cx + tam - 2, cy + tam), Vector2(cx - tam + 2, cy + tam),
				Vector2(cx - tam + 1, cy + 1)], gema)
			disco(cx, cy + 2, 2, Color(1.0, 0.85, 0.4))

func _caixa() -> Rect2i:
	return _caixa_cache

func _detalhe_hash() -> void:
	# assinatura do item: runas gravadas (equipamento) ou salpicos
	# (comida/loot/papel) em posicoes deterministicas do hash
	var caixa := _caixa()
	if tipo in ["comida", "bebida", "loot", "papel", "consumivel", "moeda",
			"container", "municao", "decoracao", "addon"]:
		var rng := RandomNumberGenerator.new()
		rng.seed = h * 31 + h2
		var cores := [acento, gema, claro, escuro, Color.WHITE]
		for i in 12:
			var x := rng.randi_range(caixa.position.x + 2,
				caixa.position.x + caixa.size.x - 3)
			var y := rng.randi_range(caixa.position.y + 2,
				caixa.position.y + caixa.size.y - 3)
			if img.get_pixel(x, y).a > 0.9 \
					and img.get_pixel(x, y) != CONTORNO:
				pxb(x, y, cores[i % cores.size()], 0.75)
				if i % 3 == 0 and x + 1 < TAM \
						and img.get_pixel(x + 1, y).a > 0.9:
					pxb(x + 1, y, cores[i % cores.size()], 0.75)
	else:
		# duas fileiras de runas na base da peca (bits do hash)
		for fileira in 2:
			var y := caixa.position.y + caixa.size.y - 4 - fileira * 3
			for i in 9:
				var x := caixa.position.x + 3 + i * maxi(2,
					(caixa.size.x - 6) / 8)
				if x >= TAM - 1 or y < 1:
					continue
				var yy := y
				while yy > caixa.position.y + 2 \
						and img.get_pixel(x, yy).a < 0.9:
					yy -= 1
				if img.get_pixel(x, yy).a < 0.9:
					continue
				var bit := ((h >> (i + fileira * 9)) & 1) == 1
				var bit2 := ((h2 >> (i * 2 + fileira)) & 1) == 1
				px(x, yy, acento.lightened(0.25) if bit else escuro)
				if bit2 and yy - 1 >= 0 and img.get_pixel(x, yy - 1).a > 0.9:
					px(x, yy - 1, gema if bit else claro)

func _brilho_tier() -> void:
	if tier >= 6:
		# trim luminoso na borda (ouro no tier maximo)
		var trim := Color(1.0, 0.82, 0.30) if tier >= 9 else acento
		var forca := 0.35 + float(tier - 6) * 0.12
		var dados := img.get_data()
		var saida := dados.duplicate()
		for y in TAM:
			for x in TAM:
				var idx := (y * TAM + x) * 4
				if dados[idx + 3] < 230:
					continue
				if dados[idx] == 26 and dados[idx + 1] == 20 \
						and dados[idx + 2] == 18:
					continue
				var borda := x == 0 or y == 0 or x == TAM - 1 or y == TAM - 1 \
					or dados[(y * TAM + x - 1) * 4 + 3] < 128 \
					or dados[(y * TAM + x + 1) * 4 + 3] < 128 \
					or dados[((y - 1) * TAM + x) * 4 + 3] < 128 \
					or dados[((y + 1) * TAM + x) * 4 + 3] < 128
				if borda:
					_misturar(saida, idx, trim, forca)
		img.set_data(TAM, TAM, false, Image.FORMAT_RGBA8, saida)
	if tier >= 7:
		# halo de pontos ao redor + faiscas (posicoes do hash)
		var caixa := _caixa()
		var centro := Vector2(caixa.position) + Vector2(caixa.size) * 0.5
		var raio := Vector2(caixa.size) * 0.62 + Vector2(3, 3)
		var qtd := 10 + tier * 2
		for i in qtd:
			var ang := TAU * float(i) / float(qtd) + float(h % 10) * 0.06
			var x := int(centro.x + cos(ang) * raio.x)
			var y := int(centro.y + sin(ang) * raio.y)
			if x >= 1 and x < TAM - 1 and y >= 1 and y < TAM - 1 \
					and img.get_pixel(x, y).a < 0.5:
				pxb(x, y, acento, 0.55)
		var rng := RandomNumberGenerator.new()
		rng.seed = h2
		for i in tier - 5:
			var x := rng.randi_range(4, TAM - 5)
			var y := rng.randi_range(4, TAM - 5)
			if img.get_pixel(x, y).a < 0.5:
				faisca(x, y, acento.lightened(0.3), 2 + tier / 4)
	if tier >= 9:
		# raios curtos atras da peca lendaria
		for i in 8:
			var ang := TAU * float(i) / 8.0 + 0.39
			for passo in range(17, 23):
				var x := int(24.0 + cos(ang) * float(passo))
				var y := int(24.0 + sin(ang) * float(passo))
				if x >= 0 and x < TAM and y >= 0 and y < TAM \
						and img.get_pixel(x, y).a < 0.5:
					pxb(x, y, Color(1.0, 0.82, 0.30), 0.5)

# ---------------- despacho por tipo/base ----------------
func _desenhar(id: String) -> void:
	match tipo:
		"arma_espada", "arma_machado", "arma_clava", "arma_distancia", \
				"arma_magia":
			_arma()
		"armadura":
			_armadura()
		"capacete":
			_capacete()
		"escudo", "livro_magia":
			_escudo_livro()
		"bota", "calca", "anel":
			_bota_calca_anel()
		"loot":
			_loot()
		"comida", "bebida":
			_comida_bebida()
		"ferramenta", "chave":
			_ferramenta_chave()
		"quest", "decoracao":
			_quest_decor()
		"addon", "imbuement", "livro", "papel":
			_addon_imbuement_livro()
		_:
			_fixo(id)
	if tipo.begins_with("arma") or tipo in ["ferramenta", "chave"] \
			or base in ["Flecha", "MachadoQuebrado"]:
		if (h >> 12) % 2 == 1:
			img.flip_x()
			ancora.x = float(TAM - 1) - ancora.x

func _cabo(x0: int, y0: int, x1: int, y1: int) -> void:
	linha(x0, y0, x1, y1, 4, MADEIRA)
	linha(x0, y0, x1, y1, 2, MADEIRA_CLARA)
	# enrolamento do cabo (listras deterministicas)
	for i in range(1, 5):
		var t := float(i) / 5.0
		var x := int(lerpf(float(x0), float(x1), t))
		var y := int(lerpf(float(y0), float(y1), t))
		px(x - 1, y, COURO_ESC)
		px(x + 1, y, COURO_ESC)

func _lamina_diag(largura: int, comp: int, curva_amt: int) -> void:
	# lamina diagonal do canto inferior-esquerdo ao superior-direito
	var p0 := Vector2(14, 34)
	var p2 := Vector2(14 + comp, 34 - comp)
	var meio := (p0 + p2) * 0.5 + Vector2(curva_amt, curva_amt)
	var anterior := p0
	for s in range(1, 21):
		var t := float(s) / 20.0
		var q := p0 * (1.0 - t) * (1.0 - t) + meio * 2.0 * (1.0 - t) * t \
			+ p2 * t * t
		var w := int(round(lerpf(float(largura), 1.0, t * t)))
		linha(int(anterior.x), int(anterior.y), int(q.x), int(q.y),
			maxi(1, w), cor)
		anterior = q
	# fio claro + sulco central
	linha(15, 33, int(p2.x) - 2, int(p2.y) + 2, 1, claro)
	linha(17, 35, int(p2.x) - 4, int(p2.y) + 5, 1, escuro)
	ancora = Vector2(15, 33)

func _arma() -> void:
	var v := h % 3
	match base:
		"Espada":
			_lamina_diag(6, 27, 0)
			linha(9, 29, 19, 39, 3, acento.darkened(0.15))  # guarda reta
			_cabo(12, 36, 7, 41)
			disco(6, 42, 3, gema)  # pomo
		"Lamina":
			_lamina_diag(5, 29, 5)  # fio unico curvo, sem guarda
			_cabo(13, 35, 8, 40)
			disco(7, 41, 2, escuro)
		"Sabre":
			_lamina_diag(5, 28, 9)  # curva forte
			curva(Vector2(10, 30), Vector2(6, 38), Vector2(12, 40), 2,
				acento)  # guarda em cesta
			_cabo(13, 35, 9, 39)
		"Adaga":
			_lamina_diag(7, 17, 0)  # curta e larga
			linha(10, 30, 18, 38, 3, escuro)
			_cabo(13, 35, 9, 39)
			disco(8, 40, 3, acento)
		"Espadao":
			_lamina_diag(9, 30, 0)  # lamina enorme
			linha(7, 27, 21, 41, 4, acento.darkened(0.1))
			_cabo(11, 37, 5, 43)  # cabo de duas maos
			losango(5, 43, 3, 3, gema)
		"Machado":
			_cabo(16, 42, 30, 12)
			poli([Vector2(28, 6), Vector2(42, 10), Vector2(43, 22),
				Vector2(31, 24), Vector2(27, 16)], cor)
			curva(Vector2(41, 11), Vector2(45, 16), Vector2(42, 21), 2, claro)
			ancora = Vector2(33, 15)
		"Machadinha":
			_cabo(18, 40, 28, 18)
			poli([Vector2(27, 13), Vector2(38, 16), Vector2(38, 25),
				Vector2(28, 26)], cor)
			linha(37, 17, 37, 24, 2, claro)
			ancora = Vector2(31, 20)
		"Machado Duplo":
			_cabo(24, 43, 24, 10)
			poli([Vector2(24, 7), Vector2(9, 11), Vector2(8, 23),
				Vector2(24, 25)], cor)
			poli([Vector2(24, 7), Vector2(39, 11), Vector2(40, 23),
				Vector2(24, 25)], cor.darkened(0.08))
			curva(Vector2(10, 12), Vector2(6, 17), Vector2(10, 22), 2, claro)
			curva(Vector2(38, 12), Vector2(42, 17), Vector2(38, 22), 2, claro)
			disco(24, 8, 3, gema)
			ancora = Vector2(24, 17)
		"Foice":
			_cabo(14, 43, 20, 10)
			curva(Vector2(20, 10), Vector2(36, 4), Vector2(42, 16), 4, cor)
			curva(Vector2(20, 10), Vector2(35, 6), Vector2(40, 15), 2, claro)
			ancora = Vector2(20, 12)
		"Alabarda":
			_cabo(18, 44, 26, 12)
			tri(26, 3, 30, 14, 22, 14, cor)  # ponta de lanca
			poli([Vector2(27, 13), Vector2(40, 16), Vector2(39, 26),
				Vector2(27, 24)], cor.darkened(0.06))  # lamina de machado
			curva(Vector2(25, 16), Vector2(16, 18), Vector2(18, 25), 3,
				escuro)  # gancho
			ancora = Vector2(27, 19)
		"Clava":
			poli([Vector2(30, 6), Vector2(39, 12), Vector2(34, 28),
				Vector2(26, 34), Vector2(20, 28), Vector2(24, 12)], cor)
			for i in 6:  # cravos
				var cx := 26 + (h >> (i * 2)) % 9
				var cy := 10 + i * 3
				disco(cx, cy, 2, escuro)
				px(cx, cy, claro)
			_cabo(24, 32, 16, 41)
			ancora = Vector2(30, 18)
		"Maca":
			_cabo(16, 42, 28, 22)
			disco(32, 15, 10, cor)
			for i in 8:  # aletas radiais
				var ang := TAU * float(i) / 8.0
				linha(32, 15, int(32.0 + cos(ang) * 12.0),
					int(15.0 + sin(ang) * 12.0), 3, escuro)
			disco(32, 15, 5, claro)
			ancora = Vector2(32, 15)
		"Martelo":
			_cabo(16, 43, 27, 20)
			ret(17, 7, 24, 13, cor)
			ret(17, 7, 5, 13, escuro)
			ret(36, 7, 5, 13, claro)
			tri(29, 7, 35, 2, 35, 7, cor)  # bico superior
			ancora = Vector2(29, 13)
		"Mangual":
			_cabo(14, 43, 20, 26)
			for i in 6:  # corrente
				var t := float(i) / 5.0
				anel(int(lerpf(20.0, 32.0, t)), int(lerpf(26.0, 18.0, t)),
					2, 1, escuro)
			disco(36, 16, 8, cor)
			for i in 7:  # espinhos
				var ang := TAU * float(i) / 7.0 + 0.4
				linha(36, 16, int(36.0 + cos(ang) * 11.0),
					int(16.0 + sin(ang) * 11.0), 2, escuro)
			ancora = Vector2(36, 16)
		"Porrete":
			curva(Vector2(15, 42), Vector2(24, 30), Vector2(31, 14), 9,
				MADEIRA)
			curva(Vector2(17, 40), Vector2(25, 29), Vector2(31, 16), 4,
				MADEIRA_CLARA)
			for i in 5:  # nos da madeira
				disco(20 + (h >> i) % 10, 34 - i * 5, 2, COURO_ESC)
			anel(17, 38, 4, 2, cor)  # faixa do material
			ancora = Vector2(29, 17)
		"Arco":
			curva(Vector2(16, 6), Vector2(34, 24), Vector2(16, 42), 4, cor)
			curva(Vector2(17, 7), Vector2(33, 24), Vector2(17, 41), 2, claro)
			linha(16, 6, 16, 42, 1, PAPEL)  # corda
			linha(10, 24, 34, 24, 2, MADEIRA_CLARA)  # flecha armada
			tri(34, 20, 41, 24, 34, 28, escuro)
			poli([Vector2(10, 24), Vector2(5, 19), Vector2(7, 24),
				Vector2(5, 29)], acento)
			ancora = Vector2(24, 24)
		"Arco Longo":
			curva(Vector2(18, 3), Vector2(30, 24), Vector2(18, 45), 4, cor)
			linha(18, 3, 18, 45, 1, PAPEL)
			linha(12, 24, 36, 24, 2, MADEIRA_CLARA)
			tri(36, 20, 43, 24, 36, 28, escuro)
			ret(24, 21, 4, 7, acento)  # empunhadura
			ancora = Vector2(26, 24)
		"Besta":
			ret(10, 20, 28, 7, MADEIRA)  # coronha horizontal
			ret(30, 22, 12, 4, MADEIRA_CLARA)
			curva(Vector2(34, 8), Vector2(42, 24), Vector2(34, 40), 4, cor)
			linha(34, 8, 34, 40, 1, PAPEL)
			linha(12, 24, 38, 24, 2, escuro)  # virote
			tri(38, 21, 44, 24, 38, 27, claro)
			ret(14, 27, 5, 9, COURO_ESC)  # gatilho/cabo
			ancora = Vector2(24, 23)
		"Funda":
			curva(Vector2(24, 42), Vector2(12, 28), Vector2(14, 12), 3,
				COURO_ESC)
			curva(Vector2(24, 42), Vector2(36, 28), Vector2(34, 12), 3,
				COURO_ESC)
			elipse(24, 13, 10, 6, cor)  # bolsa
			disco(24, 10, 6, escuro)  # pedra
			brilho_ponto(22, 8, 2)
			disco(24, 42, 3, acento)
			ancora = Vector2(24, 14)
		"Zarabatana":
			linha(8, 40, 38, 10, 6, cor)  # tubo longo diagonal
			linha(10, 38, 36, 12, 2, claro)
			anel(38, 10, 4, 2, escuro)  # boca
			linha(38, 10, 44, 4, 2, PAPEL)  # dardo saindo
			poli([Vector2(36, 12), Vector2(31, 13), Vector2(35, 8)],
				acento)
			for i in 3:
				var t := 0.3 + float(i) * 0.22
				disco(int(lerpf(8.0, 38.0, t)), int(lerpf(40.0, 10.0, t)),
					3, acento)
			ancora = Vector2(23, 25)
		"Cajado":
			_cabo(20, 44, 26, 16)
			curva(Vector2(26, 16), Vector2(18, 8), Vector2(24, 5), 3, escuro)
			curva(Vector2(26, 16), Vector2(34, 8), Vector2(28, 5), 3, escuro)
			disco(26, 11, 7, cor)  # orbe no topo
			brilho_ponto(23, 8, 2)
			anel(26, 11, 9, 1, acento)
			ancora = Vector2(26, 11)
		"Varinha":
			linha(14, 40, 32, 18, 4, cor)
			linha(15, 38, 31, 19, 2, claro)
			faisca(36, 13, acento, 6)  # estrela na ponta
			faisca(29, 8, gema, 3)
			faisca(42, 20, gema, 3)
			disco(13, 41, 3, escuro)
			ancora = Vector2(24, 29)
		"Cetro":
			linha(24, 44, 24, 18, 5, cor)
			linha(23, 44, 23, 18, 2, claro)
			poli([Vector2(15, 18), Vector2(17, 7), Vector2(21, 13),
				Vector2(24, 5), Vector2(27, 13), Vector2(31, 7),
				Vector2(33, 18)], acento)  # coroa do cetro
			disco(24, 15, 4, gema)
			anel(24, 30, 5, 2, escuro)
			ancora = Vector2(24, 30)
		"Orbe":
			disco(24, 21, 13, cor)
			brilho_ponto(18, 15, 4)
			curva(Vector2(13, 27), Vector2(24, 34), Vector2(35, 27), 2,
				acento.lightened(0.2))  # faixa de energia
			anel(24, 21, 16, 2, escuro)  # anel orbital
			disco(38, 12, 3, gema)
			poli([Vector2(16, 42), Vector2(32, 42), Vector2(28, 36),
				Vector2(20, 36)], escuro)  # base
			ancora = Vector2(24, 21)
		_:
			_lamina_diag(6, 26, v * 2)
			_cabo(12, 36, 7, 41)

func _armadura() -> void:
	match base:
		"Armadura":
			disco(13, 15, 7, escuro)  # ombreiras
			disco(35, 15, 7, escuro)
			poli([Vector2(15, 11), Vector2(33, 11), Vector2(35, 30),
				Vector2(31, 38), Vector2(17, 38), Vector2(13, 30)], cor)
			linha(24, 12, 24, 36, 2, escuro)  # divisao central
			curva(Vector2(16, 22), Vector2(24, 27), Vector2(32, 22), 2, claro)
			for i in 3:  # saiote de placas
				ret(16 + i * 6, 38, 5, 5, escuro if i % 2 == 0 else cor)
			ancora = Vector2(24, 20)
		"Cota":
			poli([Vector2(14, 10), Vector2(34, 10), Vector2(38, 20),
				Vector2(34, 22), Vector2(34, 40), Vector2(14, 40),
				Vector2(14, 22), Vector2(10, 20)], cor)
			for y in range(14, 39, 4):  # aneis da malha
				for x in range(16, 33, 4):
					anel(x + (2 if (y / 4) % 2 == 0 else 0), y, 2, 1, escuro)
			ret(14, 36, 20, 4, COURO_ESC)  # cinto
			ancora = Vector2(24, 24)
		"Peitoral", "Peitoral Largo":
			var larg := 15 if base == "Peitoral Largo" else 12
			poli([Vector2(24 - larg, 12), Vector2(24 + larg, 12),
				Vector2(24 + larg - 2, 32), Vector2(24, 40),
				Vector2(24 - larg + 2, 32)], cor)
			elipse(24 - larg / 2, 20, 6, 5, claro)  # peitorais
			elipse(24 + larg / 2, 20, 6, 5, claro)
			curva(Vector2(24 - larg + 3, 30), Vector2(24, 35),
				Vector2(24 + larg - 3, 30), 2, escuro)
			ancora = Vector2(24, 25)
		"Tunica":
			poli([Vector2(15, 10), Vector2(33, 10), Vector2(36, 42),
				Vector2(12, 42)], cor)
			tri(19, 10, 29, 10, 24, 20, escuro)  # decote V
			ret(13, 28, 22, 4, acento)  # faixa
			linha(24, 32, 24, 41, 2, escuro)
			ancora = Vector2(24, 24)
		"Manto", "Manto Longo":
			var fundo := 44 if base == "Manto Longo" else 38
			poli([Vector2(24, 5), Vector2(35, 12), Vector2(38, fundo),
				Vector2(30, fundo - 3), Vector2(24, fundo),
				Vector2(18, fundo - 3), Vector2(10, fundo),
				Vector2(13, 12)], cor)
			tri(18, 10, 30, 10, 24, 22, escuro)  # abertura
			disco(24, 13, 3, gema)  # fecho
			curva(Vector2(15, 16), Vector2(13, 30), Vector2(15, fundo - 4),
				2, claro)
			ancora = Vector2(24, 26)
		"Couraca":
			poli([Vector2(15, 11), Vector2(33, 11), Vector2(34, 38),
				Vector2(14, 38)], cor)
			linha(15, 16, 33, 32, 3, COURO_ESC)  # tiras cruzadas
			linha(33, 16, 15, 32, 3, COURO_ESC)
			for i in 4:
				disco(17 + i * 5, 13, 2, acento)  # rebites
			ret(14, 35, 20, 4, escuro)
			ancora = Vector2(24, 24)
		"Gibao":
			poli([Vector2(14, 11), Vector2(34, 11), Vector2(36, 40),
				Vector2(12, 40)], cor)
			for i in range(1, 5):  # acolchoado em losangos
				linha(13, 11 + i * 6, 35, 11 + i * 6, 1, escuro)
				linha(13 + i * 5, 11, 13 + i * 5, 40, 1, escuro)
			linha(24, 11, 24, 40, 2, acento)
			ancora = Vector2(24, 25)
		"Veste":
			poli([Vector2(16, 9), Vector2(32, 9), Vector2(34, 43),
				Vector2(14, 43)], cor)
			poli([Vector2(16, 11), Vector2(8, 26), Vector2(13, 28),
				Vector2(16, 20)], escuro)  # mangas largas
			poli([Vector2(32, 11), Vector2(40, 26), Vector2(35, 28),
				Vector2(32, 20)], escuro)
			linha(24, 10, 24, 42, 2, acento)
			for i in 4:
				disco(24, 16 + i * 7, 2, gema)  # botoes-gema
			ancora = Vector2(24, 24)
		"Colete":
			poli([Vector2(14, 10), Vector2(21, 10), Vector2(22, 38),
				Vector2(13, 38)], cor)
			poli([Vector2(34, 10), Vector2(27, 10), Vector2(26, 38),
				Vector2(35, 38)], cor.darkened(0.07))
			ret(20, 14, 8, 20, PAPEL.darkened(0.15))  # camisa aberta
			for i in 3:
				disco(16, 18 + i * 7, 2, acento)
				disco(32, 18 + i * 7, 2, acento)
			ancora = Vector2(24, 24)
		"Casaco":
			poli([Vector2(14, 12), Vector2(34, 12), Vector2(36, 43),
				Vector2(12, 43)], cor)
			elipse(24, 11, 11, 5, claro)  # gola de pelo
			linha(24, 14, 24, 42, 2, escuro)
			for i in 4:
				disco(20, 19 + i * 6, 2, acento)
				disco(28, 19 + i * 6, 2, acento)
			ret(14, 32, 7, 5, escuro)  # bolsos
			ret(27, 32, 7, 5, escuro)
			ancora = Vector2(24, 25)
		"Armadura Leve":
			disco(35, 14, 6, escuro)  # uma ombreira so
			poli([Vector2(16, 11), Vector2(32, 11), Vector2(33, 36),
				Vector2(15, 36)], cor)
			curva(Vector2(16, 20), Vector2(24, 25), Vector2(32, 20), 2, claro)
			linha(16, 30, 32, 30, 3, acento)
			ancora = Vector2(24, 23)
		"Armadura Pesada":
			poli([Vector2(3, 20), Vector2(7, 9), Vector2(17, 8),
				Vector2(18, 20), Vector2(11, 24)], escuro)  # ombreiras
			poli([Vector2(45, 20), Vector2(41, 9), Vector2(31, 8),
				Vector2(30, 20), Vector2(37, 24)], escuro)
			linha(6, 13, 16, 12, 2, claro)
			linha(42, 13, 32, 12, 2, claro)
			poli([Vector2(15, 10), Vector2(33, 10), Vector2(35, 34),
				Vector2(13, 34)], cor)
			elipse(24, 16, 7, 4, claro)  # peitoral alto
			for i in 3:
				ret(14, 21 + i * 5, 20, 2, escuro)  # placas
			for i in 4:
				ret(13 + i * 6, 34, 5, 7, escuro if i % 2 == 0 else cor)
			ancora = Vector2(24, 22)
		_:
			_armadura_generica()

func _armadura_generica() -> void:
	poli([Vector2(15, 11), Vector2(33, 11), Vector2(35, 38),
		Vector2(13, 38)], cor)
	linha(24, 12, 24, 37, 2, escuro)

func _capacete() -> void:
	match base:
		"Elmo":
			disco(24, 22, 14, cor)
			apagar_ret(8, 27, 32, 14)
			ret(10, 24, 28, 5, escuro)  # faixa
			ret(22, 24, 4, 12, cor)  # nasal
			poli([Vector2(11, 28), Vector2(18, 28), Vector2(17, 38),
				Vector2(12, 36)], escuro)  # protecao de bochecha
			poli([Vector2(37, 28), Vector2(30, 28), Vector2(31, 38),
				Vector2(36, 36)], escuro)
			curva(Vector2(24, 8), Vector2(24, 14), Vector2(24, 24), 3, claro)
			ancora = Vector2(24, 17)
		"Capacete":
			disco(24, 24, 14, cor)
			apagar_ret(8, 28, 32, 14)
			elipse(24, 28, 17, 4, escuro)  # aba
			ret(21, 9, 6, 8, acento)  # crista curta
			ancora = Vector2(24, 19)
		"Capuz":
			poli([Vector2(24, 5), Vector2(36, 14), Vector2(38, 34),
				Vector2(31, 30), Vector2(24, 33), Vector2(17, 30),
				Vector2(10, 34), Vector2(12, 14)], cor)
			elipse(24, 21, 9, 11, Color(0.16, 0.12, 0.12))  # sombra do rosto
			curva(Vector2(15, 14), Vector2(24, 8), Vector2(33, 14), 2, claro)
			poli([Vector2(14, 34), Vector2(34, 34), Vector2(38, 43),
				Vector2(10, 43)], escuro)  # ombros
			ancora = Vector2(24, 38)
		"Coroa":
			poli([Vector2(10, 36), Vector2(10, 18), Vector2(17, 27),
				Vector2(24, 13), Vector2(31, 27), Vector2(38, 18),
				Vector2(38, 36)], cor)
			ret(10, 32, 28, 5, escuro)
			disco(17, 29, 3, gema)
			disco(31, 29, 3, acento)
			disco(24, 24, 4, gema)
			faisca(24, 10, claro, 3)
			ancora = Vector2(24, 24)
		"Tiara":
			curva(Vector2(11, 30), Vector2(24, 12), Vector2(37, 30), 4, cor)
			curva(Vector2(12, 28), Vector2(24, 14), Vector2(36, 28), 2, claro)
			losango(24, 22, 5, 7, gema)
			disco(15, 25, 2, acento)
			disco(33, 25, 2, acento)
			ancora = Vector2(24, 22)
		"Mascara":
			elipse(24, 24, 13, 16, cor)
			elipse(18, 21, 4, 3, Color(0.10, 0.08, 0.10))  # olhos
			elipse(30, 21, 4, 3, Color(0.10, 0.08, 0.10))
			px(18, 21, gema)
			px(30, 21, gema)
			linha(24, 16, 24, 29, 3, claro)  # nariz
			curva(Vector2(14, 27), Vector2(18, 31), Vector2(21, 32), 1,
				escuro)
			curva(Vector2(34, 27), Vector2(30, 31), Vector2(27, 32), 1,
				escuro)
			curva(Vector2(18, 34), Vector2(24, 37), Vector2(30, 34), 2,
				escuro)  # boca
			curva(Vector2(13, 14), Vector2(24, 8), Vector2(35, 14), 2, claro)
			ancora = Vector2(24, 13)
		"Chapeu":
			elipse(24, 32, 18, 5, escuro)  # aba larga
			poli([Vector2(15, 32), Vector2(20, 12), Vector2(27, 6),
				Vector2(30, 16), Vector2(33, 32)], cor)  # copa pontuda
			ret(15, 27, 18, 5, acento)  # faixa
			disco(31, 29, 3, gema)
			ancora = Vector2(24, 20)
		"Diadema":
			curva(Vector2(10, 26), Vector2(24, 10), Vector2(38, 26), 5, cor)
			for i in 5:  # gemas penduradas
				var x := 14 + i * 5
				var y := 24 - int(sin(float(i) / 4.0 * PI) * 6.0)
				linha(x, y, x, y + 4, 1, escuro)
				losango(x, y + 7, 2, 3, gema if i % 2 == 0 else acento)
			ancora = Vector2(24, 15)
		"Bandana":
			poli([Vector2(10, 20), Vector2(24, 10), Vector2(38, 20),
				Vector2(38, 28), Vector2(10, 28)], cor)
			for i in 5:
				disco(14 + i * 5, 21, 2, acento if i % 2 == 0 else claro)
			disco(38, 24, 4, escuro)  # no
			poli([Vector2(38, 26), Vector2(44, 34), Vector2(39, 36),
				Vector2(36, 29)], cor)
			poli([Vector2(36, 27), Vector2(39, 38), Vector2(34, 38),
				Vector2(34, 29)], escuro)
			ancora = Vector2(24, 19)
		"Casco":
			disco(24, 25, 15, cor)
			apagar_ret(7, 29, 34, 14)
			for i in range(-2, 3):  # sulcos da carapaca
				curva(Vector2(24 + i * 6, 11), Vector2(24 + i * 8, 20),
					Vector2(24 + i * 7, 29), 2, escuro)
			ret(9, 27, 30, 4, escuro)
			ancora = Vector2(24, 18)
		"Gorro":
			disco(24, 24, 13, cor)
			apagar_ret(9, 27, 30, 14)
			ret(10, 26, 28, 6, escuro)  # barra dobrada
			disco(24, 9, 5, acento)  # pompom
			curva(Vector2(14, 18), Vector2(24, 12), Vector2(34, 18), 2, claro)
			ancora = Vector2(24, 20)
		"Elmo Fechado":
			ret(13, 8, 22, 30, cor)  # elmo de balde
			ret(13, 8, 22, 5, claro)
			ret(17, 19, 14, 3, Color(0.08, 0.07, 0.08))  # fenda dos olhos
			ret(22, 15, 4, 18, escuro)  # cruz
			for i in 4:
				disco(18 + i * 4, 33, 1, escuro)  # furos de ar
			ancora = Vector2(24, 11)
		_:
			disco(24, 24, 14, cor)
			apagar_ret(8, 28, 32, 14)

func _escudo_livro() -> void:
	if tipo == "livro_magia" or base in ["Tomo", "Grimorio", "Codice",
			"Manual Arcano", "Livro Runico", "Livro Arcano"]:
		_livro_magico()
		return
	# divisao heraldica deterministica do hash
	var divisao := (h >> 4) % 5
	match base:
		"Escudo":
			poli([Vector2(12, 8), Vector2(36, 8), Vector2(36, 26),
				Vector2(24, 42), Vector2(12, 26)], cor)
			_heraldica(divisao, Rect2i(13, 9, 22, 30))
			ancora = Vector2(24, 21)
		"Broquel":
			disco(24, 24, 13, cor)
			anel(24, 24, 13, 3, escuro)
			disco(24, 24, 6, claro)  # umbo
			disco(24, 24, 3, acento)
			for i in 8:
				var ang := TAU * float(i) / 8.0
				disco(int(24.0 + cos(ang) * 10.0),
					int(24.0 + sin(ang) * 10.0), 2, escuro)
			ancora = Vector2(24, 24)
		"Escudo Torre":
			ret(14, 6, 20, 36, cor)
			_heraldica(divisao, Rect2i(15, 7, 18, 34))
			ret_o(14, 6, 20, 36, escuro, 3)
			disco(24, 22, 5, claro)  # umbo
			disco(24, 22, 2, acento)
			for i in 4:
				disco(17, 10 + i * 9, 1, escuro)
				disco(31, 10 + i * 9, 1, escuro)
			ancora = Vector2(24, 33)
		"Escudo Redondo":
			disco(24, 24, 17, cor)
			anel(24, 24, 17, 3, escuro)
			anel(24, 24, 11, 2, acento)
			disco(24, 24, 5, claro)
			for i in 6:
				var ang := TAU * float(i) / 6.0 + float(h % 6) * 0.2
				linha(24, 24, int(24.0 + cos(ang) * 14.0),
					int(24.0 + sin(ang) * 14.0), 2, escuro)
			ancora = Vector2(24, 24)
		"Escudo Largo":
			poli([Vector2(8, 10), Vector2(40, 10), Vector2(38, 28),
				Vector2(24, 43), Vector2(10, 28)], cor)
			_heraldica(divisao, Rect2i(10, 11, 28, 28))
			ancora = Vector2(24, 22)
		"Pavese":
			ret(13, 4, 22, 40, cor)
			linha(24, 4, 24, 44, 4, escuro)  # nervura central
			linha(23, 5, 23, 43, 1, claro)
			_heraldica(divisao, Rect2i(14, 5, 20, 38))
			linha(24, 4, 24, 44, 3, escuro)
			disco(24, 20, 4, claro)
			ret(18, 42, 12, 3, MADEIRA)  # apoio
			ancora = Vector2(24, 33)
		_:
			disco(24, 24, 15, cor)
			anel(24, 24, 15, 3, escuro)
			ancora = Vector2(24, 24)

func _heraldica(divisao: int, area: Rect2i) -> void:
	# campo dividido do escudo + faixa da borda, recortado na silhueta
	var dados := img.get_data()
	var saida := dados.duplicate()
	for y in TAM:
		for x in TAM:
			var idx := (y * TAM + x) * 4
			if dados[idx + 3] < 230:
				continue
			if x >= area.position.x and x < area.position.x + area.size.x \
					and y >= area.position.y \
					and y < area.position.y + area.size.y:
				var pintar := false
				match divisao:
					0:
						pintar = x >= 24
					1:
						pintar = y >= area.position.y + area.size.y / 2
					2:
						pintar = x + y >= 48
					3:
						pintar = absi(x - 24) < (y - area.position.y) / 2
					_:
						pintar = (x >= 24) != (y >= area.position.y
							+ area.size.y / 2)
				if pintar:
					_misturar(saida, idx, acento, 0.55)
			var borda := x < 2 or y < 2 or x >= TAM - 2 or y >= TAM - 2 \
				or dados[(y * TAM + x - 2) * 4 + 3] < 128 \
				or dados[(y * TAM + x + 2) * 4 + 3] < 128 \
				or dados[((y - 2) * TAM + x) * 4 + 3] < 128 \
				or dados[((y + 2) * TAM + x) * 4 + 3] < 128
			if borda:
				_misturar(saida, idx, escuro, 0.8)
	img.set_data(TAM, TAM, false, Image.FORMAT_RGBA8, saida)

func _livro_magico() -> void:
	var larg := 26
	var alt := 34
	match base:
		"Tomo":
			larg = 30
			alt = 32
		"Codice":
			larg = 22
			alt = 38
		"Manual Arcano":
			larg = 24
			alt = 30
	var x0 := 24 - larg / 2
	var y0 := 24 - alt / 2
	ret(x0 + 3, y0 + 2, larg, alt, PAPEL)  # paginas
	ret(x0, y0, larg, alt, cor)  # capa
	ret(x0, y0, 6, alt, escuro)  # lombada
	ret_o(x0 + 3, y0 + 3, larg - 6, alt - 6, acento, 2)
	match base:
		"Grimorio":
			elipse(24, 22, 7, 5, PAPEL)  # olho na capa
			disco(24, 22, 3, gema)
			px(24, 22, Color.BLACK)
			ret(x0 + larg - 4, y0 + 8, 5, 6, escuro)  # fechos
			ret(x0 + larg - 4, y0 + alt - 14, 5, 6, escuro)
		"Livro Runico":
			anel(24, 23, 9, 2, acento)  # circulo runico
			for i in 8:
				var ang := TAU * float(i) / 8.0
				px(int(24.0 + cos(ang) * 9.0), int(23.0 + sin(ang) * 9.0),
					gema)
			losango(24, 23, 4, 5, gema)
		"Livro Arcano":
			faisca(24, 22, acento, 7)
			anel(24, 22, 10, 1, gema)
		"Manual Arcano":
			for i in 4:
				ret(x0 + 9, y0 + 8 + i * 6, larg - 14, 2, acento)
		_:
			losango(24, 23, 6, 8, acento)
			disco(24, 23, 3, gema)
	ancora = Vector2(24, 36)
	com_emblema = false

func _bota_unica(x: int, altura: int, largura: int, c: Color,
		biqueira := 8) -> void:
	# cano + pe apontando pra direita, sola embaixo
	ret(x, 42 - altura, largura, altura - 8, c)
	poli([Vector2(x, 34), Vector2(x + largura + biqueira, 36),
		Vector2(x + largura + biqueira + 1, 41), Vector2(x, 41)],
		c.darkened(0.08))
	ret(x - 1, 41, largura + biqueira + 3, 3, COURO_ESC)  # sola
	ret(x, 42 - altura, largura, 4, c.lightened(0.25))  # boca do cano
	linha(x + largura - 2, 42 - altura + 5, x + largura - 2, 33, 1,
		c.darkened(0.3))

func _bota_calca_anel() -> void:
	match base:
		"Botas":
			_bota_unica(6, 29, 9, escuro, 5)
			_bota_unica(25, 31, 9, cor, 6)
			ancora = Vector2(29, 20)
		"Botina":
			_bota_unica(14, 20, 13, cor)
			linha(16, 28, 25, 28, 2, acento)
			ancora = Vector2(20, 30)
		"Coturno":
			_bota_unica(6, 33, 9, escuro, 5)
			_bota_unica(25, 33, 9, cor, 6)
			for i in 4:  # cadarcos cruzados
				linha(27, 14 + i * 5, 32, 17 + i * 5, 1, PAPEL)
				linha(32, 14 + i * 5, 27, 17 + i * 5, 1, PAPEL)
			ancora = Vector2(29, 12)
		"Sandalia", "Sandalia Alta":
			for par in 2:
				var x := 7 + par * 19
				elipse(x + 8, 41, 10, 4, MADEIRA)  # sola
				elipse(x + 8, 38, 8, 4, cor.darkened(0.1))  # pe
				curva(Vector2(x + 1, 39), Vector2(x + 8, 31),
					Vector2(x + 15, 39), 3, cor)  # tiras
				linha(x + 8, 32, x + 8, 40, 2, escuro)
				if base == "Sandalia Alta":
					curva(Vector2(x + 3, 35), Vector2(x + 13, 24),
						Vector2(x + 4, 14), 2, cor)
					curva(Vector2(x + 13, 35), Vector2(x + 3, 24),
						Vector2(x + 12, 14), 2, escuro)
					ret(x + 2, 12, 12, 3, acento)
			ancora = Vector2(24, 34)
		"Sapato":
			poli([Vector2(10, 24), Vector2(20, 20), Vector2(34, 30),
				Vector2(41, 36), Vector2(41, 40), Vector2(10, 40)], cor)
			elipse(16, 24, 7, 5, escuro)  # abertura
			ret(9, 40, 33, 3, COURO_ESC)
			ret(10, 40, 7, 5, escuro)  # salto
			linha(21, 26, 30, 32, 3, acento)
			disco(31, 30, 3, gema)  # fivela
			ancora = Vector2(24, 34)
		"Bota Alta":
			_bota_unica(13, 38, 13, cor)
			ret(11, 4, 17, 7, escuro)  # cano dobrado
			linha(15, 14, 15, 32, 2, acento)
			ancora = Vector2(19, 22)
		"Bota Curta":
			_bota_unica(13, 22, 13, cor)
			ret(11, 18, 17, 5, acento)  # faixa
			ancora = Vector2(19, 30)
		"Botas Leves":
			_bota_unica(6, 27, 9, escuro, 5)
			_bota_unica(25, 29, 9, cor, 6)
			poli([Vector2(25, 16), Vector2(15, 10), Vector2(17, 18),
				Vector2(25, 20)], acento)  # asinha lateral
			ancora = Vector2(29, 20)
		"Botas Pesadas":
			_bota_unica(5, 29, 10, escuro, 5)
			_bota_unica(24, 31, 10, cor, 6)
			for i in 3:
				ret(24, 14 + i * 7, 10, 3, escuro)  # placas
			ret(34, 34, 7, 7, claro)  # biqueira de metal
			ancora = Vector2(30, 18)
		"Calca", "Calca Longa", "Calca Justa", "Calca Larga", \
				"Calca Curta", "Calcao", "Calca Reforcada":
			var larg := 10
			var fundo := 42
			if base == "Calca Larga":
				larg = 13
			elif base == "Calca Justa":
				larg = 7
			elif base in ["Calca Curta", "Calcao"]:
				fundo = 30
			ret(12, 7, 24, 7, escuro)  # cos
			ret(12, 7, 24, 2, acento)
			disco(24, 10, 2, gema)  # botao
			poli([Vector2(13, 14), Vector2(23, 14), Vector2(22, fundo),
				Vector2(24 - larg, fundo)], cor)
			poli([Vector2(25, 14), Vector2(35, 14),
				Vector2(24 + larg, fundo), Vector2(26, fundo)],
				cor.darkened(0.08))
			linha(15, 16, 19, 22, 2, escuro)  # bolsos
			linha(33, 16, 29, 22, 2, escuro)
			linha(21, 18, 20, fundo - 4, 1, escuro)
			linha(27, 18, 28, fundo - 4, 1, escuro)
			if base == "Calca Reforcada":
				elipse(18, 27, 5, 6, escuro)  # joelheiras
				elipse(30, 27, 5, 6, escuro)
				disco(18, 27, 2, acento)
				disco(30, 27, 2, acento)
			if fundo == 42:
				ret(24 - larg, 39, larg - 1, 3, claro)
				ret(26, 39, larg - 1, 3, claro)
			ancora = Vector2(24, 20)
		"Saia Longa", "Saia Curta", "Saia Reforcada":
			var fundo2 := 42 if base != "Saia Curta" else 30
			ret(15, 7, 18, 6, escuro)
			poli([Vector2(15, 13), Vector2(33, 13), Vector2(40, fundo2),
				Vector2(8, fundo2)], cor)
			for i in range(-2, 3):  # pregas
				linha(24 + i * 4, 14, 24 + i * 7, fundo2 - 1, 1, escuro)
			if base == "Saia Reforcada":
				for i in 4:
					ret(11 + i * 7, fundo2 - 9, 6, 8,
						escuro if i % 2 == 0 else acento)
			else:
				linha(9, fundo2 - 3, 39, fundo2 - 3, 2, acento)
			ancora = Vector2(24, 20)
		"Anel", "Alianca", "Sinete", "Anel Largo", "Anel Fino", \
				"Anel Duplo", "Aro", "Anel Alto":
			com_emblema = false
			match base:
				"Alianca":
					anel(24, 27, 13, 5, cor)
					anel(24, 27, 13, 2, claro)
					brilho_ponto(15, 18, 2)
				"Sinete":
					anel(24, 29, 12, 5, cor)
					elipse(24, 15, 9, 7, escuro)  # mesa do sinete
					elipse(24, 15, 7, 5, acento)
					_emblema(24, 15)
				"Anel Largo":
					anel(24, 27, 14, 8, cor)
					anel(24, 27, 14, 3, claro)
					disco(24, 12, 4, gema)
				"Anel Fino":
					anel(24, 28, 12, 3, cor)
					losango(24, 14, 4, 5, gema)
					px(23, 12, Color.WHITE)
				"Anel Duplo":
					anel(18, 27, 11, 4, cor)
					anel(30, 27, 11, 4, acento)
					disco(18, 15, 3, gema)
					disco(30, 15, 3, gema.lightened(0.3))
				"Aro":
					anel(24, 25, 15, 6, cor)
					anel(24, 25, 15, 2, claro)
					brilho_ponto(14, 15, 3)
				"Anel Alto":
					anel(24, 30, 12, 5, cor)
					poli([Vector2(18, 20), Vector2(30, 20), Vector2(27, 8),
						Vector2(21, 8)], escuro)  # castao alto
					losango(24, 14, 5, 6, gema)
					px(22, 11, Color.WHITE)
				_:
					anel(24, 28, 13, 5, cor)
					anel(24, 28, 13, 2, claro)
					losango(24, 13, 6, 7, gema)
					px(22, 10, Color.WHITE)
					disco(16, 17, 2, acento)
					disco(32, 17, 2, acento)
		_:
			_bota_unica(14, 30, 12, cor)
			ancora = Vector2(20, 22)

func _loot() -> void:
	com_emblema = false
	match base:
		"Pele", "Pelagem":
			poli([Vector2(14, 8), Vector2(34, 8), Vector2(40, 20),
				Vector2(36, 34), Vector2(38, 42), Vector2(28, 38),
				Vector2(20, 42), Vector2(12, 36), Vector2(9, 22)], cor)
			if base == "Pelagem":
				for i in 9:  # tufos
					var x := 13 + (h >> i) % 22
					tri(x, 36, x + 3, 44, x + 6, 36, escuro)
			else:
				elipse(20, 18, 6, 5, escuro)
				elipse(30, 28, 5, 4, escuro)
				elipse(25, 33, 4, 3, claro)
				disco(12, 40, 3, escuro)
				disco(36, 40, 3, escuro)
			linha(14, 10, 34, 10, 2, claro)
		"Presa", "Dente":
			if base == "Dente":
				poli([Vector2(15, 12), Vector2(33, 12), Vector2(34, 24),
					Vector2(29, 40), Vector2(24, 30), Vector2(19, 40),
					Vector2(14, 24)], OSSO_COR)
				elipse(24, 16, 8, 4, Color.WHITE)
				curva(Vector2(18, 22), Vector2(24, 26), Vector2(30, 22), 1,
					cor)
			else:
				curva(Vector2(16, 8), Vector2(34, 14), Vector2(30, 40), 9,
					OSSO_COR)
				curva(Vector2(18, 10), Vector2(32, 16), Vector2(29, 36), 4,
					Color.WHITE)
				ret(12, 6, 10, 7, cor)  # raiz
		"Garra":
			for i in 3:
				var x := 14 + i * 9
				curva(Vector2(x, 10), Vector2(x + 8, 24),
					Vector2(x + 2, 42), 6 - i, cor if i != 1 else claro)
			ret(11, 7, 26, 6, escuro)
		"Chifre":
			curva(Vector2(14, 40), Vector2(12, 18), Vector2(30, 7), 10, cor)
			curva(Vector2(16, 38), Vector2(15, 20), Vector2(29, 10), 4,
				claro)
			for i in 4:  # aneis do chifre
				var t := float(i) / 4.0
				disco(int(lerpf(14.0, 27.0, t)), int(lerpf(36.0, 11.0, t)),
					3, escuro)
		"Escama":
			for fileira in 4:
				for i in 4:
					var x := 13 + i * 7 + (3 if fileira % 2 == 1 else 0)
					var y := 12 + fileira * 7
					elipse(x, y, 6, 6, cor if (i + fileira) % 2 == 0
						else escuro)
					elipse(x, y - 1, 4, 4, claro)
		"Pena", "Pluma":
			curva(Vector2(16, 42), Vector2(24, 24), Vector2(34, 7), 3,
				escuro)  # haste
			for i in 8:
				var t := float(i) / 7.0
				var x := int(lerpf(18.0, 33.0, t))
				var y := int(lerpf(38.0, 10.0, t))
				var comp := int(sin(t * PI) * 11.0) + 3
				linha(x, y, x - comp, y - 5, 3, cor)
				linha(x, y, x + comp / 2, y - 7, 3, claro)
			if base == "Pluma":
				disco(20, 36, 6, claro)
				disco(27, 30, 5, cor)
		"Osso":
			linha(14, 34, 34, 14, 7, OSSO_COR)
			disco(12, 32, 6, OSSO_COR)
			disco(16, 38, 6, OSSO_COR)
			disco(32, 10, 6, OSSO_COR)
			disco(36, 16, 6, OSSO_COR)
			linha(16, 32, 32, 16, 2, Color.WHITE)
			disco(24, 24, 3, cor)
		"Olho":
			disco(24, 24, 15, Color(0.96, 0.94, 0.90))
			disco(24, 24, 9, cor)  # iris
			disco(24, 24, 4, Color(0.08, 0.06, 0.08))
			brilho_ponto(20, 19, 3)
			for i in 5:  # veias
				var ang := float(i) * 1.25 + float(h % 10) * 0.1
				linha(int(24.0 + cos(ang) * 10.0),
					int(24.0 + sin(ang) * 10.0),
					int(24.0 + cos(ang) * 14.0),
					int(24.0 + sin(ang) * 14.0), 1, Color(0.8, 0.3, 0.3))
		"Asa":
			poli([Vector2(10, 38), Vector2(12, 14), Vector2(24, 20),
				Vector2(30, 8), Vector2(34, 20), Vector2(42, 14),
				Vector2(38, 30), Vector2(30, 26), Vector2(24, 34),
				Vector2(17, 28)], cor)
			linha(12, 16, 24, 22, 2, escuro)
			linha(24, 22, 32, 12, 2, escuro)
			linha(24, 22, 38, 28, 2, escuro)
		"Cauda":
			curva(Vector2(12, 40), Vector2(38, 38), Vector2(36, 14), 7, cor)
			curva(Vector2(14, 38), Vector2(35, 35), Vector2(34, 17), 3, claro)
			disco(36, 11, 6, escuro)  # tufo da ponta
			tri(32, 8, 40, 8, 36, 2, escuro)
		"Veneno":
			disco(24, 30, 12, Color(0.75, 0.9, 0.8))  # frasco
			disco(24, 32, 10, cor)
			ret(20, 10, 8, 10, Color(0.75, 0.9, 0.8))
			ret(19, 7, 10, 5, COURO_ESC)  # rolha
			disco(20, 28, 3, claro)
			disco(28, 35, 2, claro)
			tri(24, 26, 28, 33, 20, 33, Color(0.15, 0.4, 0.15))
		"Teia":
			for i in 8:
				var ang := TAU * float(i) / 8.0
				linha(24, 24, int(24.0 + cos(ang) * 17.0),
					int(24.0 + sin(ang) * 17.0), 2, cor)
			for r in [6, 11, 16]:
				anel(24, 24, r, 2, claro)
			disco(24, 24, 3, escuro)
		"Couro":
			ret(10, 17, 28, 22, cor)  # rolo de couro
			elipse(24, 17, 14, 6, claro)
			elipse(24, 17, 8, 3, escuro)
			linha(12, 26, 36, 26, 2, escuro)
			linha(12, 33, 36, 33, 2, escuro)
		"Ferrao":
			curva(Vector2(14, 40), Vector2(30, 34), Vector2(38, 12), 8, cor)
			curva(Vector2(16, 38), Vector2(30, 32), Vector2(36, 15), 3, claro)
			disco(13, 40, 6, escuro)
			linha(30, 26, 38, 28, 2, escuro)
		"Faixa":
			anel(24, 24, 14, 7, cor)  # rolo de faixa
			anel(24, 24, 8, 3, claro)
			poli([Vector2(34, 30), Vector2(43, 40), Vector2(36, 43),
				Vector2(30, 34)], escuro)
		"Cristal":
			poli([Vector2(24, 5), Vector2(33, 20), Vector2(29, 42),
				Vector2(19, 42), Vector2(15, 20)], cor)
			poli([Vector2(13, 16), Vector2(19, 26), Vector2(17, 42),
				Vector2(10, 40), Vector2(9, 24)], escuro)
			poli([Vector2(35, 14), Vector2(40, 26), Vector2(38, 42),
				Vector2(30, 42), Vector2(31, 24)], claro)
			linha(24, 8, 24, 40, 2, Color.WHITE)
		"Erva":
			for i in 5:
				var x := 14 + i * 5
				curva(Vector2(24, 42), Vector2(x, 28), Vector2(x, 12), 3,
					cor)
				elipse(x, 12, 4, 6, claro)
			ret(19, 38, 10, 5, COURO_ESC)
		"Nucleo":
			disco(24, 24, 13, cor)
			disco(24, 24, 8, claro)
			disco(24, 24, 4, Color.WHITE)
			for i in 6:
				var ang := TAU * float(i) / 6.0 + 0.3
				linha(int(24.0 + cos(ang) * 13.0),
					int(24.0 + sin(ang) * 13.0),
					int(24.0 + cos(ang) * 18.0),
					int(24.0 + sin(ang) * 18.0), 3, escuro)
		"Minerio":
			poli([Vector2(10, 34), Vector2(14, 18), Vector2(26, 10),
				Vector2(38, 18), Vector2(40, 34), Vector2(28, 42),
				Vector2(14, 42)], Color(0.45, 0.42, 0.40))
			for i in 7:
				disco(16 + (h >> (i * 2)) % 18, 18 + (h2 >> i) % 18, 3, cor)
				px(16 + (h >> (i * 2)) % 18, 17 + (h2 >> i) % 18,
					Color.WHITE)
		"MachadoQuebrado":
			_cabo(16, 42, 28, 18)
			poli([Vector2(27, 12), Vector2(40, 15), Vector2(34, 20),
				Vector2(39, 24), Vector2(28, 26)], cor)
			linha(30, 14, 33, 24, 2, Color(0.2, 0.15, 0.1))  # rachadura
		"Ectoplasma":
			disco(24, 20, 13, cor)
			poli([Vector2(11, 20), Vector2(37, 20), Vector2(37, 38),
				Vector2(31, 33), Vector2(25, 39), Vector2(19, 33),
				Vector2(13, 38), Vector2(11, 34)], cor)
			disco(19, 20, 3, escuro)
			disco(29, 20, 3, escuro)
			elipse(24, 28, 4, 3, escuro)
			brilho_ponto(18, 13, 3)
		"Gema":
			poli([Vector2(14, 16), Vector2(34, 16), Vector2(40, 26),
				Vector2(24, 42), Vector2(8, 26)], cor)
			poli([Vector2(14, 16), Vector2(34, 16), Vector2(30, 26),
				Vector2(18, 26)], claro)
			linha(18, 26, 24, 42, 1, escuro)
			linha(30, 26, 24, 42, 1, escuro)
			brilho_ponto(18, 20, 2)
		"Coracao":
			disco(17, 19, 8, cor)
			disco(31, 19, 8, cor)
			poli([Vector2(10, 22), Vector2(38, 22), Vector2(24, 42)], cor)
			brilho_ponto(16, 16, 3)
			curva(Vector2(24, 24), Vector2(20, 30), Vector2(24, 37), 2,
				escuro)
		_:
			disco(24, 24, 14, cor)
			brilho_ponto(18, 18, 4)

func _tigela(c: Color) -> void:
	poli([Vector2(8, 29), Vector2(40, 29), Vector2(35, 40),
		Vector2(13, 40)], c)
	elipse(24, 29, 16, 4, c.darkened(0.25))
	ret(18, 40, 12, 3, c.darkened(0.35))

func _vapor() -> void:
	for i in 3:
		var x := 17 + i * 7
		curva(Vector2(x, 18), Vector2(x - 3, 12), Vector2(x, 6), 2,
			Color(0.9, 0.92, 0.95, 0.8))

func _comida_bebida() -> void:
	com_emblema = false
	if tipo == "bebida":
		_bebida()
		return
	match base:
		"Sopa", "Ensopado", "Mingau", "Farofa":
			_vapor()
			elipse(24, 27, 14, 5, cor)  # conteudo
			_tigela(acento if base != "Ensopado" else COURO_ESC)
			if base == "Ensopado":
				disco(18, 26, 4, Color(0.7, 0.35, 0.25))
				disco(29, 27, 3, Color(0.9, 0.6, 0.3))
				disco(24, 25, 2, Color(0.4, 0.7, 0.3))
			elif base == "Farofa":
				for i in 8:
					px(14 + (h >> i) % 20, 25 + (h2 >> i) % 4,
						Color(0.95, 0.8, 0.45))
			elif base == "Mingau":
				linha(30, 26, 40, 12, 3, Color(0.8, 0.82, 0.86))  # colher
				elipse(41, 10, 4, 5, Color(0.85, 0.87, 0.9))
			else:
				disco(19, 26, 3, claro)
				disco(28, 27, 2, acento)
		"Assado", "Carne":
			elipse(24, 36, 17, 6, PAPEL.darkened(0.1))  # prato
			elipse(23, 28, 14, 10, cor)
			elipse(19, 24, 8, 5, claro)
			if base == "Assado":
				linha(34, 24, 42, 16, 4, OSSO_COR)  # osso
				disco(43, 14, 4, OSSO_COR)
				disco(40, 12, 4, OSSO_COR)
			else:
				elipse(23, 28, 6, 4, Color(0.95, 0.75, 0.7))
			disco(14, 33, 3, Color(0.4, 0.7, 0.3))
		"Torta":
			elipse(24, 32, 17, 8, Color(0.85, 0.62, 0.35))
			elipse(24, 28, 16, 8, cor)
			for i in 4:  # grade da massa
				linha(12 + i * 7, 24, 16 + i * 7, 33, 2,
					Color(0.9, 0.7, 0.42))
				linha(10, 25 + i * 3, 38, 25 + i * 3, 1,
					Color(0.9, 0.7, 0.42))
			disco(24, 21, 4, acento)
		"Bolo":
			ret(11, 28, 26, 13, cor)
			ret(14, 18, 20, 11, claro)
			ret(11, 28, 26, 4, acento)  # cobertura escorrendo
			for i in 4:
				ret(13 + i * 7, 32, 3, 4 + (h >> i) % 4, acento)
			disco(24, 14, 4, gema)  # cereja
			curva(Vector2(24, 12), Vector2(28, 8), Vector2(31, 8), 1,
				Color(0.3, 0.5, 0.25))
			elipse(24, 42, 16, 3, PAPEL.darkened(0.15))
		"Pao":
			elipse(24, 28, 16, 11, Color(0.85, 0.62, 0.32))
			elipse(24, 25, 14, 8, Color(0.92, 0.72, 0.42))
			for i in 3:
				linha(15 + i * 8, 21, 19 + i * 8, 27, 2,
					Color(0.65, 0.42, 0.2))
			disco(24, 31, 5, cor)  # recheio/sabor
		"Queijo":
			poli([Vector2(6, 38), Vector2(42, 38), Vector2(42, 12)], cor)
			poli([Vector2(6, 38), Vector2(42, 12), Vector2(42, 22),
				Vector2(15, 38)], claro)
			disco(31, 31, 5, escuro)
			disco(37, 23, 4, escuro)
			disco(23, 35, 3, escuro)
		"Salada":
			_tigela(Color(0.55, 0.4, 0.28))
			for i in 7:
				var x := 13 + i * 4
				elipse(x, 24 - (h >> i) % 5, 5, 4,
					Color(0.35, 0.7, 0.3) if i % 2 == 0 else cor)
			disco(19, 22, 4, Color(0.85, 0.3, 0.25))
			disco(30, 21, 4, Color(0.85, 0.3, 0.25))
		"Doce":
			disco(24, 24, 11, cor)  # bala redonda
			curva(Vector2(16, 18), Vector2(24, 24), Vector2(32, 30), 3,
				claro)
			curva(Vector2(32, 18), Vector2(24, 24), Vector2(16, 30), 3,
				acento)
			poli([Vector2(14, 24), Vector2(5, 17), Vector2(7, 24),
				Vector2(5, 31)], claro)  # papel torcido
			poli([Vector2(34, 24), Vector2(43, 17), Vector2(41, 24),
				Vector2(43, 31)], claro)
		"Biscoito":
			disco(24, 24, 15, Color(0.82, 0.6, 0.35))
			anel(24, 24, 15, 3, Color(0.65, 0.42, 0.2))
			for i in 8:
				disco(15 + (h >> (i * 2)) % 18, 15 + (h2 >> i) % 18, 3,
					cor)
		"Peixe":
			poli([Vector2(8, 24), Vector2(22, 13), Vector2(36, 18),
				Vector2(36, 30), Vector2(22, 35)], cor)
			poli([Vector2(36, 24), Vector2(44, 15), Vector2(44, 33)], escuro)
			disco(15, 22, 3, Color.WHITE)
			px(15, 22, Color.BLACK)
			curva(Vector2(22, 15), Vector2(26, 24), Vector2(22, 33), 2,
				claro)
			tri(24, 14, 30, 8, 32, 16, acento)
		"Fruta":
			disco(19, 29, 10, cor)
			disco(29, 29, 10, cor.darkened(0.06))
			linha(24, 21, 27, 12, 3, MADEIRA)
			elipse(32, 13, 6, 4, Color(0.35, 0.7, 0.3))
			brilho_ponto(17, 24, 3)
		"Pastel":
			poli([Vector2(9, 34), Vector2(12, 20), Vector2(24, 13),
				Vector2(36, 20), Vector2(39, 34)], Color(0.92, 0.72, 0.42))
			for i in 6:
				disco(12 + i * 5, 34, 3, Color(0.82, 0.58, 0.3))
			disco(24, 24, 5, cor)
			brilho_ponto(18, 20, 2)
		_:
			_tigela(acento)
			elipse(24, 27, 13, 5, cor)

func _copo(liquido: Color, altura: int, largura: int) -> void:
	var x0 := 24 - largura / 2
	poli([Vector2(x0, 42 - altura), Vector2(x0 + largura, 42 - altura),
		Vector2(x0 + largura - 3, 42), Vector2(x0 + 3, 42)],
		Color(0.82, 0.9, 0.94))
	poli([Vector2(x0 + 2, 46 - altura), Vector2(x0 + largura - 2, 46 - altura),
		Vector2(x0 + largura - 4, 40), Vector2(x0 + 4, 40)], liquido)
	linha(x0 + 4, 44 - altura, x0 + 6, 39, 2, Color.WHITE)

func _garrafa(liquido: Color, rotulo: Color) -> void:
	ret(21, 6, 6, 12, liquido.darkened(0.25))
	ret(20, 4, 8, 4, COURO_ESC)
	poli([Vector2(21, 16), Vector2(27, 16), Vector2(33, 24),
		Vector2(33, 42), Vector2(15, 42), Vector2(15, 24)], liquido)
	ret(17, 28, 14, 10, rotulo)
	disco(24, 33, 3, acento)
	linha(18, 25, 18, 40, 2, Color.WHITE)

func _bebida() -> void:
	match base:
		"Suco":
			_copo(cor, 30, 22)
			linha(28, 20, 34, 6, 3, acento)  # canudo
			disco(15, 14, 6, cor)  # fatia da fruta
			disco(15, 14, 4, claro)
		"Cha":
			_vapor()
			elipse(22, 30, 13, 9, PAPEL)
			apagar_ret(7, 16, 32, 13)
			elipse(22, 29, 13, 4, cor)
			anel(36, 31, 5, 3, PAPEL.darkened(0.15))  # alca
			elipse(22, 41, 15, 3, acento)  # pires
		"Cafe":
			_vapor()
			ret(12, 22, 22, 18, acento)
			ret(14, 24, 18, 5, Color(0.3, 0.18, 0.1))
			anel(37, 31, 6, 3, acento.darkened(0.2))
			elipse(23, 42, 14, 3, PAPEL.darkened(0.15))
		"Refresco":
			_copo(cor, 34, 20)
			for i in 3:
				ret(17 + (h >> i) % 10, 16 + i * 7, 6, 6,
					Color(0.9, 0.96, 1.0))  # gelo
			linha(29, 18, 35, 5, 3, gema)
			disco(24, 12, 3, claro)
		"Tonico":
			_garrafa(cor, PAPEL)
			faisca(24, 33, gema, 4)
		"Elixir":
			disco(24, 32, 11, cor)
			ret(21, 12, 6, 12, cor.darkened(0.2))
			ret(20, 8, 8, 5, acento)
			brilho_ponto(19, 27, 3)
			faisca(14, 16, acento, 3)
			faisca(35, 20, gema, 3)
		"Caldo":
			_vapor()
			_tigela(COURO_ESC)
			elipse(24, 27, 14, 5, cor)
			disco(19, 26, 3, claro)
			disco(29, 27, 2, Color(0.4, 0.7, 0.3))
		"Garapa":
			_copo(cor, 32, 20)
			linha(33, 40, 40, 8, 4, Color(0.55, 0.75, 0.35))  # cana
			linha(40, 8, 44, 14, 2, Color(0.4, 0.65, 0.3))
		"Licor":
			poli([Vector2(21, 8), Vector2(27, 8), Vector2(29, 20),
				Vector2(35, 30), Vector2(33, 42), Vector2(15, 42),
				Vector2(13, 30), Vector2(19, 20)], cor)
			disco(24, 9, 4, acento)  # tampa esferica
			brilho_ponto(19, 30, 3)
			ret(18, 33, 12, 6, PAPEL)
		"Infusao":
			elipse(24, 30, 14, 11, acento)  # bule
			tri(11, 28, 4, 20, 13, 22, acento.darkened(0.15))  # bico
			anel(38, 29, 6, 3, acento.darkened(0.2))
			disco(24, 18, 5, escuro)
			disco(24, 14, 3, cor)
			_vapor()
		"Hidromel":
			poli([Vector2(13, 16), Vector2(35, 16), Vector2(32, 42),
				Vector2(16, 42)], MADEIRA)  # caneca de madeira
			for i in 4:
				linha(16 + i * 5, 17, 17 + i * 5, 41, 1, COURO_ESC)
			elipse(24, 16, 12, 5, cor)
			disco(17, 13, 5, Color(0.98, 0.94, 0.85))  # espuma
			disco(25, 11, 6, Color(0.98, 0.94, 0.85))
			disco(32, 14, 4, Color(0.98, 0.94, 0.85))
			anel(38, 28, 6, 3, MADEIRA_CLARA)
		"Vinho":
			_garrafa(cor.darkened(0.35), PAPEL)
			disco(24, 33, 3, cor)
		"Cerveja":
			ret(12, 18, 22, 24, cor)
			anel(38, 29, 7, 4, cor.darkened(0.2))
			disco(15, 16, 6, Color(0.98, 0.94, 0.85))
			disco(23, 13, 7, Color(0.98, 0.94, 0.85))
			disco(31, 16, 6, Color(0.98, 0.94, 0.85))
			ret(16, 20, 4, 8, Color(0.98, 0.94, 0.85))
			linha(17, 24, 17, 39, 2, claro)
		"Leite":
			_garrafa(Color(0.96, 0.95, 0.92), acento)
			disco(24, 33, 4, cor)
		_:
			_copo(cor, 30, 22)

func _ferramenta_chave() -> void:
	if tipo == "chave":
		_chave()
		return
	match base:
		"Picareta":
			_cabo(18, 43, 26, 18)
			curva(Vector2(8, 22), Vector2(24, 8), Vector2(41, 18), 5, cor)
			curva(Vector2(10, 20), Vector2(24, 11), Vector2(39, 17), 2, claro)
			ancora = Vector2(25, 16)
		"Pa":
			_cabo(28, 8, 22, 28)
			ret(25, 5, 9, 4, COURO_ESC)
			poli([Vector2(14, 27), Vector2(30, 27), Vector2(28, 40),
				Vector2(22, 44), Vector2(16, 40)], cor)  # lamina da pa
			linha(22, 29, 22, 41, 2, claro)
			ancora = Vector2(22, 34)
		"Enxada":
			_cabo(16, 43, 28, 14)
			poli([Vector2(26, 10), Vector2(42, 12), Vector2(40, 24),
				Vector2(29, 22)], cor)
			linha(40, 14, 39, 22, 2, claro)
			ancora = Vector2(33, 16)
		"Martelo":
			_cabo(17, 43, 27, 22)
			ret(16, 10, 23, 11, cor)
			curva(Vector2(16, 12), Vector2(8, 14), Vector2(9, 22), 4,
				escuro)  # unha de arrancar prego
			ret(34, 10, 5, 11, claro)
			ancora = Vector2(27, 15)
		"Alicate":
			curva(Vector2(18, 42), Vector2(22, 30), Vector2(20, 14), 5,
				escuro)
			curva(Vector2(32, 42), Vector2(28, 30), Vector2(30, 14), 5,
				escuro)
			poli([Vector2(17, 16), Vector2(23, 16), Vector2(22, 6),
				Vector2(19, 6)], cor)  # bicos
			poli([Vector2(27, 16), Vector2(33, 16), Vector2(31, 6),
				Vector2(28, 6)], cor)
			disco(25, 20, 4, acento)  # pino
			ret(15, 36, 7, 7, acento)
			ret(29, 36, 7, 7, acento)
			ancora = Vector2(25, 20)
		"Serra":
			poli([Vector2(14, 16), Vector2(42, 10), Vector2(44, 20),
				Vector2(16, 28)], cor)
			for i in 7:  # dentes
				tri(17 + i * 4, 27 - i / 2, 20 + i * 4, 27 - i / 2,
					18 + i * 4, 32 - i / 2, escuro)
			ret(5, 12, 11, 22, MADEIRA)  # cabo fechado
			apagar_ret(8, 18, 5, 10)
			linha(18, 18, 40, 14, 1, claro)
			ancora = Vector2(26, 19)
		"Tesoura":
			linha(18, 30, 32, 8, 4, cor)
			linha(32, 30, 18, 8, 4, claro)
			disco(25, 20, 3, acento)
			anel(16, 36, 6, 3, escuro)  # argolas
			anel(34, 36, 6, 3, escuro)
			ancora = Vector2(25, 20)
		"Rede":
			for i in 6:
				linha(10 + i * 6, 10, 8 + i * 6, 38, 1, cor)
				linha(8, 12 + i * 5, 40, 10 + i * 5, 1, escuro)
			anel(24, 24, 17, 3, COURO_ESC)
			disco(18, 28, 5, acento)  # peixe preso
			tri(22, 28, 27, 24, 27, 32, acento)
			ancora = Vector2(24, 24)
		"Armadilha":
			elipse(23, 36, 17, 7, escuro)
			curva(Vector2(8, 34), Vector2(23, 18), Vector2(38, 34), 4, cor)
			for i in 7:  # dentes pra dentro
				var x := 12 + i * 4
				var y := 30 - int(sin(float(i) / 6.0 * PI) * 8.0)
				tri(x, y, x + 4, y, x + 2, y + 7, claro)
			disco(23, 36, 5, acento)  # prato central
			linha(36, 38, 44, 43, 2, escuro)
			ancora = Vector2(24, 33)
		"Lamparina":
			ret(16, 14, 16, 24, Color(0.85, 0.9, 0.9))
			poli([Vector2(24, 30), Vector2(28, 24), Vector2(27, 18),
				Vector2(24, 14), Vector2(21, 18), Vector2(20, 24)], cor)
			disco(24, 26, 3, Color(1.0, 0.85, 0.4))  # chama
			ret_o(15, 13, 18, 26, escuro, 3)
			anel(24, 9, 5, 2, escuro)
			ret(14, 39, 20, 4, escuro)
			ancora = Vector2(24, 26)
		"Balde":
			poli([Vector2(13, 18), Vector2(35, 18), Vector2(32, 42),
				Vector2(16, 42)], cor)
			elipse(24, 18, 11, 4, acento)  # agua
			curva(Vector2(14, 18), Vector2(24, 4), Vector2(34, 18), 2,
				escuro)  # alca
			linha(14, 27, 34, 27, 2, escuro)
			linha(15, 35, 33, 35, 2, escuro)
			ancora = Vector2(24, 31)
		"Faca":
			poli([Vector2(16, 32), Vector2(34, 10), Vector2(40, 8),
				Vector2(38, 16), Vector2(24, 34)], cor)
			linha(20, 31, 36, 13, 1, claro)
			_cabo(17, 33, 10, 41)
			ancora = Vector2(27, 22)
		"Machado Lenheiro":
			_cabo(15, 43, 27, 16)
			poli([Vector2(26, 10), Vector2(41, 14), Vector2(41, 26),
				Vector2(27, 25)], cor)
			linha(40, 15, 40, 25, 2, claro)
			elipse(14, 42, 9, 4, MADEIRA_CLARA)  # tronco cortado
			anel(14, 42, 5, 1, MADEIRA)
			ancora = Vector2(32, 18)
		"Vara Longa":
			curva(Vector2(10, 42), Vector2(24, 20), Vector2(40, 7), 3,
				MADEIRA_CLARA)
			linha(40, 7, 40, 28, 1, PAPEL)  # linha
			disco(40, 30, 3, acento)  # boia
			poli([Vector2(34, 36), Vector2(42, 33), Vector2(42, 39)], cor)
			disco(36, 36, 2, Color.WHITE)  # peixe fisgado
			ancora = Vector2(24, 24)
		"Corda Grossa":
			anel(24, 26, 15, 6, cor)
			anel(24, 26, 9, 5, escuro)
			anel(24, 26, 4, 3, claro)
			curva(Vector2(36, 34), Vector2(43, 38), Vector2(41, 44), 4, cor)
			ancora = Vector2(24, 26)
		"Foice Curta":
			_cabo(16, 42, 22, 28)
			curva(Vector2(22, 28), Vector2(34, 16), Vector2(40, 28), 5, cor)
			curva(Vector2(23, 27), Vector2(33, 19), Vector2(38, 27), 2,
				claro)
			ancora = Vector2(28, 24)
		_:
			_cabo(18, 43, 26, 18)
			ret(14, 8, 22, 10, cor)
			ancora = Vector2(25, 13)

func _chave_unica(cx: int, cy: int, comp: int, c: Color, forma: int) -> void:
	match forma:
		0:  # argola redonda
			anel(cx, cy, 8, 4, c)
		1:  # trevo
			disco(cx - 4, cy - 3, 5, c)
			disco(cx + 4, cy - 3, 5, c)
			disco(cx, cy + 4, 5, c)
			apagar_disco(cx, cy, 3)
		2:  # coracao
			disco(cx - 4, cy - 2, 5, c)
			disco(cx + 4, cy - 2, 5, c)
			poli([Vector2(cx - 8, cy), Vector2(cx + 8, cy),
				Vector2(cx, cy + 10)], c)
			apagar_disco(cx, cy + 1, 3)
		_:  # losango
			losango(cx, cy, 8, 9, c)
			losango(cx, cy, 4, 5, Color(0, 0, 0, 0))
	linha(cx + 5, cy + 5, cx + 5 + comp, cy + 5 + comp, 5, c)
	linha(cx + 6, cy + 4, cx + 5 + comp, cy + 4 + comp, 2,
		c.lightened(0.3))
	# dentes variaveis pelo hash
	var dentes := 2 + h % 3
	for i in dentes:
		var t := 0.55 + float(i) * 0.18
		var x := int(cx + 5 + comp * t)
		var y := int(cy + 5 + comp * t)
		ret(x, y, 4, 6 - i, c)

func _chave() -> void:
	var forma := (h >> 6) % 4
	match base:
		"Chave Grande":
			_chave_unica(15, 14, 22, cor, forma)
			disco(15, 14, 3, gema)
		"Chave Pequena":
			_chave_unica(17, 17, 13, cor, forma)
		"Chave Dupla":
			anel(24, 12, 7, 3, escuro)  # argola do chaveiro
			_chave_unica(15, 22, 14, cor, forma)
			_chave_unica(30, 20, 12, acento, (forma + 1) % 4)
		"Chave Mestra":
			_chave_unica(14, 13, 23, cor, 3)
			faisca(14, 13, gema, 4)
			disco(38, 36, 3, gema)
		"Chave Antiga":
			_chave_unica(15, 14, 20, cor.darkened(0.25), 0)
			for i in 6:  # ferrugem
				disco(14 + (h >> i) % 22, 12 + (h2 >> i) % 22, 2,
					Color(0.55, 0.32, 0.18))
		"Chave Nova":
			_chave_unica(15, 14, 21, claro, forma)
			faisca(38, 10, Color.WHITE, 3)
		"Chave Longa":
			_chave_unica(12, 11, 26, cor, forma)
		"Chave Curta":
			_chave_unica(18, 18, 11, cor, forma)
		"Chave Redonda":
			_chave_unica(15, 14, 20, cor, 0)
			anel(15, 14, 4, 2, acento)
		_:
			_chave_unica(15, 14, 20, cor, forma)
	ancora = Vector2(15, 14)
	com_emblema = false

func _quest_decor() -> void:
	if tipo == "decoracao":
		_decor()
		return
	match base:
		"Fragmento":
			poli([Vector2(26, 6), Vector2(36, 20), Vector2(30, 42),
				Vector2(16, 36), Vector2(15, 16)], cor)
			linha(26, 9, 27, 38, 2, claro)
			linha(17, 18, 34, 22, 1, escuro)
			faisca(36, 10, acento, 3)
			ancora = Vector2(25, 24)
		"Reliquia":
			ret(14, 20, 20, 20, escuro)  # caixinha
			poli([Vector2(12, 20), Vector2(24, 10), Vector2(36, 20)], cor)
			disco(24, 29, 6, acento)
			losango(24, 29, 3, 4, gema)
			ancora = Vector2(24, 29)
		"Amuleto":
			curva(Vector2(12, 8), Vector2(24, 26), Vector2(36, 8), 2,
				escuro)  # cordao
			disco(24, 30, 11, cor)
			anel(24, 30, 11, 3, escuro)
			ancora = Vector2(24, 30)
		"Selo":
			disco(24, 26, 14, cor)  # lacre
			anel(24, 26, 10, 2, escuro)
			ancora = Vector2(24, 26)
			poli([Vector2(18, 12), Vector2(30, 12), Vector2(27, 20),
				Vector2(21, 20)], acento)
		"Estandarte":
			linha(14, 44, 14, 6, 4, MADEIRA)
			ret(14, 8, 24, 20, cor)
			tri(14, 28, 38, 28, 26, 36, cor.darkened(0.1))
			ancora = Vector2(26, 18)
			disco(14, 5, 3, acento)
		"Coroa Partida":
			poli([Vector2(9, 36), Vector2(9, 18), Vector2(16, 27),
				Vector2(21, 15), Vector2(23, 28), Vector2(27, 20),
				Vector2(31, 28), Vector2(38, 17), Vector2(38, 36)], cor)
			linha(24, 14, 22, 36, 3, Color(0.12, 0.1, 0.1))  # rachadura
			ret(9, 32, 29, 5, escuro)
			disco(15, 29, 3, gema)
			ancora = Vector2(32, 27)
		"Totem":
			ret(18, 8, 12, 34, MADEIRA)
			ret(15, 6, 18, 10, cor)
			disco(20, 11, 2, Color.WHITE)
			disco(28, 11, 2, Color.WHITE)
			ret(16, 18, 16, 9, acento)
			tri(24, 19, 28, 25, 20, 25, escuro)
			ret(17, 29, 14, 9, escuro)
			disco(24, 33, 3, gema)
			poli([Vector2(15, 8), Vector2(8, 3), Vector2(12, 12)], cor)
			poli([Vector2(33, 8), Vector2(40, 3), Vector2(36, 12)], cor)
			ancora = Vector2(24, 33)
			com_emblema = false
		"Idolo":
			disco(24, 14, 8, cor)  # cabeca
			disco(21, 13, 2, gema)
			disco(27, 13, 2, gema)
			poli([Vector2(16, 22), Vector2(32, 22), Vector2(35, 40),
				Vector2(13, 40)], escuro)
			ret(11, 40, 26, 4, cor)
			ancora = Vector2(24, 30)
		"Pedra Angular":
			poli([Vector2(12, 16), Vector2(32, 10), Vector2(38, 20),
				Vector2(38, 40), Vector2(12, 40)], cor)
			poli([Vector2(12, 16), Vector2(32, 10), Vector2(38, 20),
				Vector2(18, 24)], claro)
			ancora = Vector2(25, 31)
		"Medalhao":
			curva(Vector2(11, 7), Vector2(24, 24), Vector2(37, 7), 2,
				acento)
			elipse(24, 32, 10, 12, cor)
			elipse(24, 32, 7, 9, escuro)
			ancora = Vector2(24, 32)
		"Urna":
			poli([Vector2(19, 16), Vector2(29, 16), Vector2(35, 26),
				Vector2(32, 42), Vector2(16, 42), Vector2(13, 26)], cor)
			ret(19, 11, 10, 6, escuro)
			disco(24, 9, 4, acento)  # tampa
			elipse(24, 16, 6, 3, claro)
			curva(Vector2(15, 24), Vector2(24, 28), Vector2(33, 24), 2,
				acento)
			ancora = Vector2(24, 32)
		"Chifre Cerimonial":
			curva(Vector2(8, 30), Vector2(20, 42), Vector2(37, 24), 9, cor)
			curva(Vector2(10, 29), Vector2(21, 39), Vector2(35, 25), 4, claro)
			elipse(39, 21, 6, 8, escuro)
			elipse(39, 21, 3, 5, claro)
			for i in 3:
				disco(15 + i * 8, 34 - i * 2, 3, acento)
			ancora = Vector2(22, 34)
		"Espelho Antigo":
			elipse(24, 21, 12, 15, escuro)
			elipse(24, 21, 9, 12, Color(0.75, 0.85, 0.9))
			linha(19, 30, 28, 13, 3, Color.WHITE)
			ret(21, 35, 6, 8, cor)
			disco(24, 43, 3, acento)
			ancora = Vector2(24, 21)
			com_emblema = false
		"Mapa Rasgado":
			poli([Vector2(10, 12), Vector2(28, 9), Vector2(38, 16),
				Vector2(34, 28), Vector2(39, 38), Vector2(22, 41),
				Vector2(11, 36), Vector2(15, 24)], PAPEL)
			curva(Vector2(14, 32), Vector2(22, 22), Vector2(32, 26), 2,
				Color(0.7, 0.3, 0.25))
			faisca(32, 20, Color(0.8, 0.25, 0.2), 4)  # X do tesouro
			disco(17, 17, 3, acento)
			ancora = Vector2(24, 30)
			com_emblema = false
		_:
			losango(24, 24, 13, 16, cor)
			ancora = Vector2(24, 24)

func _decor() -> void:
	match base:
		"Tapete":
			poli([Vector2(14, 14), Vector2(34, 14), Vector2(42, 38),
				Vector2(6, 38)], cor)
			poli([Vector2(17, 18), Vector2(31, 18), Vector2(37, 35),
				Vector2(11, 35)], acento)
			losango(24, 27, 7, 5, gema)
			ancora = Vector2(24, 27)
			com_emblema = false
		"Mesa":
			ret(8, 20, 32, 5, MADEIRA_CLARA)
			ret(11, 25, 4, 16, MADEIRA)
			ret(33, 25, 4, 16, MADEIRA)
			elipse(24, 17, 8, 4, cor)  # objeto sobre a mesa
			disco(24, 13, 4, acento)
			ancora = Vector2(24, 30)
			com_emblema = false
		"Cadeira":
			ret(15, 8, 5, 20, MADEIRA)
			ret(15, 8, 18, 5, cor)
			ret(15, 16, 18, 4, escuro)
			ret(13, 27, 22, 5, cor)
			ret(15, 32, 4, 11, MADEIRA)
			ret(29, 32, 4, 11, MADEIRA)
			ancora = Vector2(24, 22)
			com_emblema = false
		"Estante", "Prateleira":
			ret_o(10, 7, 28, 36, MADEIRA, 4)
			ret(10, 19, 28, 3, MADEIRA)
			ret(10, 31, 28, 3, MADEIRA)
			var rng := RandomNumberGenerator.new()
			rng.seed = h
			for prateleira in 3:
				var x := 14
				while x < 32:
					var w := rng.randi_range(3, 5)
					var c := Color.from_hsv(rng.randf(), 0.55, 0.8)
					if base == "Prateleira" and rng.randf() < 0.4:
						disco(x + 2, 15 + prateleira * 12, 4, c)
					else:
						ret(x, 10 + prateleira * 12, w, 9, c)
					x += w + 1
			ancora = Vector2(24, 24)
			com_emblema = false
		"Quadro":
			ret(9, 9, 30, 30, escuro)
			ret(13, 13, 22, 22, Color(0.65, 0.8, 0.9))
			disco(29, 19, 4, Color(1.0, 0.85, 0.4))  # sol
			poli([Vector2(13, 35), Vector2(21, 24), Vector2(27, 35)], cor)
			poli([Vector2(22, 35), Vector2(30, 26), Vector2(35, 35)],
				acento)
			ancora = Vector2(24, 24)
			com_emblema = false
		"Vaso":
			poli([Vector2(19, 20), Vector2(29, 20), Vector2(33, 32),
				Vector2(29, 42), Vector2(19, 42), Vector2(15, 32)], cor)
			elipse(24, 20, 6, 3, escuro)
			for i in 3:
				var x := 17 + i * 7
				curva(Vector2(24, 20), Vector2(x, 14), Vector2(x, 8), 2,
					Color(0.35, 0.65, 0.3))
				disco(x, 8, 4, acento if i != 1 else gema)
			ancora = Vector2(24, 32)
		"Estatua":
			disco(24, 12, 6, cor)
			poli([Vector2(18, 19), Vector2(30, 19), Vector2(33, 36),
				Vector2(15, 36)], escuro)
			linha(19, 22, 10, 30, 4, cor)
			linha(29, 22, 38, 14, 4, cor)
			ret(13, 36, 22, 6, cor)
			ancora = Vector2(24, 27)
		"Bau":
			ret(10, 22, 28, 19, MADEIRA)
			poli([Vector2(10, 22), Vector2(14, 13), Vector2(34, 13),
				Vector2(38, 22)], MADEIRA_CLARA)
			ret(21, 13, 6, 28, cor)
			disco(24, 27, 4, acento)
			px(24, 28, Color.BLACK)
			ancora = Vector2(24, 34)
			com_emblema = false
		"Cama":
			ret(7, 18, 5, 24, MADEIRA)
			ret(36, 26, 5, 16, MADEIRA)
			ret(7, 32, 34, 8, cor)  # colchao/coberta
			ret(10, 26, 13, 7, PAPEL)  # travesseiro
			ret(22, 30, 19, 10, acento)
			ancora = Vector2(28, 35)
			com_emblema = false
		"Almofada":
			poli([Vector2(12, 14), Vector2(36, 14), Vector2(40, 24),
				Vector2(36, 36), Vector2(12, 36), Vector2(8, 24)], cor)
			anel(24, 25, 9, 2, acento)
			disco(24, 25, 3, gema)
			ancora = Vector2(24, 25)
			com_emblema = false
		"Cortina":
			linha(5, 8, 43, 8, 3, escuro)
			disco(5, 8, 3, acento)
			disco(43, 8, 3, acento)
			for i in 6:
				var x := 9 + i * 6
				curva(Vector2(x, 10), Vector2(x + 3, 26), Vector2(x, 42),
					5, cor if i % 2 == 0 else escuro)
			disco(11, 28, 3, acento)  # amarras
			disco(37, 28, 3, acento)
			ancora = Vector2(24, 20)
			com_emblema = false
		"Espelho":
			elipse(24, 22, 13, 16, cor)
			elipse(24, 22, 10, 13, Color(0.78, 0.88, 0.94))
			linha(18, 31, 29, 13, 3, Color.WHITE)
			for i in 6:
				var ang := TAU * float(i) / 6.0
				disco(int(24.0 + cos(ang) * 13.0),
					int(22.0 + sin(ang) * 16.0), 2, acento)
			ancora = Vector2(24, 22)
			com_emblema = false
		"Relogio":
			disco(24, 24, 16, escuro)
			disco(24, 24, 13, PAPEL)
			for i in 12:
				var ang := TAU * float(i) / 12.0
				px(int(24.0 + cos(ang) * 11.0), int(24.0 + sin(ang) * 11.0),
					escuro)
			var ang_h := float(h % 12) / 12.0 * TAU
			var ang_m := float(h2 % 60) / 60.0 * TAU
			linha(24, 24, int(24.0 + sin(ang_h) * 7.0),
				int(24.0 - cos(ang_h) * 7.0), 3, Color.BLACK)
			linha(24, 24, int(24.0 + sin(ang_m) * 10.0),
				int(24.0 - cos(ang_m) * 10.0), 2, acento)
			disco(24, 24, 2, gema)
			ancora = Vector2(24, 24)
			com_emblema = false
		"Trofeu":
			poli([Vector2(15, 10), Vector2(33, 10), Vector2(31, 26),
				Vector2(24, 30), Vector2(17, 26)], cor)
			curva(Vector2(15, 13), Vector2(7, 18), Vector2(16, 25), 3, escuro)
			curva(Vector2(33, 13), Vector2(41, 18), Vector2(32, 25), 3, escuro)
			ret(22, 30, 4, 7, escuro)
			ret(15, 37, 18, 5, MADEIRA)
			ancora = Vector2(24, 18)
		"Banco":
			ret(9, 24, 30, 6, cor)
			ret(12, 30, 4, 12, MADEIRA)
			ret(32, 30, 4, 12, MADEIRA)
			ret(12, 36, 24, 3, escuro)
			disco(24, 20, 5, acento)
			ancora = Vector2(24, 27)
			com_emblema = false
		_:
			ret(12, 16, 24, 24, cor)
			ancora = Vector2(24, 28)

func _addon_imbuement_livro() -> void:
	if tipo == "livro":
		_livro_comum()
		return
	if tipo == "papel":
		_papel()
		return
	if tipo == "imbuement":
		_imbuement()
		return
	# addon cosmetico
	match base:
		"Capa", "Capa Curta", "Capa Longa":
			var fundo := 34
			if base == "Capa Longa":
				fundo = 44
			elif base == "Capa Curta":
				fundo = 28
			poli([Vector2(14, 10), Vector2(34, 10), Vector2(39, fundo),
				Vector2(31, fundo - 4), Vector2(24, fundo),
				Vector2(17, fundo - 4), Vector2(9, fundo)], cor)
			linha(15, 12, 33, 12, 3, escuro)
			curva(Vector2(20, 12), Vector2(17, 24), Vector2(19, fundo - 5),
				2, claro)
			disco(24, 11, 3, gema)
			ancora = Vector2(24, 22)
		"Cachecol":
			anel(24, 18, 12, 6, cor)
			poli([Vector2(28, 24), Vector2(36, 24), Vector2(35, 42),
				Vector2(28, 42)], escuro)
			for i in 3:
				ret(28, 30 + i * 5, 8, 2, acento)
			for i in 4:
				linha(29 + i * 2, 42, 29 + i * 2, 45, 1, claro)
			ancora = Vector2(24, 18)
		"Oculos":
			anel(16, 24, 8, 3, escuro)
			anel(32, 24, 8, 3, escuro)
			disco(16, 24, 6, cor.lightened(0.35))
			disco(32, 24, 6, cor.lightened(0.35))
			linha(23, 22, 25, 22, 3, escuro)
			linha(8, 22, 4, 18, 2, escuro)
			linha(40, 22, 44, 18, 2, escuro)
			brilho_ponto(14, 21, 2)
			brilho_ponto(30, 21, 2)
			ancora = Vector2(24, 24)
			com_emblema = false
		"Ombreira":
			disco(24, 24, 15, cor)
			apagar_ret(7, 28, 34, 14)
			anel(24, 26, 12, 3, escuro)
			for i in 5:
				tri(12 + i * 6, 16, 16 + i * 6, 16, 14 + i * 6, 7, acento)
			ancora = Vector2(24, 21)
		"Aura":
			disco(24, 24, 9, cor.lightened(0.25))
			anel(24, 24, 13, 2, cor)
			anel(24, 24, 17, 2, escuro)
			faisca(24, 24, acento, 6)
			for i in 6:
				var ang := TAU * float(i) / 6.0 + float(h % 10) * 0.1
				faisca(int(24.0 + cos(ang) * 17.0),
					int(24.0 + sin(ang) * 17.0), gema, 2)
			ancora = Vector2(24, 24)
			com_emblema = false
		"Mascara Festiva":
			poli([Vector2(8, 20), Vector2(24, 13), Vector2(40, 20),
				Vector2(36, 30), Vector2(27, 27), Vector2(24, 32),
				Vector2(21, 27), Vector2(12, 30)], cor)
			elipse(17, 22, 4, 3, Color(0.1, 0.08, 0.1))
			elipse(31, 22, 4, 3, Color(0.1, 0.08, 0.1))
			for i in 5:
				disco(12 + i * 6, 16, 2, acento if i % 2 == 0 else gema)
			curva(Vector2(38, 14), Vector2(42, 6), Vector2(38, 4), 3,
				acento)
			ancora = Vector2(24, 18)
			com_emblema = false
		"Chapeu Festivo":
			tri(24, 5, 36, 36, 12, 36, cor)
			for i in 4:
				linha(19 - i, 14 + i * 6, 29 + i, 14 + i * 6, 3,
					acento if i % 2 == 0 else claro)
			disco(24, 6, 5, gema)
			elipse(24, 37, 14, 4, escuro)
			ancora = Vector2(24, 24)
			com_emblema = false
		"Luvas Festivas":
			for par in 2:
				var x := 12 + par * 18
				var c := cor if par == 1 else escuro
				ret(x, 22, 12, 16, c)
				for dedo in 4:
					ret(x + dedo * 3, 9 + (dedo % 2) * 3, 3, 15, c)
				if par == 0:
					poli([Vector2(x + 12, 26), Vector2(x + 17, 30),
						Vector2(x + 12, 34)], c)  # polegar
				else:
					poli([Vector2(x, 26), Vector2(x - 5, 30),
						Vector2(x, 34)], c)
				ret(x - 1, 36, 14, 5, acento)
			ancora = Vector2(30, 28)
		"Coroa Floral":
			curva(Vector2(9, 30), Vector2(24, 12), Vector2(39, 30), 4,
				Color(0.35, 0.65, 0.3))
			for i in 7:
				var t := float(i) / 6.0
				var x := int(lerpf(11.0, 37.0, t))
				var y := int(28.0 - sin(t * PI) * 13.0)
				disco(x, y, 4, cor if i % 2 == 0 else acento)
				disco(x, y, 2, Color(1.0, 0.9, 0.5))
			ancora = Vector2(24, 16)
			com_emblema = false
		"Asa Cosmetica":
			poli([Vector2(23, 24), Vector2(8, 8), Vector2(10, 20),
				Vector2(5, 22), Vector2(13, 30), Vector2(9, 36),
				Vector2(23, 34)], cor)
			poli([Vector2(25, 24), Vector2(40, 8), Vector2(38, 20),
				Vector2(43, 22), Vector2(35, 30), Vector2(39, 36),
				Vector2(25, 34)], cor.darkened(0.08))
			disco(24, 27, 5, acento)
			ancora = Vector2(24, 27)
		"Rabo Cosmetico":
			curva(Vector2(14, 10), Vector2(38, 16), Vector2(34, 38), 9, cor)
			curva(Vector2(16, 12), Vector2(35, 18), Vector2(32, 35), 4, claro)
			tri(28, 34, 40, 34, 34, 45, escuro)
			anel(15, 11, 5, 3, acento)
			ancora = Vector2(28, 24)
		"Chifre Decorativo":
			curva(Vector2(10, 30), Vector2(24, 16), Vector2(38, 30), 4,
				escuro)  # tiara
			curva(Vector2(14, 24), Vector2(10, 12), Vector2(16, 5), 6, cor)
			curva(Vector2(34, 24), Vector2(38, 12), Vector2(32, 5), 6, cor)
			disco(24, 19, 3, gema)
			ancora = Vector2(24, 19)
			com_emblema = false
		_:
			anel(24, 24, 14, 6, cor)
			ancora = Vector2(24, 24)

func _imbuement() -> void:
	match base:
		"Imbuicao":
			disco(24, 24, 13, cor)
			curva(Vector2(15, 28), Vector2(24, 16), Vector2(33, 28), 3,
				acento)
			curva(Vector2(15, 20), Vector2(24, 32), Vector2(33, 20), 3,
				claro)
			anel(24, 24, 16, 2, escuro)
			ancora = Vector2(24, 24)
		"Essencia":
			disco(24, 31, 11, Color(0.85, 0.92, 0.95))
			disco(24, 33, 9, cor)
			ret(21, 12, 6, 11, Color(0.85, 0.92, 0.95))
			ret(20, 8, 8, 5, acento)
			faisca(24, 31, gema, 4)
			ancora = Vector2(24, 31)
			com_emblema = false
		"Runa":
			poli([Vector2(15, 10), Vector2(33, 8), Vector2(36, 38),
				Vector2(13, 40)], Color(0.5, 0.48, 0.46))
			# glifo runico desenhado pelo hash
			linha(24, 15, 24, 33, 3, cor)
			var bracos := 2 + h % 3
			for i in bracos:
				var y := 17 + i * 6
				var dir := 1 if ((h >> i) & 1) == 1 else -1
				linha(24, y, 24 + dir * 7, y + 5, 3, cor)
			ancora = Vector2(24, 24)
			com_emblema = false
		"Cristal Arcano":
			poli([Vector2(24, 4), Vector2(32, 20), Vector2(28, 42),
				Vector2(20, 42), Vector2(16, 20)], cor)
			anel(24, 23, 15, 2, acento)
			linha(24, 7, 24, 40, 2, Color.WHITE)
			faisca(36, 12, gema, 3)
			ancora = Vector2(24, 23)
			com_emblema = false
		"Oleo Arcano":
			_garrafa(cor, PAPEL)
			poli([Vector2(24, 27), Vector2(28, 34), Vector2(24, 38),
				Vector2(20, 34)], acento)  # gota no rotulo
			ancora = Vector2(24, 33)
			com_emblema = false
		"Po Arcano":
			poli([Vector2(17, 24), Vector2(31, 24), Vector2(37, 34),
				Vector2(34, 43), Vector2(14, 43), Vector2(11, 34)],
				COURO_ESC)  # saquinho
			ret(16, 21, 16, 5, acento)  # amarra
			elipse(24, 20, 9, 4, cor)  # po brilhante
			for i in 6:
				faisca(15 + (h >> i) % 18, 16 + (h2 >> i) % 10, gema, 2)
			linha(17, 33, 31, 33, 2, acento)
			ancora = Vector2(24, 37)
			com_emblema = false
		"Fragmento Poderoso":
			poli([Vector2(27, 3), Vector2(38, 18), Vector2(32, 43),
				Vector2(15, 38), Vector2(14, 15)], cor)
			linha(27, 6, 28, 40, 2, Color.WHITE)
			anel(24, 23, 17, 2, acento)
			faisca(10, 12, gema, 3)
			faisca(39, 34, acento, 3)
			ancora = Vector2(25, 23)
		"Selo Forjado":
			disco(24, 24, 15, escuro)
			anel(24, 24, 15, 3, cor)
			anel(24, 24, 9, 2, acento)
			ancora = Vector2(24, 24)
		"Gema Arcana":
			poli([Vector2(13, 15), Vector2(35, 15), Vector2(41, 26),
				Vector2(24, 43), Vector2(7, 26)], cor)
			poli([Vector2(13, 15), Vector2(35, 15), Vector2(30, 26),
				Vector2(18, 26)], claro)
			anel(24, 24, 17, 1, acento)
			brilho_ponto(18, 20, 2)
			ancora = Vector2(24, 24)
			com_emblema = false
		"Nucleo Arcano":
			disco(24, 24, 10, cor)
			disco(24, 24, 5, Color.WHITE)
			anel(24, 24, 15, 2, acento)
			for i in 12:
				var ang := TAU * float(i) / 12.0
				px(int(24.0 + cos(ang) * 18.0), int(24.0 + sin(ang) * 7.0),
					escuro)
			disco(40, 20, 3, gema)
			ancora = Vector2(24, 24)
			com_emblema = false
		_:
			disco(24, 24, 13, cor)
			ancora = Vector2(24, 24)

func _livro_comum() -> void:
	var larg := 26
	var alt := 34
	match base:
		"Tratado":
			larg = 30
			alt = 33
		"Diario":
			larg = 23
			alt = 30
		"Atlas":
			larg = 32
			alt = 30
	var x0 := 24 - larg / 2
	var y0 := 24 - alt / 2
	ret(x0 + 3, y0 + 2, larg, alt, PAPEL)
	ret(x0, y0, larg, alt, cor)
	ret(x0, y0, 6, alt, escuro)
	match base:
		"Cronica":
			for i in 4:
				ret(x0 + 10, y0 + 7 + i * 6, larg - 15, 2, acento)
			disco(x0 + larg - 7, y0 + 8, 3, gema)
		"Diario":
			ret(x0 + larg - 5, y0 + alt / 2 - 4, 6, 8, acento)  # fecho
			disco(x0 + larg - 2, y0 + alt / 2, 2, Color.BLACK)
			linha(24, y0 + 6, 24, y0 + alt - 6, 2, claro)
		"Romance":
			disco(20, 21, 6, Color(0.85, 0.3, 0.4))
			disco(28, 21, 6, Color(0.85, 0.3, 0.4))
			poli([Vector2(14, 24), Vector2(34, 24), Vector2(24, 38)],
				Color(0.85, 0.3, 0.4))
		"Bestiario":
			disco(24, 27, 6, acento)  # pata
			for i in 4:
				disco(16 + i * 5, 18 - (i % 2) * 2, 3, acento)
		"Atlas":
			disco(24, 24, 10, Color(0.4, 0.65, 0.85))  # globo
			elipse(21, 21, 5, 4, Color(0.4, 0.75, 0.4))
			elipse(28, 28, 4, 3, Color(0.4, 0.75, 0.4))
			anel(24, 24, 10, 1, escuro)
		"Tratado":
			ret_o(x0 + 4, y0 + 4, larg - 8, alt - 8, acento, 2)
			losango(24, 24, 6, 8, gema)
		_:
			losango(24, 23, 6, 8, acento)
			disco(24, 23, 3, gema)
	ancora = Vector2(24, 36)
	com_emblema = false

func _papel() -> void:
	com_emblema = false
	match base:
		"Pergaminho":
			ret(14, 12, 20, 26, PAPEL)
			elipse(24, 12, 11, 4, PAPEL.darkened(0.12))
			elipse(24, 38, 11, 4, PAPEL.darkened(0.2))
			for i in 4:
				ret(18, 18 + i * 5, 12 - (h >> i) % 5, 2,
					Color(0.45, 0.38, 0.3))
			ret(14, 24, 20, 3, cor)  # fita
			disco(24, 25, 3, acento)
		"Carta":
			ret(9, 15, 30, 20, PAPEL)
			poli([Vector2(9, 15), Vector2(39, 15), Vector2(24, 28)],
				PAPEL.darkened(0.12))
			disco(24, 27, 4, cor)  # lacre
			ret(32, 17, 5, 6, acento)  # selo postal
		"Mapa":
			ret(9, 13, 30, 24, PAPEL)
			linha(19, 13, 19, 37, 1, PAPEL.darkened(0.25))
			linha(29, 13, 29, 37, 1, PAPEL.darkened(0.25))
			curva(Vector2(12, 32), Vector2(20, 20), Vector2(33, 24), 2,
				Color(0.7, 0.3, 0.25))
			faisca(33, 20, Color(0.8, 0.25, 0.2), 4)
			disco(15, 19, 3, Color(0.4, 0.65, 0.85))
			elipse(27, 31, 5, 3, Color(0.45, 0.7, 0.4))
		"Receita":
			ret(13, 9, 22, 32, PAPEL)
			disco(24, 15, 4, cor)
			for i in 5:
				px(17, 22 + i * 4, acento)
				ret(20, 21 + i * 4, 11 - (h >> i) % 4, 2,
					Color(0.45, 0.38, 0.3))
		"Bilhete":
			ret(14, 16, 20, 17, PAPEL)
			for i in 3:
				ret(17, 20 + i * 4, 14 - (h >> i) % 6, 2,
					Color(0.45, 0.38, 0.3))
			disco(31, 19, 2, cor)
		"Pagina":
			poli([Vector2(14, 8), Vector2(32, 8), Vector2(36, 14),
				Vector2(36, 41), Vector2(14, 41)], PAPEL)
			poli([Vector2(32, 8), Vector2(36, 14), Vector2(32, 14)],
				PAPEL.darkened(0.2))
			for i in 6:
				ret(18, 16 + i * 4, 14 - (h >> i) % 5, 2,
					Color(0.45, 0.38, 0.3))
			disco(18, 13, 2, cor)
		"Folha":
			poli([Vector2(14, 10), Vector2(33, 10), Vector2(35, 40),
				Vector2(13, 40)], PAPEL)
			curva(Vector2(24, 36), Vector2(20, 24), Vector2(28, 14), 3,
				cor)  # folha desenhada
			elipse(25, 22, 7, 10, cor.lightened(0.2))
			linha(24, 34, 26, 15, 1, escuro)
		_:
			ret(13, 10, 22, 30, PAPEL)
			for i in 5:
				ret(17, 16 + i * 5, 14, 2, cor)

func _fixo(id: String) -> void:
	match base:
		"Moeda":
			com_emblema = false
			disco(19, 31, 11, Color(0.85, 0.65, 0.2))
			disco(29, 33, 10, Color(0.92, 0.72, 0.25))
			disco(24, 20, 12, Color(0.98, 0.8, 0.3))
			anel(24, 20, 9, 2, Color(0.8, 0.58, 0.15))
			losango(24, 20, 4, 5, Color(0.85, 0.62, 0.18))
			brilho_ponto(19, 15, 2)
		"PocaoVida", "PocaoVidaGrande", "PocaoMana", "PocaoManaGrande":
			com_emblema = false
			var grande := base.ends_with("Grande")
			var liquido := Color(0.85, 0.22, 0.25) \
				if "Vida" in base else Color(0.25, 0.45, 0.9)
			var r := 13 if grande else 10
			disco(24, 44 - r, r, Color(0.85, 0.92, 0.95))
			disco(24, 45 - r, r - 2, liquido)
			ret(21, 44 - r * 2 - 2, 6, 10, Color(0.85, 0.92, 0.95))
			ret(20, 40 - r * 2 - 2, 8, 5, COURO_ESC)
			brilho_ponto(19, 38 - r, 3)
			disco(28, 40 - r / 2, 2, liquido.lightened(0.4))
			faisca(24, 44 - r, Color.WHITE, 3)
		"Flecha":
			com_emblema = false
			for i in 3:
				var y := 16 + i * 8
				linha(9, y + 6, 34, y - 4, 3, MADEIRA_CLARA)
				tri(34, y - 8, 43, y - 4, 34, y, cor)
				poli([Vector2(10, y + 5), Vector2(5, y), Vector2(12, y + 2),
					Vector2(7, y + 9)], acento if i != 1 else gema)
		"Sacola":
			com_emblema = false
			poli([Vector2(16, 18), Vector2(32, 18), Vector2(36, 42),
				Vector2(12, 42)], cor)
			curva(Vector2(18, 18), Vector2(24, 8), Vector2(30, 18), 3,
				escuro)
			ret(15, 24, 18, 4, escuro)
			disco(24, 33, 4, acento)
		"Mochila":
			com_emblema = false
			ret(13, 14, 22, 28, cor)
			poli([Vector2(13, 16), Vector2(24, 8), Vector2(35, 16)], escuro)
			ret(17, 27, 14, 12, escuro)
			ret(17, 27, 14, 4, acento)
			linha(17, 14, 17, 42, 3, COURO_ESC)
			linha(31, 14, 31, 42, 3, COURO_ESC)
			disco(24, 33, 3, gema)
		_:
			# tipo conhecido mas base fora do mapa: forma pelo tipo
			match tipo:
				"arma_espada", "arma_machado", "arma_clava", \
						"arma_distancia", "arma_magia":
					_arma()
				"armadura":
					_armadura()
				"escudo", "livro_magia":
					_escudo_livro()
				"loot", "quest":
					_loot()
				"comida", "bebida":
					_comida_bebida()
				"container":
					base = "Sacola"
					_fixo(id)
				"municao":
					base = "Flecha"
					_fixo(id)
				"consumivel":
					base = "PocaoVida"
					_fixo(id)
				"moeda":
					base = "Moeda"
					_fixo(id)
				_:
					# generico com identidade: fragmento da cor do hash
					cor = Color.from_hsv(float(h % 360) / 360.0, 0.55, 0.85)
					claro = cor.lightened(0.35)
					escuro = cor.darkened(0.35)
					poli([Vector2(24, 7), Vector2(36, 20), Vector2(30, 41),
						Vector2(17, 38), Vector2(13, 18)], cor)
					linha(24, 10, 25, 38, 2, claro)
					ancora = Vector2(24, 24)
