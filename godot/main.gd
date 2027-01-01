extends Node3D
## H4 Miragem — Godot 4.3 nativo, 2D top-down pixel-art estilo MMORPG classico.
## © H4YZ1N · @xzfelipezs. Jogo original refeito; nada da CipSoft.
## Mapa original 1024x1024 x 16 andares (mapa1024.gd, procedural deterministico)
## + sistemas refeitos (sistemas1024.gd: 36 monstros/11 hunts/quests/trade/
## loot em corpo/mochila com peso/save) + pixel-art nossa do setor visual
## (assets_pixel/manifest.json). 100% offline. IPA leve (sem pack/PBR).
## Integracao (setor INTEGRACAO+BUILD): ouro/XP/HP/MP/nivel sao do
## sis.jogador (main so le p/ HUD, nunca soma de novo); monstros sao
## autoritativos no sistemas (main so desenha sis.monstros_ativos);
## NPCs vem de sis.npcs_da_cidade() nas 7 cidades; hunts do mapa1024
## povoadas via sis.spawn_monstro() com os ids da hunt do sistemas.
##
## BUG v9.2.0 (chao branco/casas flutuando): o chao era um ArrayMesh 3D SEM
## ARRAY_NORMAL com material PBR lit -> normal invalida no shader estourava
## branco (Metal/GL), agravado por ACES+glow; casas/praca (primitivas, com
## normais) renderizavam. Correcao: render 2D por tiles (CanvasItem), chunks
## 32x32 tiles assados em ImageTexture com filtro nearest — nao ha malha 3D,
## nao ha normal pra quebrar, fundo e cor escura de ceu/subsolo, nunca branco.
##
## assets_pixel/manifest.json:
##   {"tiles": {"<id_bioma>": ["a.png", "b.png"], ...},
##    "sprites": {"jogador": "...", "npc": "...", "npcs": {"<npc_id>": "..."},
##                "monstros": {"<monstro_id>": "..."}, "icones": {...}}}
## Bioma/monstro sem entrada no manifest cai no procedural proprio daqui.

const MapaScript := preload("res://mapa1024.gd")
const SistemasScript := preload("res://sistemas1024.gd")
const SAVE_PATH := "user://h4miragem_godot_save_1024.json"
const CHUNK_TILES := 32
const TILE_TEX := 32
# hunt do mapa1024 (mesma ordem de MapaScript.HUNTS) -> hunt do sistemas1024
const HUNT_SIS := ["floresta", "floresta", "floresta", "deserto", "pantano",
	"vulcao", "neve", "cavernas", "cavernas", "cavernas", "masmorras",
	"masmorras", "catacumbas", "cristal", "lava", "fundo"]
# escurece tile do visual p/ bioma vizinho nao ficar igual (floresta/masmorra...)
const TILE_TINT := {2: 0.80, 6: 0.92, 9: 0.76, 18: 0.85, 19: 0.68, 25: 0.92}
# monstros com sprite exato no visual (sem tint); resto ganha tint da cor dele
const SPRITE_EXATO := ["lobo", "aranha", "escorpiao", "esqueleto",
	"orc_guerreiro", "minotauro", "golem_cristal", "dragao_anciao"]
const MAGIAS_BOTAO := ["chama_miragem", "lanca_gelo", "toque_restaurador"]

class Tela extends Control:
	var jogo = null
	func _draw() -> void:
		if jogo:
			jogo._desenhar_mundo(self)

class MiniMapa extends Control:
	var jogo = null
	func _draw() -> void:
		if jogo:
			jogo._desenhar_minimapa(self)

var mapa: RefCounted
var sis: RefCounted
var rng := RandomNumberGenerator.new()
var pronto := false
var loading_layer: CanvasLayer
var tela: Tela
var minimap: MiniMapa
var fonte: Font

var p_pos := Vector2(512.5, 528.5)  # em tiles
var cam := Vector2(512.5, 528.5)
var andar := 7
var tile_px := 40.0
var facing := Vector2(0, 1)
var portal_armado := true
var ultimo_tile := Vector2i(-1, -1)
var cur_bioma := -1
var cur_regiao := ""
var log_vistos := {}  # msg -> ticks (anti-spam do chat)
var andando := false
var tint_casa: Array = []  # overlays de cor por lote de casa

# HP/MP/nivel/XP/ouro/kills: sis.jogador (autoritativo, nao duplicar aqui)
var swing_t := 0.0
var acao_cd := 0.0  # anti-repeticao de falar/pocao com tecla segurada
var npcs: Array = []  # {id, nome, pos, andar} — ids do sistemas1024
var efeitos: Array = []
var numeros: Array = []

var tile_imgs := {}       # bioma -> [Image x4 variantes]
var tile_texs := {}       # bioma -> [ImageTexture] (so p/ hook/debug)
var sprite_jogador: Texture2D
var sprite_npc: Texture2D
var sprites_npc := {}     # npc_id -> Texture2D (assets_pixel)
var sprites_monstro := {} # monstro_id -> Texture2D (assets_pixel)
var sprites_fallback := {} # monstro_id -> Texture2D procedural (sem manifest)
var icones := {}          # nome -> Texture2D (HUD/corpo)
var glow_tex: Texture2D
var chunks := {}          # "z_cx_cy" -> ImageTexture
var chunks_ordem: Array[String] = []
var chunk_centro := Vector3i(-99, -99, -99)
var tiles_animados: Array = []  # [Vector2i, bioma] agua/lava visiveis
var grade_tile := Vector2i(-99, -99)

var joy := Vector2.ZERO; var joy_id := -1; var joy_origin := Vector2.ZERO
var joy_knob: Panel
var chat_log: Array[String] = ["H4: H4 Miragem - mapa 1024x1024, 16 andares.",
	"H4: Capital Miragem - fale com a Ancia Luma (E), cace fora da praca."]
var lbl_hp: Label; var lbl_mp: Label; var lbl_top: Label; var lbl_mission: Label
var lbl_nivel: Label
var lbl_chat: Label; var lbl_inv: Label; var lbl_skills: Label; var lbl_equip: Label
var lbl_minimap: Label
var bar_hp: ColorRect; var bar_mp: ColorRect
var hud_t := 0.0; var minimap_t := 0.0
var minimap_tex: Texture2D
var minimap_centro := Vector3i(-999, -999, -999)
var prova_path := ""

func _ready() -> void:
	rng.seed = 1337
	fonte = ThemeDB.fallback_font
	mapa = MapaScript.new()
	mapa.carregar()
	sis = SistemasScript.new()
	sis.definir_seed(2027)
	sis.pode_andar_cb = func(x: int, y: int, z: int) -> bool:
		return mapa.andavel(x, y, z)
	_load_save()
	sis.definir_posicao_jogador(p_pos, andar)
	cam = p_pos
	_show_loading()
	await get_tree().process_frame
	await get_tree().process_frame
	_gerar_tiles()
	_gerar_sprites()
	_carregar_assets_pixel()
	_build_world()
	_build_hud()
	_atualizar_chunks(true)
	_atualizar_bioma(true)
	pronto = true
	if loading_layer:
		loading_layer.queue_free()
	_log("Bem-vindo a Capital, H4YZ1N. %d monstros nas hunts." % sis.monstros_ativos.size())
	_prova_se_pedido()

func _show_loading() -> void:
	loading_layer = CanvasLayer.new(); loading_layer.layer = 20; add_child(loading_layer)
	var bg := ColorRect.new(); bg.color = Color(0.05, 0.06, 0.12)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT); loading_layer.add_child(bg)
	var t := Label.new(); t.text = "H4  MIRAGEM"
	t.add_theme_font_size_override("font_size", 54)
	t.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	t.set_anchors_preset(Control.PRESET_CENTER)
	t.position = Vector2(-170, -70); loading_layer.add_child(t)
	var sub := Label.new(); sub.text = "Carregando o reino..."
	sub.add_theme_font_size_override("font_size", 22)
	sub.add_theme_color_override("font_color", Color(0.85, 0.85, 0.9))
	sub.set_anchors_preset(Control.PRESET_CENTER)
	sub.position = Vector2(-105, 0); loading_layer.add_child(sub)

# ---------- tiles pixel-art procedurais (32x32, 4 variantes/bioma) ----------
func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)

func _ret(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	img.fill_rect(Rect2i(x, y, w, h), c)

func _disco(img: Image, cx: int, cy: int, r: int, c: Color) -> void:
	for y in range(cy - r, cy + r + 1):
		for x in range(cx - r, cx + r + 1):
			if (x - cx) * (x - cx) + (y - cy) * (y - cy) <= r * r:
				_px(img, x, y, c)

func _gerar_tiles() -> void:
	for b in MapaScript.BIOMA_COR.size():
		var variantes: Array = []
		for v in 4:
			var t := _tile_img(b, v)
			t.convert(Image.FORMAT_RGBA8)
			variantes.append(t)
		tile_imgs[b] = variantes

func _tile_img(b: int, v: int) -> Image:
	var r := RandomNumberGenerator.new()
	r.seed = 9000 + b * 131 + v * 17
	var img := Image.create(TILE_TEX, TILE_TEX, false, Image.FORMAT_RGB8)
	var base: Color = MapaScript.BIOMA_COR[b]
	if b == 13:
		base = base.lightened(0.06) if v < 2 else base.darkened(0.08)
	else:
		base = base.darkened(float(v - 1) * 0.025)
	img.fill(base)
	var esc := base.darkened(0.22)
	var cla := base.lightened(0.18)
	# textura base: speckle deterministico
	for i in 90:
		_px(img, r.randi_range(0, 31), r.randi_range(0, 31),
			esc if r.randf() < 0.55 else cla)
	match b:
		0:  # agua: ondas
			for i in 5:
				var y := r.randi_range(3, 28); var x := r.randi_range(1, 20)
				_ret(img, x, y, 7, 2, Color(0.35, 0.62, 0.95))
				_ret(img, x + 2, y + 2, 4, 1, Color(0.55, 0.78, 1.0))
		1, 2, 7, 25:  # gramas: laminas
			for i in 26:
				var x := r.randi_range(1, 30); var y := r.randi_range(4, 30)
				_ret(img, x, y - 3, 1, 3, esc)
				_px(img, x + 1, y - 4, cla)
			if b == 2:
				for i in 8:
					_disco(img, r.randi_range(3, 28), r.randi_range(3, 28), 2, esc)
			if b == 7 and v == 1:
				for i in 4:
					_px(img, r.randi_range(2, 29), r.randi_range(2, 29),
						[Color(1, 0.85, 0.3), Color(1, 0.5, 0.6), Color.WHITE][i % 3])
			if b == 25:  # colina: pedras + sombra da encosta embaixo
				for i in 4:
					_disco(img, r.randi_range(4, 27), r.randi_range(4, 24), 3, Color(0.5, 0.5, 0.52))
				_ret(img, 0, 29, 32, 3, esc)
		3, 14:  # areia: dunas
			for i in 4:
				var y := 5 + i * 7 + r.randi_range(-2, 2)
				_ret(img, r.randi_range(0, 8), y, 18, 2, cla)
				_ret(img, r.randi_range(6, 14), y + 2, 12, 1, esc)
		4:  # pantano: poca + juncos
			_disco(img, 10 + v * 4, 18, 7, Color(0.16, 0.34, 0.36))
			_disco(img, 24, 9, 4, Color(0.16, 0.34, 0.36))
			for i in 7:
				var x := r.randi_range(2, 29)
				_ret(img, x, r.randi_range(8, 20), 1, 7, Color(0.2, 0.5, 0.24))
		5:  # neve: brilho + sombra azul
			for i in 12:
				_px(img, r.randi_range(0, 31), r.randi_range(0, 31), Color.WHITE)
			for i in 5:
				_ret(img, r.randi_range(0, 22), r.randi_range(4, 28), 8, 2, Color(0.78, 0.86, 0.98))
		6, 19:  # vulcanico/fundo: rachaduras brilhantes
			var brilho := Color(1.0, 0.45, 0.1) if b == 6 else Color(0.65, 0.35, 1.0)
			for i in 4:
				var x := r.randi_range(2, 26); var y := r.randi_range(2, 26)
				for j in 7:
					_px(img, x + j, y + (j % 3), brilho)
			for i in 5:
				_disco(img, r.randi_range(3, 28), r.randi_range(3, 28), 3, esc)
		8, 23:  # caverna/rocha
			for i in 6:
				_disco(img, r.randi_range(3, 28), r.randi_range(3, 28), r.randi_range(2, 4), esc)
				_px(img, r.randi_range(2, 29), r.randi_range(2, 29), cla)
			if b == 23:
				_ret(img, 0, 0, 32, 3, cla)
				_ret(img, 0, 29, 32, 3, Color(0.12, 0.11, 0.11))
		9, 18:  # masmorra/catacumba: lajes
			_ret(img, 0, 0, 32, 2, esc); _ret(img, 0, 15, 32, 2, esc); _ret(img, 0, 30, 32, 2, esc)
			_ret(img, 15, 0, 2, 16, esc); _ret(img, 7, 16, 2, 16, esc); _ret(img, 23, 16, 2, 16, esc)
			if b == 18:
				for i in 3:
					_ret(img, r.randi_range(3, 24), r.randi_range(3, 26), 5, 2, Color(0.85, 0.82, 0.72))
		10:  # lava: bolhas + crosta
			for i in 7:
				_disco(img, r.randi_range(3, 28), r.randi_range(3, 28), r.randi_range(2, 4),
					Color(1.0, 0.75, 0.15))
			for i in 4:
				_disco(img, r.randi_range(3, 28), r.randi_range(3, 28), 3, Color(0.35, 0.12, 0.08))
		11, 30:  # cristal
			for i in (5 if b == 11 else 3):
				var x := r.randi_range(4, 24); var y := r.randi_range(6, 24)
				for j in 8:
					_ret(img, x + j / 2, y - j, 2, 2, Color(0.62, 0.92, 1.0))
				_px(img, x + 4, y - 8, Color.WHITE)
			if b == 30:
				_disco(img, 16, 24, 9, Color(0.25, 0.45, 0.62))
				for j in 16:
					_ret(img, 13 + j / 4, 24 - j, 4, 2, Color(0.62, 0.92, 1.0))
				_ret(img, 16, 8, 2, 14, Color.WHITE)
		12:  # telhado: telhas em fileiras
			for fila in 4:
				var y := fila * 8
				_ret(img, 0, y + 6, 32, 2, esc)
				_ret(img, 0, y, 32, 1, cla)
				var off := 8 if fila % 2 == 0 else 0
				for x in range(off, 32, 16):
					_ret(img, x, y, 2, 8, esc)
		13:  # pavimento: pedras
			_ret(img, 0, 10, 32, 2, esc); _ret(img, 0, 21, 32, 2, esc)
			_ret(img, 10, 0, 2, 11, esc); _ret(img, 21, 11, 2, 11, esc); _ret(img, 10, 22, 2, 10, esc)
			_ret(img, 1, 1, 8, 2, cla); _ret(img, 12, 12, 8, 2, cla)
		15:  # montanha: facetas
			for i in 5:
				var x := r.randi_range(0, 20); var y := r.randi_range(4, 24)
				for j in 9:
					_px(img, x + j, y - j / 2, cla)
					_px(img, x + j, y + 4 - j / 2, esc)
			_ret(img, 0, 28, 32, 4, esc)
		16:  # parede de casa: tijolo + viga + janela numa variante
			for fila in 6:
				_ret(img, 0, fila * 6 + 5, 32, 1, esc)
				var off := 8 if fila % 2 == 0 else 0
				for x in range(off, 32, 16):
					_ret(img, x, fila * 6, 1, 6, esc)
			_ret(img, 0, 0, 32, 3, Color(0.42, 0.28, 0.16))
			if v == 1:
				_ret(img, 10, 9, 12, 13, Color(0.42, 0.28, 0.16))
				_ret(img, 12, 11, 8, 9, Color(1.0, 0.82, 0.42))
				_ret(img, 15, 11, 2, 9, Color(0.42, 0.28, 0.16))
		17, 26:  # madeira/ponte: tabuas
			for x in range(0, 32, 8):
				_ret(img, x, 0, 2, 32, esc)
			for i in 8:
				_px(img, r.randi_range(2, 29), r.randi_range(2, 29), esc)
			if b == 26:
				_ret(img, 0, 0, 32, 4, Color(0.40, 0.26, 0.14))
				_ret(img, 0, 28, 32, 4, Color(0.40, 0.26, 0.14))
		20, 21:  # escadas: degraus + seta
			for i in 5:
				var y := 3 + i * 6
				var c := base.darkened(0.08 * i) if b == 20 else base.lightened(0.08 * (4 - i))
				_ret(img, 3, y, 26, 5, c)
				_ret(img, 3, y, 26, 1, Color(0.25, 0.18, 0.12))
			var seta := Color(0.15, 0.10, 0.06)
			if b == 20:
				_ret(img, 14, 6, 4, 12, seta)
				_ret(img, 10, 18, 12, 3, seta); _ret(img, 12, 21, 8, 3, seta); _ret(img, 14, 24, 4, 3, seta)
			else:
				_ret(img, 14, 14, 4, 12, seta)
				_ret(img, 10, 11, 12, 3, seta); _ret(img, 12, 8, 8, 3, seta); _ret(img, 14, 5, 4, 3, seta)
		22:  # arvore sobre grama
			var grama := _tile_img(1, v)
			img.blit_rect(grama, Rect2i(0, 0, 32, 32), Vector2i.ZERO)
			_ret(img, 14, 20, 4, 9, Color(0.36, 0.23, 0.13))
			_disco(img, 16, 13, 11, Color(0.13, 0.40, 0.18))
			_disco(img, 11, 9, 7, Color(0.20, 0.52, 0.24))
			_disco(img, 21, 10, 6, Color(0.17, 0.47, 0.21))
			for i in 10:
				_px(img, r.randi_range(6, 26), r.randi_range(3, 20), Color(0.35, 0.68, 0.32))
		24:  # muralha: blocos + ameias
			for fila in 4:
				_ret(img, 0, fila * 8 + 7, 32, 1, esc)
				var off := 8 if fila % 2 == 0 else 0
				for x in range(off, 32, 16):
					_ret(img, x, fila * 8, 1, 8, esc)
			_ret(img, 0, 0, 32, 5, cla)
			_ret(img, 6, 0, 5, 5, esc); _ret(img, 21, 0, 5, 5, esc)
		27:  # estrada: sulcos
			_ret(img, 6, 0, 3, 32, esc); _ret(img, 23, 0, 3, 32, esc)
			for i in 6:
				_disco(img, r.randi_range(3, 28), r.randi_range(3, 28), 2, cla)
		28:  # gelo: rachaduras
			for i in 4:
				var x := r.randi_range(2, 20); var y := r.randi_range(2, 26)
				for j in 9:
					_px(img, x + j, y + (j % 2), Color.WHITE)
		31:  # vazio (ceu embaixo dos telhados/torres)
			img.fill(Color(0.05, 0.07, 0.14))
			for i in 14:
				_px(img, r.randi_range(0, 31), r.randi_range(0, 31), Color(0.16, 0.22, 0.38))
	return img

# ---------- sprites pixel-art procedurais ----------
func _sprite_pessoa(camisa: Color, cabelo: Color) -> Texture2D:
	var linhas := [
		"....HHHHHH....",
		"...HHHHHHHH...",
		"...HSSSSSSH...",
		"...SSSSSSSS...",
		"...SESSSSES...",
		"...SSSSSSSS...",
		"....SSSSSS....",
		"..TTTTTTTTTT..",
		".STTTTTTTTTTS.",
		".STTTTTTTTTTS.",
		".STTBBBBBBTTS.",
		"...PPPPPPPP...",
		"...PPP..PPP...",
		"...PPP..PPP...",
		"...PPP..PPP...",
		"..BBBB..BBBB..",
	]
	var pal := {"H": cabelo, "S": Color(0.93, 0.76, 0.60), "E": Color(0.10, 0.08, 0.08),
		"T": camisa, "B": Color(0.25, 0.16, 0.10), "P": Color(0.22, 0.24, 0.38)}
	var img := Image.create(28, 32, false, Image.FORMAT_RGBA8)
	for y in linhas.size():
		var linha: String = linhas[y]
		for x in linha.length():
			var ch := linha[x]
			if pal.has(ch):
				_ret(img, x * 2, y * 2, 2, 2, pal[ch])
	return ImageTexture.create_from_image(img)

func _sprite_monstro_procedural(cor: Color) -> Texture2D:
	# fallback sem assets_pixel: criatura generica na cor do monstro
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var esc := cor.darkened(0.3)
	_disco(img, 16, 19, 10, cor)
	_disco(img, 16, 10, 7, cor)
	_ret(img, 8, 3, 3, 6, esc); _ret(img, 21, 3, 3, 6, esc)
	_ret(img, 5, 24, 4, 7, esc); _ret(img, 23, 24, 4, 7, esc)
	_disco(img, 13, 10, 2, Color.WHITE); _disco(img, 19, 10, 2, Color.WHITE)
	_px(img, 13, 10, Color.BLACK); _px(img, 19, 10, Color.BLACK)
	_ret(img, 12, 16, 8, 2, esc)
	return ImageTexture.create_from_image(img)

func _sprite_do_monstro(m: Dictionary) -> Texture2D:
	var id := String(m["id"])
	if sprites_monstro.has(id):
		return sprites_monstro[id]
	if not sprites_fallback.has(id):
		sprites_fallback[id] = _sprite_monstro_procedural(m["cor"])
	return sprites_fallback[id]

func _gerar_sprites() -> void:
	sprite_jogador = _sprite_pessoa(Color(0.15, 0.45, 0.95), Color(0.16, 0.10, 0.06))
	sprite_npc = _sprite_pessoa(Color(0.62, 0.42, 0.92), Color(0.85, 0.85, 0.88))
	var g := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var d := Vector2(x - 64, y - 64).length() / 64.0
			if d < 1.0:
				g.set_pixel(x, y, Color(1.0, 0.82, 0.45, (1.0 - d) * 0.55))
	glow_tex = ImageTexture.create_from_image(g)

## Assets do setor visual: tiles por bioma (2 variantes), jogador capa azul,
## NPC por id, monstro por id, icones de HUD. Sem manifest/arquivo, fica o
## procedural — nunca quebra o boot.
func _carregar_assets_pixel() -> void:
	var caminho := "res://assets_pixel/manifest.json"
	if not FileAccess.file_exists(caminho):
		push_warning("assets_pixel/manifest.json ausente; usando procedural")
		return
	var dados: Variant = JSON.parse_string(FileAccess.get_file_as_string(caminho))
	if not (dados is Dictionary):
		push_warning("assets_pixel/manifest.json invalido; usando procedural")
		return
	var tiles: Dictionary = dados.get("tiles", {})
	for chave in tiles:
		var b := int(chave)
		if not tile_imgs.has(b):
			continue
		var arquivos: Array = tiles[chave] if tiles[chave] is Array \
			else [tiles[chave]]
		var imgs: Array = []
		for arq in arquivos:
			var img := _img_de_arquivo("res://assets_pixel/" + String(arq))
			if img:
				if img.get_width() != TILE_TEX or img.get_height() != TILE_TEX:
					img.resize(TILE_TEX, TILE_TEX, Image.INTERPOLATE_NEAREST)
				img.convert(Image.FORMAT_RGBA8)
				if TILE_TINT.has(b):
					_escurecer(img, float(TILE_TINT[b]))
				imgs.append(img)
		if not imgs.is_empty():
			tile_imgs[b] = [imgs[0], imgs[imgs.size() - 1],
				imgs[0], imgs[imgs.size() - 1]]
	# arvore (22, procedural) sobre a grama nova do visual, sem quadrado claro
	if tiles.has("1") and tile_imgs.has(22):
		for v in 4:
			var arv: Image = (tile_imgs[1][v] as Image).duplicate()
			_ret(arv, 14, 20, 4, 9, Color(0.36, 0.23, 0.13))
			_disco(arv, 16, 13, 11, Color(0.13, 0.40, 0.18))
			_disco(arv, 11, 9, 7, Color(0.20, 0.52, 0.24))
			_disco(arv, 21, 10, 6, Color(0.17, 0.47, 0.21))
			_escurecer(arv, 0.80)
			tile_imgs[22][v] = arv
	var sprites: Dictionary = dados.get("sprites", {})
	if sprites.has("jogador"):
		var t := _tex_de_arquivo("res://assets_pixel/" + String(sprites["jogador"]))
		if t: sprite_jogador = t
	if sprites.has("npc"):
		var t2 := _tex_de_arquivo("res://assets_pixel/" + String(sprites["npc"]))
		if t2: sprite_npc = t2
	for grupo in [["npcs", sprites_npc], ["monstros", sprites_monstro],
			["icones", icones]]:
		var mapa_sprites: Dictionary = sprites.get(grupo[0], {})
		for id in mapa_sprites:
			var tex := _tex_de_arquivo(
				"res://assets_pixel/" + String(mapa_sprites[id]))
			if tex:
				grupo[1][String(id)] = tex
	print("assets_pixel: tiles=", tiles.size(), " npcs=", sprites_npc.size(),
		" monstros=", sprites_monstro.size(), " icones=", icones.size())

func _escurecer(img: Image, fator: float) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			img.set_pixel(x, y, Color(c.r * fator, c.g * fator, c.b * fator))

func _img_de_arquivo(caminho: String) -> Image:
	# Exportado: PNG vira .ctex importado — ler bytes crus do res:// falha.
	# ResourceLoader resolve o remap nos dois casos (editor e IPA).
	if ResourceLoader.exists(caminho):
		var res: Resource = load(caminho)
		if res is Texture2D:
			return (res as Texture2D).get_image()
	var bytes := FileAccess.get_file_as_bytes(caminho)
	if bytes.is_empty():
		return null
	var img := Image.new()
	if img.load_png_from_buffer(bytes) != OK \
			and img.load_jpg_from_buffer(bytes) != OK \
			and img.load_webp_from_buffer(bytes) != OK:
		return null
	return img

func _tex_de_arquivo(caminho: String) -> Texture2D:
	if ResourceLoader.exists(caminho):
		var res: Resource = load(caminho)
		if res is Texture2D:
			return res
	var img := _img_de_arquivo(caminho)
	return ImageTexture.create_from_image(img) if img else null

# ---------- mundo / entidades ----------
func _build_world() -> void:
	var layer := CanvasLayer.new(); layer.layer = 0; add_child(layer)
	tela = Tela.new(); tela.jogo = self
	tela.set_anchors_preset(Control.PRESET_FULL_RECT)
	tela.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tela.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.add_child(tela)
	_colocar_npcs()
	_povoar_hunts()
	_povoar_arredores_capital()

func _colocar_npcs() -> void:
	# NPCs de trade/quest do sistemas1024, nas 7 cidades do mapa.
	var offsets := [Vector2(-3, -5), Vector2(6, -7), Vector2(8, 6),
		Vector2(-8, 6), Vector2(0, -10), Vector2(10, -2)]
	for cidade in MapaScript.CIDADES:
		var centro := Vector2(float(cidade[1]), float(cidade[2]))
		var lista: Array = sis.npcs_da_cidade(String(cidade[0]))
		for i in lista.size():
			var def: Dictionary = lista[i]
			var pos: Vector2 = centro + offsets[i % offsets.size()] + Vector2(0.5, 0.5)
			if not mapa.andavel(int(pos.x), int(pos.y), 7):
				pos = _tile_andavel_perto(centro, 7)
			npcs.append({"id": String(def["id"]), "nome": String(def["nome"]),
				"pos": pos, "andar": 7})
	# guarda da Capital (flavor, sprite proprio; sem trade)
	npcs.append({"id": "guarda", "nome": "Guarda da Capital",
		"pos": Vector2(506.5, 522.5), "andar": 7})

func _tile_andavel_perto(centro: Vector2, z: int) -> Vector2:
	for raio in range(0, 20):
		for dy in range(-raio, raio + 1):
			for dx in range(-raio, raio + 1):
				var x := int(centro.x) + dx; var y := int(centro.y) + dy
				if mapa.andavel(x, y, z):
					return Vector2(x + 0.5, y + 0.5)
	return centro + Vector2(0.5, 0.5)

func _povoar_hunts() -> void:
	# Areas fixas do mapa1024 x criaturas da hunt do sistemas1024.
	for hi in MapaScript.HUNTS.size():
		var h: Array = MapaScript.HUNTS[hi]
		var hunt_id: String = HUNT_SIS[hi]
		var def: Dictionary = SistemasScript.hunt_def(hunt_id)
		var ids: Array = def.get("monstros", [])
		if ids.is_empty():
			continue
		if hunt_id == "fundo":  # os 2 bosses, 1 de cada
			for id in ids:
				sis.spawn_monstro(String(id), _pos_spawn_hunt(h), int(h[3]))
			continue
		var qtd := 14 if int(h[3]) == 7 else 10
		for i in qtd:
			sis.spawn_monstro(String(ids[i % ids.size()]),
				_pos_spawn_hunt(h), int(h[3]))

func _povoar_arredores_capital() -> void:
	# Quest inicial (Peles pra Capital): alcateias logo fora dos 4 portoes,
	# a ~15 tiles da muralha — sair da Capital e ja ver lobo perseguindo.
	# v10.0.0: hunt mais perto ficava a ~100 tiles, Felipe andou 60s sem ver monstro.
	var centros := [Vector2(512, 578), Vector2(578, 512),
		Vector2(446, 512), Vector2(512, 446),
		Vector2(560, 560), Vector2(464, 560)]
	for ci in centros.size():
		var centro: Vector2 = centros[ci]
		var qtd_pack := 4 if ci == 0 else 3  # sul e a quest; resto leve
		for i in qtd_pack:
			var id := "lobo" if i < qtd_pack - 1 or ci == 0 else "aranha"
			for tentativa in 30:
				var ang := rng.randf_range(0.0, TAU)
				var dist := rng.randf_range(4.0, 14.0)
				var x := int(centro.x + cos(ang) * dist)
				var y := int(centro.y + sin(ang) * dist)
				if Vector2(x - 512, y - 512).length() < 54.0:
					continue  # nunca dentro da muralha
				if mapa.andavel(x, y, 7):
					sis.spawn_monstro(id, Vector2(x + 0.5, y + 0.5), 7)
					break

func _pos_spawn_hunt
(h: Array) -> Vector2:
	var z := int(h[3])
	for tentativa in 40:
		var ang := rng.randf_range(0.0, TAU)
		var dist := 3.0 + sqrt(rng.randf()) * float(h[4]) * 0.75
		var x := int(h[1]) + int(cos(ang) * dist)
		var y := int(h[2]) + int(sin(ang) * dist)
		if mapa.andavel(x, y, z):
			return Vector2(x + 0.5, y + 0.5)
	return Vector2(int(h[1]) + 0.5, int(h[2]) + 0.5)


# ---------- streaming de chunks (tiles assados em textura) ----------
func _atualizar_chunks(force := false) -> void:
	var pc := Vector3i(andar, int(p_pos.x) / CHUNK_TILES, int(p_pos.y) / CHUNK_TILES)
	if pc == chunk_centro and not force:
		return
	chunk_centro = pc
	# chunks que intersectam a tela (+margem de 1)
	var vp := get_viewport().get_visible_rect().size
	var meia := vp / tile_px * 0.5 + Vector2(CHUNK_TILES, CHUNK_TILES) * 0.6
	var cx0 := int(floor((cam.x - meia.x) / CHUNK_TILES))
	var cx1 := int(floor((cam.x + meia.x) / CHUNK_TILES))
	var cy0 := int(floor((cam.y - meia.y) / CHUNK_TILES))
	var cy1 := int(floor((cam.y + meia.y) / CHUNK_TILES))
	for cy in range(cy0, cy1 + 1):
		for cx in range(cx0, cx1 + 1):
			if cx < 0 or cy < 0 or cx >= MapaScript.LARGURA / CHUNK_TILES \
					or cy >= MapaScript.ALTURA / CHUNK_TILES:
				continue
			var id := "%d_%d_%d" % [andar, cx, cy]
			if not chunks.has(id):
				chunks[id] = _assar_chunk(cx, cy, andar)
				chunks_ordem.append(id)
			else:
				chunks_ordem.erase(id)
				chunks_ordem.append(id)
	while chunks.size() > 14:  # LRU: no maximo 14 texturas 1024x1024
		var velho: String = chunks_ordem.pop_front()
		chunks.erase(velho)

func _assar_chunk(cx: int, cy: int, z: int) -> ImageTexture:
	var img := Image.create(CHUNK_TILES * TILE_TEX, CHUNK_TILES * TILE_TEX,
		false, Image.FORMAT_RGBA8)
	for ty in CHUNK_TILES:
		for tx in CHUNK_TILES:
			var wx := cx * CHUNK_TILES + tx
			var wy := cy * CHUNK_TILES + ty
			var b: int = mapa.bioma_em(wx, wy, z)
			var variante := int(abs((wx * 73856093) ^ (wy * 19349663) ^ (z * 83492791))) % 4
			if b == MapaScript.T_PAVIMENTO:
				variante = ((wx + wy) % 2) * 2 + variante % 2  # xadrez da praca
			var tile: Image = tile_imgs[b][variante]
			img.blit_rect(tile, Rect2i(0, 0, TILE_TEX, TILE_TEX),
				Vector2i(tx * TILE_TEX, ty * TILE_TEX))
			if b == MapaScript.T_TELHADO or b == MapaScript.T_PAREDE:
				# cor da casa varia por lote (telhado vermelho/marrom/azul/verde)
				if tint_casa.is_empty():
					for cor in [Color(0.75, 0.25, 0.15, 0.38),
							Color(0.45, 0.28, 0.14, 0.38),
							Color(0.20, 0.35, 0.70, 0.34),
							Color(0.20, 0.50, 0.30, 0.34)]:
						var ov := Image.create(TILE_TEX, TILE_TEX, false,
							Image.FORMAT_RGBA8)
						ov.fill(cor)
						tint_casa.append(ov)
				var lote := int(abs((wx / 9) * 31 + (wy / 8) * 57)) % 4
				img.blend_rect(tint_casa[lote],
					Rect2i(0, 0, TILE_TEX, TILE_TEX),
					Vector2i(tx * TILE_TEX, ty * TILE_TEX))
	return ImageTexture.create_from_image(img)

func _atualizar_grade_animada() -> void:
	var t := Vector2i(int(cam.x), int(cam.y))
	if t == grade_tile:
		return
	grade_tile = t
	tiles_animados.clear()
	var vp := get_viewport().get_visible_rect().size
	var rx := int(vp.x / tile_px * 0.5) + 2
	var ry := int(vp.y / tile_px * 0.5) + 2
	for y in range(t.y - ry, t.y + ry + 1):
		for x in range(t.x - rx, t.x + rx + 1):
			var b: int = mapa.bioma_em(x, y, andar)
			if b == MapaScript.T_AGUA or b == MapaScript.T_LAVA:
				tiles_animados.append([Vector2i(x, y), b])

# ---------- desenho do mundo ----------
func _tela_pos(tile_pos: Vector2) -> Vector2:
	var vp := get_viewport().get_visible_rect().size
	return vp * 0.5 + (tile_pos - cam) * tile_px

func _desenhar_mundo(c: Control) -> void:
	var vp := c.size
	# fundo: ceu/subsolo escuro, NUNCA branco
	var fundo := Color(0.10, 0.16, 0.28) if andar <= 7 else Color(0.05, 0.04, 0.08)
	if andar == 14 or andar == 15:
		fundo = Color(0.14, 0.05, 0.05)
	c.draw_rect(Rect2(Vector2.ZERO, vp), fundo)
	# chunks
	var origem := _tela_pos(Vector2.ZERO)
	var lado := CHUNK_TILES * tile_px
	for id in chunks:
		var partes := String(id).split("_")
		if int(partes[0]) != andar:
			continue
		var rect := Rect2(origem + Vector2(int(partes[1]), int(partes[2])) * lado,
			Vector2(lado, lado))
		var visivel := rect.intersection(Rect2(Vector2.ZERO, vp))
		if visivel.size.x > 0.0 and visivel.size.y > 0.0:
			var escala_tex := float(CHUNK_TILES * TILE_TEX) / lado
			var fonte_rect := Rect2((visivel.position - rect.position) * escala_tex,
				visivel.size * escala_tex)
			c.draw_texture_rect_region(chunks[id], visivel, fonte_rect)
	# brilho animado agua/lava
	var tempo := Time.get_ticks_msec() / 1000.0
	for item in tiles_animados:
		var tp: Vector2i = item[0]
		var fase := sin(tempo * 2.4 + float(tp.x * 7 + tp.y * 13)) * 0.5 + 0.5
		var pos := _tela_pos(Vector2(tp))
		var cor := Color(0.65, 0.85, 1.0, 0.10 + fase * 0.16) if int(item[1]) == 0 \
			else Color(1.0, 0.80, 0.25, 0.12 + fase * 0.22)
		c.draw_rect(Rect2(pos + Vector2(tile_px * 0.18, tile_px * (0.25 + fase * 0.4)),
			Vector2(tile_px * 0.64, 3.0)), cor)
	_desenhar_decor(c)
	if andar == 7:
		_desenhar_praca(c)
	# entidades ordenadas por y (profundidade top-down)
	var fila: Array = []
	for n in npcs:
		if int(n["andar"]) == andar:
			fila.append({"y": (n["pos"] as Vector2).y, "tipo": "npc", "d": n})
	for corpo in sis.corpos:
		if int(corpo["andar"]) == andar \
				and (corpo["pos"] as Vector2).distance_to(p_pos) < 30.0:
			fila.append({"y": (corpo["pos"] as Vector2).y,
				"tipo": "corpo", "d": corpo})
	for m in sis.monstros_ativos:
		if String(m["estado"]) != "morto" and int(m["andar"]) == andar \
				and (m["pos"] as Vector2).distance_to(p_pos) < 30.0:
			fila.append({"y": (m["pos"] as Vector2).y,
				"tipo": "monstro", "d": m})
	fila.append({"y": p_pos.y, "tipo": "jogador", "d": {}})
	fila.sort_custom(func(a, b): return float(a["y"]) < float(b["y"]))
	for item in fila:
		match String(item["tipo"]):
			"npc":
				var n: Dictionary = item["d"]
				var tex_npc: Texture2D = sprites_npc.get(
					String(n["id"]), sprite_npc)
				_desenhar_personagem(c, n["pos"], tex_npc,
					String(n["nome"]), Color(1.0, 0.85, 0.4), -1.0)
			"corpo":
				var corpo: Dictionary = item["d"]
				var centro_corpo := _tela_pos(corpo["pos"])
				c.draw_circle(centro_corpo + Vector2(0, 8), 13.0,
					Color(0, 0, 0, 0.30))
				if icones.has("mochila"):
					c.draw_texture_rect(icones["mochila"],
						Rect2(centro_corpo - Vector2(15, 15),
						Vector2(30, 30)), false)
				else:
					c.draw_circle(centro_corpo, 10.0, Color(0.55, 0.38, 0.18))
				c.draw_string(fonte, centro_corpo + Vector2(-30, -20),
					"loot", HORIZONTAL_ALIGNMENT_CENTER, 60.0, 13,
					Color(1.0, 0.9, 0.55))
			"monstro":
				var m: Dictionary = item["d"]
				var tint := Color.WHITE if SPRITE_EXATO.has(String(m["id"])) \
					else (m["cor"] as Color).lerp(Color.WHITE, 0.45)
				_desenhar_personagem(c, m["pos"], _sprite_do_monstro(m),
					String(m["nome"]),
					Color(1.0, 0.35, 0.3) if int(m["uid"]) == sis.alvo_uid
						else Color(1.0, 0.55, 0.5),
					float(int(m["hp"])) / float(maxi(1, int(m["hp_max"]))),
					clampf(float(m["escala"]), 0.55, 2.4), tint, true)
				if int(m["uid"]) == sis.alvo_uid:
					var centro_alvo := _tela_pos(m["pos"])
					c.draw_arc(centro_alvo + Vector2(0, 6),
						tile_px * 0.55, 0, TAU, 24,
						Color(1.0, 0.25, 0.2, 0.9), 3.0)
			"jogador":
				_desenhar_personagem(c, p_pos, sprite_jogador, "H4YZ1N",
					Color(0.5, 1.0, 0.5),
					float(int(sis.jogador["hp"]))
						/ float(maxi(1, int(sis.jogador["hp_max"]))))
				if swing_t > 0.0:
					var centro := _tela_pos(p_pos + facing * 0.8)
					c.draw_arc(centro, tile_px * 0.75, -0.9, 0.9, 16,
						Color(1, 1, 1, swing_t * 2.2), 5.0)
	# efeitos e numeros de dano
	for ef in efeitos:
		var pos := _tela_pos(ef["pos"])
		var raio: float = float(ef["raio"]) * tile_px * (1.0 - float(ef["t"]) / 0.45)
		c.draw_circle(pos, maxf(raio, 4.0), Color(ef["cor"], float(ef["t"]) * 0.55))
	for num in numeros:
		var pos := _tela_pos(num["pos"]) + Vector2(0, -46.0 - (0.9 - float(num["t"])) * 34.0)
		c.draw_string_outline(fonte, pos, String(num["texto"]),
			HORIZONTAL_ALIGNMENT_CENTER, 90.0, 19, 5, Color.BLACK)
		c.draw_string(fonte, pos, String(num["texto"]),
			HORIZONTAL_ALIGNMENT_CENTER, 90.0, 19, num["cor"])
	# escuridao do subsolo/alto + luz da tocha no jogador
	if andar != 7:
		var alfa := 0.16 + absf(float(andar - 7)) * 0.028
		c.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.02, 0.06, alfa))
		var centro := _tela_pos(p_pos)
		c.draw_texture_rect(glow_tex, Rect2(centro - Vector2(190, 190),
			Vector2(380, 380)), false, Color(1, 1, 1, 0.5))

func _hash_tile(x: int, y: int, sal: int) -> float:
	var h := x * 374761393 + y * 668265263 + sal * 974634211
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return float(h & 0xffff) / 65535.0

func _desenhar_decor(c: Control) -> void:
	# Variedade no chao: flores, tufos, pedras, arbustos, cogumelos —
	# deterministico por tile, so nos tiles visiveis (barato, 60 FPS).
	var vp := c.size
	var rx := int(vp.x / tile_px * 0.5) + 2
	var ry := int(vp.y / tile_px * 0.5) + 2
	var cx := int(cam.x); var cy := int(cam.y)
	for y in range(cy - ry, cy + ry + 1):
		for x in range(cx - rx, cx + rx + 1):
			var b: int = mapa.bioma_em(x, y, andar)
			if b not in [1, 2, 4, 5, 7, 3, 6, 8, 13]:
				continue
			var h := _hash_tile(x, y, andar * 17 + 5)
			if h > 0.20:
				continue
			var pos := _tela_pos(Vector2(x, y)) + Vector2(
				_hash_tile(x, y, 91) * tile_px * 0.7 + 4.0,
				_hash_tile(x, y, 97) * tile_px * 0.7 + 6.0)
			match int(h * 100.0) % 5:
				0:  # flor
					if b in [1, 2, 7]:
						var cor: Color = [Color(1, 0.55, 0.65), Color(1, 0.85, 0.3),
							Color.WHITE, Color(0.75, 0.55, 1)][int(h * 997.0) % 4]
						for p in 4:
							c.draw_circle(pos + Vector2(cos(p * TAU / 4.0),
								sin(p * TAU / 4.0)) * 3.2, 2.6, cor)
						c.draw_circle(pos, 2.0, Color(1, 0.9, 0.35))
				1:  # tufo de grama / junco
					var cor2: Color = Color(0.22, 0.52, 0.24) if b != 3 \
						else Color(0.62, 0.55, 0.30)
					for p in 5:
						c.draw_line(pos + Vector2(p * 2.4 - 5.0, 3.0),
							pos + Vector2(p * 2.4 - 6.0, -6.0 - (p % 3) * 2.0),
							cor2, 2.0)
				2:  # pedra
					c.draw_circle(pos + Vector2(0, 2), 5.5, Color(0, 0, 0, 0.22))
					c.draw_circle(pos, 5.0, Color(0.55, 0.54, 0.52))
					c.draw_circle(pos + Vector2(-1.5, -1.5), 3.0,
						Color(0.72, 0.71, 0.68))
				3:  # arbusto
					if b in [1, 2, 4, 7]:
						c.draw_circle(pos + Vector2(0, 3), 8.0,
							Color(0, 0, 0, 0.22))
						c.draw_circle(pos, 7.5, Color(0.16, 0.44, 0.20))
						c.draw_circle(pos + Vector2(-4, -3), 5.0,
							Color(0.24, 0.56, 0.26))
						c.draw_circle(pos + Vector2(4, -2), 4.5,
							Color(0.20, 0.50, 0.23))
				4:  # cogumelo / cristalzinho / osso por bioma
					if b == 8:
						c.draw_circle(pos, 3.5, Color(0.62, 0.92, 1.0, 0.85))
					elif b == 13:
						c.draw_rect(Rect2(pos - Vector2(7, 3),
							Vector2(14, 6)), Color(0.45, 0.30, 0.16))
						c.draw_rect(Rect2(pos - Vector2(7, 3),
							Vector2(14, 2)), Color(0.58, 0.40, 0.22))
					else:
						c.draw_rect(Rect2(pos + Vector2(-1.5, 0),
							Vector2(3, 5)), Color(0.92, 0.88, 0.78))
						c.draw_circle(pos, 4.5, Color(0.82, 0.28, 0.22))
						c.draw_circle(pos + Vector2(-1.5, -1), 1.2, Color.WHITE)

func _desenhar_praca(c: Control) -> void:
	# fonte de verdade da Capital (512,512): borda de pedra, agua animada,
	# pedestal + estatua, jatos; postes e canteiros em volta
	var centro := _tela_pos(Vector2(512.5, 512.5))
	if centro.x < -260 or centro.y < -260 or centro.x > c.size.x + 260 \
			or centro.y > c.size.y + 260:
		return
	var t := Time.get_ticks_msec() / 1000.0
	# canteiros de flores nos 4 cantos da praca
	for canto in [Vector2(-8, -8), Vector2(8, -8), Vector2(-8, 8), Vector2(8, 8)]:
		var p := _tela_pos(Vector2(512.5, 512.5) + canto)
		c.draw_rect(Rect2(p - Vector2(tile_px * 0.9, tile_px * 0.55),
			Vector2(tile_px * 1.8, tile_px * 1.1)), Color(0.36, 0.26, 0.16))
		for i in 9:
			var fp := p + Vector2((i % 3 - 1) * tile_px * 0.5,
				(i / 3 - 1) * tile_px * 0.32)
			c.draw_circle(fp, 4.5, Color(0.20, 0.52, 0.24))
			c.draw_circle(fp + Vector2(0, -3), 2.6,
				[Color(1, 0.5, 0.6), Color(1, 0.85, 0.3),
				Color(0.8, 0.55, 1)][i % 3])
	# borda + agua
	c.draw_circle(centro + Vector2(0, 6), tile_px * 1.72, Color(0, 0, 0, 0.25))
	c.draw_circle(centro, tile_px * 1.70, Color(0.50, 0.48, 0.45))
	for i in 16:  # pedras da borda
		var ang := TAU * float(i) / 16.0
		c.draw_circle(centro + Vector2(cos(ang), sin(ang)) * tile_px * 1.58,
			tile_px * 0.17, Color(0.62, 0.60, 0.56) if i % 2 == 0
			else Color(0.54, 0.52, 0.49))
	c.draw_circle(centro, tile_px * 1.38, Color(0.13, 0.42, 0.88))
	for i in 7:  # ondinhas animadas
		var fase := sin(t * 2.2 + float(i) * 1.7) * 0.5 + 0.5
		var rp := centro + Vector2(cos(i * 2.4), sin(i * 2.4)) * tile_px \
			* (0.55 + fase * 0.55)
		c.draw_arc(rp, 6.0 + fase * 9.0, 0, TAU, 18,
			Color(0.65, 0.86, 1.0, 0.35 + fase * 0.3), 2.0)
	# pedestal + estatua
	c.draw_circle(centro, tile_px * 0.46, Color(0.58, 0.56, 0.53))
	c.draw_circle(centro, tile_px * 0.34, Color(0.66, 0.64, 0.60))
	c.draw_rect(Rect2(centro + Vector2(-5, -tile_px * 0.95),
		Vector2(10, tile_px * 0.75)), Color(0.72, 0.70, 0.66))
	c.draw_circle(centro + Vector2(0, -tile_px * 1.08), 8.0,
		Color(0.78, 0.76, 0.72))
	c.draw_arc(centro + Vector2(-13, -tile_px * 0.72), 13.0, PI * 0.9,
		PI * 1.9, 12, Color(0.72, 0.70, 0.66), 5.0)  # asa esq
	c.draw_arc(centro + Vector2(13, -tile_px * 0.72), 13.0, PI * 1.1,
		PI * 2.1, 12, Color(0.72, 0.70, 0.66), 5.0)  # asa dir
	# jatos de agua da estatua pra bacia
	for i in 6:
		var ang := TAU * float(i) / 6.0 + 0.4
		var queda := centro + Vector2(cos(ang), sin(ang) * 0.8) * tile_px * 1.05
		var topo := centro + Vector2(0, -tile_px * 0.95)
		var meio := (topo + queda) * 0.5 + Vector2(0, -tile_px * 0.35)
		var pts := PackedVector2Array()
		for j in 9:
			var f := float(j) / 8.0
			pts.append(topo.lerp(meio, f).lerp(meio.lerp(queda, f), f))
		c.draw_polyline(pts, Color(0.70, 0.88, 1.0, 0.75), 2.5)
		c.draw_circle(queda, 3.0 + sin(t * 6.0 + i) * 1.2,
			Color(0.85, 0.94, 1.0, 0.8))
	# postes
	for i in 8:
		var ang := TAU * float(i) / 8.0
		var p := _tela_pos(Vector2(512.5, 512.5) + Vector2(cos(ang), sin(ang)) * 6.0)
		c.draw_rect(Rect2(p + Vector2(-2, -22), Vector2(4, 24)), Color(0.36, 0.23, 0.13))
		c.draw_circle(p + Vector2(0, -26), 8.5, Color(1.0, 0.82, 0.42, 0.35))
		c.draw_circle(p + Vector2(0, -26), 5.5, Color(1.0, 0.88, 0.52))

func _desenhar_personagem(c: Control, pos: Vector2, tex: Texture2D, nome: String,
		cor_nome: Color, fracao_hp: float, escala := 1.0,
		tint := Color.WHITE, quadrado := false) -> void:
	var centro := _tela_pos(pos)
	# monstro do visual e 128x128 (quadrado, pes na base); pessoa 48x64
	var w := tile_px * (1.18 if quadrado else 0.95) * escala
	var h := w if quadrado else tile_px * 1.26 * escala
	# sombra
	c.draw_circle(centro + Vector2(0, h * 0.34), w * 0.34, Color(0, 0, 0, 0.30))
	# bob de andar: fase pela posicao (anda = balanca; parado = firme)
	var bob := absf(sin((pos.x + pos.y) * 3.4)) * 3.5
	c.draw_texture_rect(tex, Rect2(centro - Vector2(w * 0.5, h * 0.72 + bob),
		Vector2(w, h)), false, tint)
	var topo := centro - Vector2(80.0, h * 0.72 + 8.0)
	c.draw_string_outline(fonte, topo, nome, HORIZONTAL_ALIGNMENT_CENTER,
		160.0, 15, 4, Color.BLACK)
	c.draw_string(fonte, topo, nome, HORIZONTAL_ALIGNMENT_CENTER, 160.0, 15, cor_nome)
	if fracao_hp >= 0.0 and fracao_hp < 1.0:
		var bw := 44.0 * escala
		var bp := centro + Vector2(-bw * 0.5, -h * 0.72 - 2.0)
		c.draw_rect(Rect2(bp, Vector2(bw, 5.0)), Color(0.12, 0.05, 0.05))
		c.draw_rect(Rect2(bp, Vector2(bw * clampf(fracao_hp, 0.0, 1.0), 5.0)),
			Color(0.25, 0.85, 0.30))

func _atualizar_minimapa_tex() -> void:
	var centro := Vector3i(andar, int(p_pos.x), int(p_pos.y))
	if minimap_tex and centro.x == minimap_centro.x \
			and abs(centro.y - minimap_centro.y) < 4 \
			and abs(centro.z - minimap_centro.z) < 4:
		return
	minimap_centro = centro
	var img := Image.create(55, 41, false, Image.FORMAT_RGB8)
	for j in 41:
		for i in 55:
			var b: int = mapa.bioma_em(centro.y + (i - 27) * 2,
				centro.z + (j - 20) * 2, andar)
			img.set_pixel(i, j, MapaScript.BIOMA_COR[b])
	minimap_tex = ImageTexture.create_from_image(img)

func _desenhar_minimapa(c: Control) -> void:
	# minimapa local estilo classico: 110x82 tiles, textura assada (cache)
	var w := c.size.x; var h := c.size.y
	c.draw_rect(Rect2(0, 0, w, h), Color(0.04, 0.06, 0.10))
	if minimap_tex:
		c.draw_texture_rect(minimap_tex, Rect2(0, 0, w, h), false)
	for cidade in MapaScript.CIDADES:
		var mx := (float(cidade[1]) - p_pos.x + 55.0) / 110.0 * w
		var my := (float(cidade[2]) - p_pos.y + 41.0) / 82.0 * h
		if mx >= 0 and my >= 0 and mx < w and my < h:
			c.draw_circle(Vector2(mx, my), 3.0, Color(1.0, 0.82, 0.3))
	c.draw_circle(Vector2(w * 0.5, h * 0.5), 4.0, Color(1, 0.25, 0.2))
	c.draw_arc(Vector2(w * 0.5, h * 0.5), 6.0, 0, TAU, 20, Color.WHITE, 1.5)

# ---------- HUD classico (landscape, sem sobreposicao) ----------
# esquerda: status/vida/mana, missoes, skills | direita: minimapa, equip,
# inventario | embaixo: chat centro, joystick canto esq., acoes canto dir.
func _panel(parent: Control, rect: Rect2) -> Panel:
	var p := Panel.new(); p.position = rect.position; p.size = rect.size
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.06, 0.04, 0.84)
	sb.border_color = Color(0.85, 0.65, 0.3); sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p

func _label(parent: Control, texto: String, pos: Vector2, tam := 18, cor := Color.WHITE) -> Label:
	var l := Label.new(); l.text = texto; l.position = pos
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_color_override("font_shadow_color", Color.BLACK)
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	parent.add_child(l)
	return l

func _anchor(c: Control, al: float, at: float, ar: float, ab: float,
		ol: float, ot: float, orr: float, ob: float) -> Control:
	c.anchor_left = al; c.anchor_top = at; c.anchor_right = ar; c.anchor_bottom = ab
	c.offset_left = ol; c.offset_top = ot; c.offset_right = orr; c.offset_bottom = ob
	return c

func _build_hud() -> void:
	var layer := CanvasLayer.new(); layer.layer = 10; add_child(layer)
	var hud := Control.new(); hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	# esquerda topo: retrato + nivel + vida/mana
	var st := _panel(hud, Rect2(0, 0, 10, 10))
	_anchor(st, 0, 0, 0, 0, 14, 10, 314, 88)
	lbl_nivel = _label(st, "Lv. 1  H4YZ1N", Vector2(72, 6), 19, Color(1, 0.9, 0.6))
	var retrato := TextureRect.new(); retrato.position = Vector2(10, 8)
	retrato.size = Vector2(48, 64); retrato.texture = sprite_jogador
	retrato.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	retrato.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	retrato.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	st.add_child(retrato)
	var bg1 := ColorRect.new(); bg1.position = Vector2(72, 34); bg1.size = Vector2(210, 17)
	bg1.color = Color(0.15, 0.05, 0.05); st.add_child(bg1)
	bar_hp = ColorRect.new(); bar_hp.position = bg1.position; bar_hp.size = bg1.size
	bar_hp.color = Color(0.9, 0.12, 0.12); st.add_child(bar_hp)
	lbl_hp = _label(st, "", Vector2(140, 34), 14)
	var bg2 := ColorRect.new(); bg2.position = Vector2(72, 55); bg2.size = Vector2(210, 15)
	bg2.color = Color(0.04, 0.06, 0.18); st.add_child(bg2)
	bar_mp = ColorRect.new(); bar_mp.position = bg2.position; bar_mp.size = bg2.size
	bar_mp.color = Color(0.15, 0.4, 1.0); st.add_child(bar_mp)
	lbl_mp = _label(st, "", Vector2(140, 55), 13)
	lbl_top = _label(hud, "", Vector2(0, 8), 15, Color(0.85, 1.0, 0.85))
	_anchor(lbl_top, 0.5, 0, 0.5, 0, -210, 8, 210, 30)
	lbl_top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# esquerda: missoes + skills
	var ms := _panel(hud, Rect2(0, 0, 10, 10))
	_anchor(ms, 0, 0, 0, 0, 14, 96, 264, 222)
	_label(ms, "Missoes", Vector2(12, 8), 17, Color(1, 0.85, 0.5))
	lbl_mission = _label(ms, "", Vector2(12, 34), 14)
	var sk := _panel(hud, Rect2(0, 0, 10, 10))
	_anchor(sk, 0, 0, 0, 0, 14, 230, 264, 356)
	_label(sk, "Skills", Vector2(12, 8), 17, Color(1, 0.85, 0.5))
	lbl_skills = _label(sk, "", Vector2(12, 34), 14)
	# direita: minimapa, equip, inventario
	var mm := _panel(hud, Rect2(0, 0, 10, 10))
	_anchor(mm, 1, 0, 1, 0, -234, 10, -14, 140)
	lbl_minimap = _label(mm, "Mapa 1024 · andar 7", Vector2(34, 4), 15, Color(1, 0.9, 0.6))
	minimap = MiniMapa.new(); minimap.jogo = self
	minimap.position = Vector2(10, 28); minimap.size = Vector2(200, 94)
	mm.add_child(minimap)
	var eq := _panel(hud, Rect2(0, 0, 10, 10))
	_anchor(eq, 1, 0, 1, 0, -234, 148, -14, 264)
	_label(eq, "Equipamento", Vector2(56, 6), 16, Color(1, 0.85, 0.5))
	lbl_equip = _label(eq, "", Vector2(14, 32), 13)
	var inv := _panel(hud, Rect2(0, 0, 10, 10))
	_anchor(inv, 1, 0, 1, 0, -234, 272, -14, 396)
	_label(inv, "Inventario", Vector2(70, 6), 16, Color(1, 0.85, 0.5))
	lbl_inv = _label(inv, "", Vector2(14, 34), 14)
	for ic in [["pocao_vida", 168], ["ouro", 194]]:
		if icones.has(ic[0]):
			var tr := TextureRect.new()
			tr.position = Vector2(float(ic[1]), 4); tr.size = Vector2(22, 22)
			tr.texture = icones[ic[0]]
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			inv.add_child(tr)
	# chat embaixo centro (nao encosta nos controles dos cantos)
	var ch := _panel(hud, Rect2(0, 0, 10, 10))
	_anchor(ch, 0.5, 1, 0.5, 1, -230, -126, 230, -10)
	_label(ch, "Padrao   Global   Comercio   Guild   Party", Vector2(14, 6), 14, Color(0.9, 0.85, 0.7))
	lbl_chat = _label(ch, "", Vector2(14, 28), 13)
	lbl_chat.size = Vector2(432, 58); lbl_chat.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label(ch, "Digite sua mensagem...", Vector2(14, 86), 13, Color(0.7, 0.7, 0.7))
	# joystick canto esquerdo (base + knob que segue o dedo)
	_round(hud, "", 0, 1, 40, -172, 160, -52, 60, Color(0.1, 0.1, 0.12, 0.45), 20)
	joy_knob = _round(hud, "✥", 0, 1, 72, -140, 128, -84, 28, Color(0.25, 0.22, 0.16, 0.9), 24)
	# acoes canto direito
	_round(hud, "⚔", 1, 1, -108, -116, -24, -32, 42, Color(0.35, 0.22, 0.08, 0.88), 40)
	_round(hud, "Fogo", 1, 1, -178, -154, -122, -98, 28, Color(0.75, 0.25, 0.08, 0.88), 15)
	_round(hud, "❄", 1, 1, -106, -182, -50, -126, 28, Color(0.15, 0.4, 0.85, 0.88), 28)
	_round(hud, "✚", 1, 1, -198, -98, -148, -48, 25, Color(0.7, 0.15, 0.2, 0.88), 26)
	_refresh_hud(true)

func _round(parent: Control, texto: String, ax: float, ay: float,
		ol: float, ot: float, orr: float, ob: float, raio: int, cor: Color, fonte_tam: int) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = cor
	sb.border_color = Color(0.9, 0.75, 0.45, 0.9); sb.set_border_width_all(2)
	sb.set_corner_radius_all(raio)
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	_anchor(p, ax, ay, ax, ay, ol, ot, orr, ob)
	if texto != "":
		var l := _label(p, texto, Vector2.ZERO, fonte_tam, Color.WHITE)
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return p

func _log(msg: String) -> void:
	# anti-spam: mesma mensagem nao repete em 6s (NPC/regiao/magia nivel)
	var agora := Time.get_ticks_msec()
	if agora - int(log_vistos.get(msg, -999999)) < 6000:
		return
	log_vistos[msg] = agora
	if log_vistos.size() > 80:
		log_vistos.clear()
	chat_log.append(msg)
	while chat_log.size() > 3:
		chat_log.remove_at(0)
	if lbl_chat:
		lbl_chat.text = "\n".join(chat_log)

func _refresh_hud(force := false) -> void:
	if not lbl_hp:
		return
	var j: Dictionary = sis.jogador
	bar_hp.size.x = 210.0 * clampf(
		float(int(j["hp"])) / float(maxi(1, int(j["hp_max"]))), 0.0, 1.0)
	bar_mp.size.x = 210.0 * clampf(
		float(int(j["mp"])) / float(maxi(1, int(j["mp_max"]))), 0.0, 1.0)
	if not force and hud_t > 0.0:
		return
	hud_t = 0.12
	lbl_nivel.text = "Lv. %d  H4YZ1N" % int(j["nivel"])
	lbl_hp.text = "%d / %d" % [int(j["hp"]), int(j["hp_max"])]
	lbl_mp.text = "%d / %d" % [int(j["mp"]), int(j["mp_max"])]
	lbl_top.text = "%d FPS · %s · (%d, %d, z%d)" % [Engine.get_frames_per_second(),
		MapaScript.BIOMA_NOME[maxi(cur_bioma, 0)], int(p_pos.x), int(p_pos.y), andar]
	lbl_mission.text = "%s\n\nCriaturas eliminadas: %d" % [
		sis.quest_atual(), int(j["kills"])]
	var sk_txt := ""
	for i in SistemasScript.SKILLS.size():
		sk_txt += "%s nv %d%s" % [SistemasScript.SKILLS[i],
			SistemasScript.nivel_por_xp(int(sis.skill_xp[i])),
			"\n" if i % 2 == 1 else "   "]
	lbl_skills.text = sk_txt
	lbl_equip.text = "Arma: %s (atk %d)\nArmadura: %s\nEscudo: %s (def %d)\nXP: %d" % [
		SistemasScript.nome_item(String(sis.equipamento.get("arma", ""))),
		sis.ataque_total(),
		SistemasScript.nome_item(String(sis.equipamento.get("armadura", ""))),
		SistemasScript.nome_item(String(sis.equipamento.get("escudo", ""))),
		sis.defesa_total(), int(j["xp"])]
	lbl_inv.text = "Pocao x%d   %d ouro\n%s" % [
		sis.mochila_contar("pocao_vida"), int(j["ouro"]), sis.resumo_mochila()]
	lbl_minimap.text = "Mapa 1024 · andar %d" % andar

# ---------- gameplay ----------
func _process(delta: float) -> void:
	if not pronto:
		return
	swing_t = maxf(0.0, swing_t - delta)
	acao_cd = maxf(0.0, acao_cd - delta)
	hud_t = maxf(0.0, hud_t - delta)
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): dir.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): dir.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): dir.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): dir.y += 1
	if joy.length() > 0.15:
		dir = joy
	if dir.length() > 0.01:
		dir = dir.normalized()
		facing = dir
		var vel := 6.4 if Input.is_key_pressed(KEY_SHIFT) else 4.6
		var antes := p_pos
		_mover(dir * vel * delta)
		sis.registrar_movimento(antes.distance_to(p_pos))
	cam = cam.lerp(p_pos, 1.0 - exp(-delta * 9.0))
	if cam.distance_to(p_pos) < 0.01:
		cam = p_pos
	_atualizar_bioma()
	_atualizar_chunks()
	_atualizar_grade_animada()
	# sistemas: IA/combate/regen/veneno/respawn + ataque automatico no alvo
	sis.definir_posicao_jogador(p_pos, andar)
	_processar_eventos(sis.atualizar(delta))
	_pegar_loot_perto()
	for ef in efeitos:
		ef["t"] = float(ef["t"]) - delta
	efeitos = efeitos.filter(func(e): return float(e["t"]) > 0.0)
	for num in numeros:
		num["t"] = float(num["t"]) - delta
	numeros = numeros.filter(func(n): return float(n["t"]) > 0.0)
	if Input.is_key_pressed(KEY_SPACE): _attack()
	if Input.is_key_pressed(KEY_1): _skill(0)
	if Input.is_key_pressed(KEY_2): _skill(1)
	if Input.is_key_pressed(KEY_3): _skill(2)
	if Input.is_key_pressed(KEY_Q): _potion()
	if Input.is_key_pressed(KEY_E): _talk()
	if Input.is_key_pressed(KEY_EQUAL) or Input.is_key_pressed(KEY_KP_ADD):
		tile_px = clampf(tile_px + delta * 22.0, 30.0, 58.0); grade_tile = Vector2i(-99, -99)
	if Input.is_key_pressed(KEY_MINUS) or Input.is_key_pressed(KEY_KP_SUBTRACT):
		tile_px = clampf(tile_px - delta * 22.0, 30.0, 58.0); grade_tile = Vector2i(-99, -99)
	minimap_t -= delta
	if minimap and minimap_t <= 0.0:
		minimap_t = 0.25
		_atualizar_minimapa_tex()
		minimap.queue_redraw()
	if tela:
		tela.queue_redraw()
	_refresh_hud()

func _livre(pos: Vector2) -> bool:
	# caixa do jogador (raio 0.30 tile) nos 4 cantos: agua/lava/parede bloqueiam
	for canto in [Vector2(-0.30, -0.30), Vector2(0.30, -0.30),
			Vector2(-0.30, 0.30), Vector2(0.30, 0.30)]:
		var t: Vector2 = pos + canto
		if not mapa.andavel(int(floor(t.x)), int(floor(t.y)), andar):
			return false
	return true

func _mover(delta_pos: Vector2) -> void:
	var novo := p_pos + Vector2(delta_pos.x, 0.0)
	if _livre(novo):
		p_pos = novo
	novo = p_pos + Vector2(0.0, delta_pos.y)
	if _livre(novo):
		p_pos = novo
	p_pos.x = clampf(p_pos.x, 1.5, MapaScript.LARGURA - 1.5)
	p_pos.y = clampf(p_pos.y, 1.5, MapaScript.ALTURA - 1.5)
	_checar_portal()

func _checar_portal() -> void:
	var tile := Vector2i(int(floor(p_pos.x)), int(floor(p_pos.y)))
	if tile == ultimo_tile:
		return
	ultimo_tile = tile
	var destino: Vector3i = mapa.portal_destino(tile.x, tile.y, andar)
	if destino.x < 0:
		portal_armado = true
		return
	if not portal_armado:
		return
	portal_armado = false
	andar = destino.z
	p_pos = Vector2(destino.x + 0.5, destino.y + 0.5)
	cam = p_pos
	ultimo_tile = Vector2i(destino.x, destino.y)
	chunk_centro = Vector3i(-99, -99, -99)
	grade_tile = Vector2i(-99, -99)
	cur_bioma = -1; cur_regiao = ""
	_atualizar_chunks(true)
	_atualizar_bioma(true)
	_log("Voce %s para o andar z%d (%s)." % [
		"desceu" if destino.z > 7 else "subiu", andar,
		MapaScript.BIOMA_NOME[maxi(cur_bioma, 0)]])
	_save()

func _regiao_de(b: int) -> String:
	# agrupa tiles: rua/arvore/parede nao sao "regiao nova" (era o spam)
	match b:
		13, 16, 17, 12, 24:
			return "Cidade"
		27, 26, 22:
			return ""  # estrada/ponte/arvore: mantem a regiao atual
		_:
			return MapaScript.BIOMA_NOME[b]

func _atualizar_bioma(force := false) -> void:
	var b: int = mapa.bioma_em(int(p_pos.x), int(p_pos.y), andar)
	cur_bioma = b
	var regiao := _regiao_de(b)
	if regiao == "" or (regiao == cur_regiao and not force):
		return
	cur_regiao = regiao
	var cidade: String = mapa.cidade_mais_perto(int(p_pos.x), int(p_pos.y)) if andar == 7 else ""
	_log("Regiao: %s%s (z%d)" % [regiao,
		" - " + cidade if cidade != "" and regiao != "Cidade" else "", andar])

func _processar_eventos(eventos: Array) -> void:
	for ev in eventos:
		match String(ev.get("tipo", "")):
			"monstro_ferido":
				var m: Dictionary = sis.monstro_por_uid(int(ev["uid"]))
				if not m.is_empty() and int(m["andar"]) == andar:
					numeros.append({"pos": m["pos"], "t": 0.9,
						"texto": "%d" % int(ev["dano"]),
						"cor": Color(1, 0.9, 0.4)})
			"monstro_morreu":
				_log("Derrotou %s! +%d XP. Loot no corpo — chegue perto." % [
					String(ev["nome"]), int(ev["xp"])])
				_save()
			"jogador_ferido":
				numeros.append({"pos": p_pos, "t": 0.9,
					"texto": "-%d" % int(ev["dano"]),
					"cor": Color(1, 0.35, 0.3)})
			"monstro_magia":
				efeitos.append({"pos": p_pos, "t": 0.45, "raio": 1.4,
					"cor": Color(0.75, 0.4, 1.0)})
			"ajuda_chamada":
				_log("A criatura chamou ajuda!")
			"jogador_morreu":
				andar = 7
				p_pos = Vector2(MapaScript.SPAWN.x + 0.5,
					MapaScript.SPAWN.z + 0.5)
				cam = p_pos; cur_bioma = -1; cur_regiao = ""
				chunk_centro = Vector3i(-99, -99, -99)
				grade_tile = Vector2i(-99, -99)
				sis.definir_posicao_jogador(p_pos, andar)
				_atualizar_chunks(true)
				_log("Voce caiu e renasceu na Capital (-%d XP, -%d ouro)." % [
					int(ev["perda_xp"]), int(ev["perda_ouro"])])
				_save()

func _pegar_loot_perto() -> void:
	# corpo com loot: encostou, pegou (peso/slots do sistemas mandam;
	# moeda vira ouro direto la dentro). O que nao couber fica no corpo.
	var i: int = sis.corpos.size() - 1
	while i >= 0:
		var corpo: Dictionary = sis.corpos[i]
		if int(corpo["andar"]) == andar \
				and (corpo["pos"] as Vector2).distance_to(p_pos) < 1.3:
			var antes: Array = (corpo["itens"] as Array).duplicate(true)
			var resto: Array = sis.pegar_loot_corpo(i)
			var ganhos: Array[String] = []
			for item in antes:
				var sobrou := 0
				for r in resto:
					if String(r[0]) == String(item[0]):
						sobrou = int(r[1])
				var q := int(item[1]) - sobrou
				if q > 0:
					ganhos.append("%s x%d" % [
						SistemasScript.nome_item(String(item[0])), q])
			if not ganhos.is_empty():
				_log("Loot: " + ", ".join(ganhos))
				_save()
			elif not resto.is_empty() and acao_cd <= 0.0:
				acao_cd = 2.0
				_log("Mochila cheia/pesada: loot ficou no corpo.")
		i -= 1

func _monstro_mais_perto(max_dist: float) -> Dictionary:
	var best := {}; var bd := max_dist
	for m in sis.monstros_ativos:
		if String(m["estado"]) == "morto" or int(m["andar"]) != andar:
			continue
		var d: float = (m["pos"] as Vector2).distance_to(p_pos)
		if d < bd:
			bd = d; best = m
	return best

func _attack() -> void:
	# marca o alvo (classico: ataque automatico continua no tick do
	# sistemas) e bate na hora se o cooldown/alcance deixar
	var m := _monstro_mais_perto(8.0)
	if m.is_empty():
		sis.definir_alvo(-1)
		swing_t = 0.22
		return
	sis.definir_alvo(int(m["uid"]))
	facing = ((m["pos"] as Vector2) - p_pos).normalized()
	swing_t = 0.22
	var r: Dictionary = sis.atacar_alvo()
	_processar_eventos(r.get("eventos", []))
	if not bool(r.get("ok", false)) and String(r.get("motivo", "")) == "longe":
		_log("Alvo: %s — chegue perto pra bater." % String(m["nome"]))

func _skill(i: int) -> void:
	if acao_cd > 0.0:
		return
	acao_cd = 0.35
	var magia_id: String = MAGIAS_BOTAO[i]
	var def: Dictionary = SistemasScript.magia_def(magia_id)
	var m: Dictionary = sis.monstro_por_uid(sis.alvo_uid)
	if m.is_empty():
		m = _monstro_mais_perto(8.0)
		if not m.is_empty():
			sis.definir_alvo(int(m["uid"]))
	var r: Dictionary = sis.usar_magia(magia_id,
		int(m["uid"]) if not m.is_empty() else -1)
	_processar_eventos(r.get("eventos", []))
	if bool(r.get("ok", false)):
		efeitos.append({"pos": m["pos"] if not m.is_empty() else p_pos,
			"t": 0.45, "raio": 2.2 if i == 0 else 1.4,
			"cor": [Color(1, 0.45, 0.1), Color(0.5, 0.8, 1),
				Color(0.4, 1, 0.5)][i]})
		_log("%s!" % String(def["nome"]))
	else:
		match String(r.get("motivo", "")):
			"nivel_baixo":
				_log("%s exige nivel %d (voce: %d)." % [String(def["nome"]),
					int(r["nivel_min"]), int(sis.jogador["nivel"])])
			"sem_mana":
				_log("Sem mana pra %s." % String(def["nome"]))
			"sem_alvo":
				_log("%s: nenhum alvo perto." % String(def["nome"]))
			"cooldown":
				pass
			_:
				_log("%s nao saiu (%s)." % [String(def["nome"]),
					String(r.get("motivo", "?"))])

func _potion() -> void:
	if acao_cd > 0.0:
		return
	acao_cd = 0.35
	var r: Dictionary = sis.usar_item("pocao_vida")
	if bool(r.get("ok", false)):
		_log("Pocao usada (+%d HP). Restam %d." % [int(r["cura"]),
			sis.mochila_contar("pocao_vida")])
	elif String(r.get("motivo", "")) == "sem_item":
		_log("Sem pocao de vida. Comerciante da Capital vende.")

func _talk() -> void:
	if acao_cd > 0.0 or andar != 7:
		return
	for n in npcs:
		if int(n["andar"]) != andar \
				or (n["pos"] as Vector2).distance_to(p_pos) >= 2.4:
			continue
		acao_cd = 0.4
		var npc_id := String(n["id"])
		if npc_id == "guarda":
			_log("Guarda: a cidade esta segura. Fora dos muros, cuidado.")
			return
		var def: Dictionary = SistemasScript.npc_def(npc_id)
		# quest deste NPC: entregar pronta > aceitar disponivel
		for q in sis.quests_da_cidade(String(def["cidade"])):
			if String(q["npc"]) != npc_id:
				continue
			var qid := String(q["id"])
			if sis.estado_quest(qid) == "ativa":
				var entrega: Dictionary = sis.entregar_quest(qid)
				if bool(entrega.get("ok", false)):
					_log("Quest entregue: %s (+%d ouro +%d XP, ja creditados)"
						% [String(entrega["titulo"]), int(entrega["ouro"]),
						int(entrega["xp"])])
				else:
					_log("%s: %s (%d/%d)." % [String(def["nome"]),
						String(q["titulo"]), sis.progresso_quest(qid),
						int(q["qtd"])])
				_save()
				return
			if sis.estado_quest(qid) == "disponivel":
				var aceita: Dictionary = sis.aceitar_quest(qid)
				if bool(aceita.get("ok", false)):
					_log("Quest aceita: %s — %s" % [String(q["titulo"]),
						String(q["descricao"])])
				else:
					_log("%s: %s (nivel %d)." % [String(def["nome"]),
						String(q["titulo"]), int(q["nivel_min"])])
				_save()
				return
		# trade: vende o loot; sem loot, compra a 1a pocao do catalogo
		var ganho: int = sis.vender_loot(npc_id)
		if ganho > 0:
			_log("%s comprou seu loot (+%d ouro, ja creditado)." % [
				String(def["nome"]), ganho])
			_save()
			return
		for item in sis.catalogo_npc(npc_id):
			if String(item["id"]) in ["pocao_vida", "pocao_mana", "pao"]:
				var compra: Dictionary = sis.comprar(
					npc_id, String(item["id"]), 1)
				if bool(compra.get("ok", false)):
					_log("%s: %s vendido (-%d ouro)." % [String(def["nome"]),
						String(item["nome"]), int(compra["total"])])
				else:
					_log("%s: %s custa %d de ouro. %s" % [String(def["nome"]),
						String(item["nome"]), int(item["preco"]),
						String(def["fala"])])
				_save()
				return
		_log("%s: %s" % [String(def["nome"]), String(def["fala"])])
		return

func _unhandled_input
(event: InputEvent) -> void:
	var vp := get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			if t.position.x < vp.x * 0.32 and t.position.y > vp.y * 0.45:
				joy_id = t.index; joy_origin = t.position
			elif t.position.x > vp.x * 0.86 and t.position.y > vp.y * 0.72:
				_attack()
			elif t.position.x > vp.x * 0.80 and t.position.y > vp.y * 0.62:
				_skill(0)
			elif t.position.x > vp.x * 0.74 and t.position.y > vp.y * 0.80:
				_potion()
			else:
				var tile_toque := cam + (t.position - vp * 0.5) / tile_px
				var alvo_toque := {}
				var bd := 1.6
				for m in sis.monstros_ativos:
					if String(m["estado"]) == "morto" \
							or int(m["andar"]) != andar:
						continue
					var d: float = (m["pos"] as Vector2).distance_to(tile_toque)
					if d < bd:
						bd = d; alvo_toque = m
				if not alvo_toque.is_empty():
					sis.definir_alvo(int(alvo_toque["uid"]))
					_log("Alvo: %s (HP %d/%d)" % [String(alvo_toque["nome"]),
						int(alvo_toque["hp"]), int(alvo_toque["hp_max"])])
				else:
					_talk()
		elif t.index == joy_id:
			joy_id = -1; joy = Vector2.ZERO
			_mover_knob(Vector2.ZERO)
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == joy_id:
			joy = ((d.position - joy_origin) / 70.0).limit_length(1.0)
			_mover_knob(joy)

func _mover_knob(v: Vector2) -> void:
	if joy_knob:
		joy_knob.offset_left = 72.0 + v.x * 30.0
		joy_knob.offset_right = 128.0 + v.x * 30.0
		joy_knob.offset_top = -140.0 + v.y * 30.0
		joy_knob.offset_bottom = -84.0 + v.y * 30.0

# ---------- save ----------
# Formato novo: {"sis": sis.serializar(), "x", "y", "andar"} — ouro/XP/HP/
# mochila/quests/skills vivem no sistemas. Save antigo (level/gold/...)
# migra uma vez no _load_save.
func _save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"sis": sis.serializar(),
			"x": p_pos.x, "y": p_pos.y, "andar": andar}))

func _load_save() -> void:
	p_pos = Vector2(MapaScript.SPAWN.x + 0.5, MapaScript.SPAWN.z + 0.5)
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if not (data is Dictionary):
		return
	if data.get("sis") is Dictionary:
		sis.desserializar(data["sis"])
	elif data.has("level"):
		# migracao do save pre-integracao (sistemas2048/main antigo)
		var nivel_antigo := int(data.get("level", 1))
		var xp_total := SistemasScript.xp_total_para_nivel_jogador(
			nivel_antigo) + int(data.get("xp", 0))
		sis.desserializar({"jogador": {"xp": xp_total,
			"ouro": int(data.get("gold", 100)),
			"kills": int(data.get("kills", 0))},
			"quests_feitas": data.get("quests_feitas", []),
			"skill_xp": data.get("skill_xp", [0, 0, 0, 0, 0, 0, 0])})
		if data.get("mochila") is Array:
			for slot in data["mochila"]:
				if slot is Dictionary \
						and SistemasScript.ITENS.has(String(slot.get("id", ""))):
					sis.mochila_adicionar_parcial(
						String(slot["id"]), int(slot.get("qtd", 1)))
		sis.mochila_adicionar_parcial("pocao_vida",
			maxi(0, int(data.get("potions", 0))))
	andar = clampi(int(data.get("andar", 7)), 0, 15)
	var sx := float(data.get("x", p_pos.x))
	var sy := float(data.get("y", p_pos.y))
	if mapa.andavel(int(sx), int(sy), andar):
		p_pos = Vector2(sx, sy)
	else:
		andar = 7
		p_pos = Vector2(MapaScript.SPAWN.x + 0.5, MapaScript.SPAWN.z + 0.5)

# ---------- prova (screenshot/dump sob demanda, nao roda no jogo normal) ----------
# godot --path . --rendering-driver opengl3 -- --prova=/tmp/x.png --prova-pos=512,528,7
func _prova_se_pedido() -> void:
	var pos_arg := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--prova="):
			prova_path = arg.trim_prefix("--prova=")
		elif arg.begins_with("--prova-pos="):
			pos_arg = arg.trim_prefix("--prova-pos=")
	if prova_path == "":
		return
	if pos_arg != "":
		var p := pos_arg.split(",")
		andar = clampi(int(p[2]), 0, 15)
		p_pos = Vector2(float(p[0]) + 0.5, float(p[1]) + 0.5)
		cam = p_pos; cur_bioma = -1; cur_regiao = ""
		sis.definir_posicao_jogador(p_pos, andar)
		chunk_centro = Vector3i(-99, -99, -99); grade_tile = Vector2i(-99, -99)
		_atualizar_chunks(true); _atualizar_bioma(true)
	for i in 90:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(prova_path)
	var centro := img.get_pixel(img.get_width() / 2, img.get_height() / 2)
	print("PROVA png=", prova_path, " err=", err, " tamanho=", img.get_size(),
		" pixel_centro=", centro, " andar=", andar, " pos=", p_pos,
		" bioma=", MapaScript.BIOMA_NOME[maxi(cur_bioma, 0)],
		" chunks=", chunks.size(), " monstros=", sis.monstros_ativos.size(),
		" npcs=", npcs.size(), " sprites_monstro=", sprites_monstro.size(),
		" nivel=", int(sis.jogador["nivel"]), " ouro=", int(sis.jogador["ouro"]))
	get_tree().quit(0 if err == OK else 1)
