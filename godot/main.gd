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
## NPCs vem de sis.npcs_da_cidade() nas 18 cidades; hunts do mapa1024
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
const IconesItensScript := preload("res://icones_itens.gd")
const OnlineScript := preload("res://online.gd")  # v19 cliente online
const LanScript := preload("res://lan.gd")  # v20 mundo LAN nome/ID
const SAVE_PATH := "user://h4miragem_godot_save_1024.json"
const CHUNK_TILES := 32
const TILE_TEX := 32
# hunt do mapa1024 (mesma ordem de MapaScript.HUNTS) -> hunt do sistemas1024
const HUNT_SIS := ["floresta", "floresta", "floresta", "deserto", "pantano",
	"vulcao", "neve", "cavernas", "cavernas", "cavernas", "masmorras",
	"masmorras", "catacumbas", "cristal", "lava", "fundo",
	"floresta", "floresta", "floresta", "neve", "floresta", "deserto",
	"floresta"]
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

class MapaGrande extends Control:
	var jogo = null
	func _draw() -> void:
		if jogo:
			jogo._desenhar_mapa_grande(self)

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
var sprites_decor := {}   # nome -> Texture2D (Blender: decor/props/casa/interior)
var glow_tex: Texture2D
var chunks := {}          # "z_cx_cy" -> ImageTexture
var chunks_ordem: Array[String] = []
var chunk_centro := Vector3i(-99, -99, -99)
var tiles_animados: Array = []  # [Vector2i, bioma] agua/lava visiveis
var grade_tile := Vector2i(-99, -99)

var joy := Vector2.ZERO; var joy_id := -1; var joy_origin := Vector2.ZERO
var joy_knob: Panel
var chat_log: Array[String] = ["H4: H4 Miragem - mapa 1024x1024, 16 andares.",
	"H4: Capital Miragem - fale com a Ancia Luma (E), cace fora da praca.",
	"H4: Segure um item p/ inspecionar; arraste p/ o chao p/ dropar."]
var lbl_hp: Label; var lbl_mp: Label; var lbl_top: Label; var lbl_mission: Label
var lbl_nivel: Label
var lbl_chat: Label; var lbl_inv: Label; var lbl_skills: Label; var lbl_equip: Label
var lbl_minimap: Label
var bar_hp: ColorRect; var bar_mp: ColorRect; var bar_xp: ColorRect
var lbl_xp: Label; var lbl_ouro: Label; var lbl_battle: Label
var inv_slots: Array = []       # [{icon, qty, nome}]
var equip_slots := {}           # slot -> {icon, nome}
var skill_rows: Array = []      # [{bar, lbl}]
var battle_rows: Array = []     # [{lbl, bar}]
var lbl_btn_pocao: Label; var lbl_btn_pao: Label
var inv_assinatura := ""
var icones_extra := {}
var roof_tex: Texture2D; var wall_tex: Texture2D
var decor_cache: Array = []
var decor_tile := Vector2i(-99, -99)
var npc_t := 0.0
var hud_t := 0.0; var minimap_t := 0.0
var minimap_tex: Texture2D
var minimap_centro := Vector3i(-999, -999, -999)
# minimapa detalhado v10.3: tiles reais assados 4px/tile, zoom +/-
const MINIMAP_ZOOMS := [36, 56, 88, 140]  # tiles na largura
var minimap_zoom := 1
var mapa_aberto := false
var mapa_grande: MapaGrande
var mapa_overlay: Control
var mapa_tex: Texture2D
var mapa_centro := Vector2.ZERO  # centro (tiles) do mapa grande assado
const MAPA_SPANS := [140, 220, 340, 520, 1024]  # ultimo = continente inteiro
const MAPA_STEPS := [1, 2, 2, 3, 6]  # amostragem do bake (v14.1: rapido)
var mapa_span := 1  # abre zoomado no jogador: da pra ARRASTAR (pan) e marcar
var mapa_andar := 7  # andar mostrado no mapa grande (botoes z-/z+)
var marcadores: Array = []  # [{x,y,z,nome}] marcadores do jogador (salvos)
var mapa_arrastando := false
var mapa_drag_ini := Vector2.ZERO
var mapa_centro_ini := Vector2.ZERO
var mapa_moveu := 0.0
var mapa_bake_centro := Vector2(-9999, -9999)
var lbl_mapa_titulo: Label
# v14.1: bake em FATIAS por frame + cache — abrir/zoom/z nao travam mais
# a thread principal (antes: 3,3s abrindo, 8-30s no zoom = botoes mortos).
var mapa_tex_centro := Vector2(-9999, -9999)  # o que a textura atual mostra
var mapa_tex_span := 0
var mapa_tex_andar := -1
var mapa_cache := {}        # chave -> {tex, centro, span, andar}
var mapa_cache_ordem: Array[String] = []
var mapa_bake_gen := 0      # invalida bake velho quando pede outro
var mapa_carregando := false
var bake_img: Image
var bake_params := {}
var bake_linha := 0
var mapa_sujo := true       # redraw do mapa so quando muda (nao todo frame)
var mapa_redraw_t := 0.0
var mapa_quest_cache := {}
var mapa_vivos_cache := {}  # nome da hunt -> vivos (atualiza 1x/s)
# v15: camada BASE do andar inteiro (256x256, amostra step4, 1px) assada
# em fatias em background desde o inicio (z7 -> andar atual -> resto).
# O mapa grande desenha a base SEMPRE cobrindo todo o retangulo (crop
# centro/span) e o detalhe por cima so quando pronto e alinhado: nunca
# fundo preto, nunca textura velha deslocada (bug do video v14.1).
const MAPA_BASE_TAM := 256
const MAPA_BASE_STEP := 4
var mapa_base_tex := {}       # z -> Texture2D (andar inteiro, 256px)
var mapa_base_grossa := {}    # z -> Texture2D 64px instantanea (anti-solido)
var mapa_base_cor := {}       # z -> Color media do andar (fundo sem base)
var mapa_base_tempo_ms := {}  # z -> ms ativos de bake (medicao)
var base_bake_z := -1
var base_bake_img: Image
var base_bake_linha := 0
var base_bake_coluna := 0  # fatia fina: 1 linha inteira = ~9ms de bioma_em
var base_bake_ativo_usec := 0
var base_prioritaria := -1    # andar aberto no mapa sem base: fura a fila
var prova_path := ""
# v10.4: animacao de andar/ataque/dano/morte/idle + climas por bioma/hora
var anim := {}        # chave -> {pos_ant, fase, dir, andando, ataque_t, dano_t}
var mortes: Array = []  # {pos, tex, t, escala, tint} animacao de morte
var hora_jogo := 10.0   # 0..24, dia inteiro em ~10 min reais
var clima := "limpo"    # limpo/chuva/neve/areia/cinzas/neblina
var clima_forcado := "" # prova/teste
var particulas: Array = []  # {pos(tela), vel, tam, fase} clima na tela
# v11: vocacao/loja/casa/guild/party/audio/sprites frame a frame
var sprites_monstro_b := {}
var frames_jogador := {}
var audio_sfx := {}
var musica_player: AudioStreamPlayer
var musica_atual := ""
var nivel_visto := 1
var party_pos := {}      # companheiro_id -> Vector2 (segue o jogador)
var party_cd := 0.0
var loja_overlay: Control
var loja_npc := ""
var loja_lista: VBoxContainer
var loja_titulo: Label
var loja_qtd := 1
var menu_overlay: Control
var menu_texto: Label
var vocacao_overlay: Control
# v16: pause/config/HUD/analogico (Felipe: pause, qualidade, modificar
# HUD, analogico bugando). cfg persiste no save (chave "config").
var pausado := false
var pause_overlay: Control
var cfg := {"qualidade": 1, "hud_escala": 1.0, "hud_opacidade": 1.0,
	"vol_som": 1.0, "vol_musica": 1.0,
	"mostrar_missoes": true, "mostrar_battle": true, "mostrar_chat": true,
	"mostrar_acoes": true, "mostrar_painel": true, "joy_tamanho": 1.0,
	"joy_opacidade": 0.9, "joy_fixo": true, "som": true, "musica": true,
	"servidor_url": "", "online_token": "", "online_personagem": {},
	"lan_nick": "", "lan_mundo_nome": "", "lan_modo": "pve", "lan_id": ""}
var cfg_labels := {}
var hud_root: Control
var hud_dir: Panel
var hud_ms: Panel
var hud_bt: Panel
var hud_chat: Panel
var hud_acoes: HBoxContainer
var btn_menu_hud: Button
var btn_pause_hud: Button
var btn_montaria_hud: Button
var boss_bar: Panel
var boss_bar_fill: ColorRect
var boss_bar_lbl: Label
var lbl_objetivo: Label
var tremor := 0.0
var tremor_offset := Vector2.ZERO
var passo_t := 0.0
var portal_especial_armado := true
var joy_base: Panel
const JOY_CENTRO := Vector2(94, -106)  # hud coords, ancora canto inf. esq.
var joy_centro_atual := JOY_CENTRO
var icones_itens = null  # v16: modelo unico por item (icones_itens.gd)
# v17: segurar inspeciona (descricao), segurar+arrastar p/ chao dropa;
# na loja do NPC segurar o item inspeciona sem comprar.
const HOLD_ITEM_MS := 350
const DRAG_ITEM_PX := 18.0
var insp_overlay: Control
var insp_icon: TextureRect
var insp_titulo: Label
var insp_texto: Label
var insp_rodape: Label
var drag_ghost: Panel
var drag_ghost_icon: TextureRect
var drag_ghost_lbl: Label
var hold_item := {}  # {origem,chave,item_id,qtd,inicio_ms,pos_ini,estado}
# v17.1: janela da mochila/sacola (abrir, guardar, retirar, equipar, dropar)
var cont_overlay: Control
var cont_titulo: Label
var cont_info: Label
var cont_slots: Array = []
var cont_inv_slots: Array = []
var cont_btn_equipar: Button
var cont_ref := {}  # {origem: inventario|equip, idx, item_id}
# v19 online: cliente (online.gd), telas e estado visual. Sem
# cfg["servidor_url"]/token = offline v18, nada muda.
var online = null
var online_overlay: Control
var painel_online_overlay: Control
var perfil_overlay: Control
var nick_jogador := "H4YZ1N"
var tint_jogador := Color.WHITE
var alvo_remoto: Dictionary = {}
var dano_por_uid := {}  # uid -> dano meu no inimigo (party XP online)
var chat_input: LineEdit
var on_campos := {}
var on_status: Label
var on_pers_status: Label
var on_criar_status: Label
var on_lista_personagens: VBoxContainer
var on_painel_login: Panel
var on_painel_personagens: Panel
var on_painel_criar: Panel
var criar_sel := {"mundo": "pve", "classe": "cavaleiro",
	"cor_cabelo": "2e2a26", "cor_roupa": "2e6e8a",
	"cor_calca": "3a3a42", "estilo": "classico"}
var painel_aba := "amigos"
var painel_lista: VBoxContainer
var painel_titulo: Label
var painel_status: Label
var painel_campos := {}
var painel_valores := {}
var troca_item_idx := 0
var leilao_item_idx := 0
var perfil_atual: Dictionary = {}
# v20 LAN: mundo nome/ID, amigo entra pelo mesmo Wi-Fi
var lan = null
var lan_overlay: Control
var lan_campos := {}
var lan_status: Label
var lan_info: Label
var lan_lista: VBoxContainer
var lan_modo_sel := "pve"
var btn_lan_hud: Button
var perfil_texto: Label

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
	_iniciar_online()
	sis.definir_posicao_jogador(p_pos, andar)
	cam = p_pos
	_show_loading()
	await get_tree().process_frame
	await get_tree().process_frame
	_gerar_tiles()
	_gerar_sprites()
	_carregar_assets_pixel()
	_gerar_icones_extra()
	roof_tex = ImageTexture.create_from_image(tile_imgs[12][0])
	wall_tex = ImageTexture.create_from_image(tile_imgs[16][1])
	_build_world()
	_build_hud()
	_iniciar_audio()
	_aplicar_config()
	nivel_visto = int(sis.jogador["nivel"])
	var eh_prova := false
	var sem_online := DisplayServer.get_name() == "headless"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--prova"):
			eh_prova = true
		if arg == "--sem-online":
			sem_online = true
	if eh_prova or sem_online:
		# prova/teste: fluxo v18 (vocacao direto), sem tela de login
		if sis.vocacao == "" and not eh_prova:
			_abrir_vocacao()
	else:
		_abrir_login_online()  # v19: login antes da vocacao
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
	# frame a frame: alterna A/B pelo passo da animacao do monstro
	var a := _anim_estado("mon_%d" % int(m.get("uid", 0)))
	if bool(a.get("andando", false)) and int(float(a.get("fase", 0.0)) / (PI * 0.5)) % 2 == 1 \
			and sprites_monstro_b.has(id):
		return sprites_monstro_b[id]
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
					img.resize(TILE_TEX, TILE_TEX, Image.INTERPOLATE_BILINEAR)  # tile Blender 128px
				img.convert(Image.FORMAT_RGBA8)
				if TILE_TINT.has(b):
					_escurecer(img, float(TILE_TINT[b]))
				imgs.append(img)
		if not imgs.is_empty():
			tile_imgs[b] = [imgs[0], imgs[imgs.size() - 1],
				imgs[0], imgs[imgs.size() - 1]]
	# arvore (22): tile Blender proprio; procedural so se faltar no manifest
	if tiles.has("1") and tile_imgs.has(22) and not tiles.has("22"):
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
			["icones", icones], ["monstros_frame_b", sprites_monstro_b],
			["jogador_frames", frames_jogador], ["decor", sprites_decor]]:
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


func _icone_shape(cor: Color, forma: String) -> Texture2D:
	var img := Image.create(48, 48, false, Image.FORMAT_RGBA8)
	match forma:
		"pao":
			for y in range(16, 34):
				for x in range(8, 40):
					var d := Vector2((x - 24) / 16.0, (y - 25) / 9.0).length()
					if d <= 1.0:
						img.set_pixel(x, y, cor.darkened(d * 0.35))
			for i in 3:
				_ret(img, 15 + i * 8, 19, 2, 7, cor.darkened(0.45))
		"armadura":
			_ret(img, 14, 10, 20, 24, cor)
			_ret(img, 8, 12, 7, 14, cor.darkened(0.2))
			_ret(img, 33, 12, 7, 14, cor.darkened(0.2))
			_ret(img, 14, 10, 20, 4, cor.lightened(0.25))
			_ret(img, 22, 14, 4, 20, cor.darkened(0.3))
		"pele":
			_disco(img, 24, 24, 15, cor)
			_disco(img, 17, 18, 8, cor.lightened(0.18))
			_disco(img, 31, 30, 7, cor.darkened(0.18))
		"cristal":
			for j in 26:
				_ret(img, 20 + j / 6, 38 - j, 7 - j / 6, 2, cor)
			_ret(img, 23, 12, 2, 24, Color.WHITE)
		"osso":
			_ret(img, 13, 21, 22, 6, cor)
			_disco(img, 13, 20, 5, cor); _disco(img, 13, 28, 5, cor)
			_disco(img, 35, 20, 5, cor); _disco(img, 35, 28, 5, cor)
		"machado":
			_ret(img, 22, 12, 4, 28, Color(0.45, 0.30, 0.16))
			_disco(img, 31, 16, 9, cor)
			_ret(img, 22, 8, 10, 16, cor)
		"arco":
			for j in 30:
				var t := float(j) / 29.0
				var x := 16 + int(sin(t * PI) * 10.0)
				_ret(img, x, 8 + j, 3, 2, cor)
			_ret(img, 16, 8, 1, 32, Color(0.9, 0.9, 0.85))
		"flecha":
			_ret(img, 10, 34, 26, 3, cor)
			_ret(img, 33, 30, 8, 4, Color(0.75, 0.75, 0.78))
			_ret(img, 8, 29, 7, 4, Color(0.85, 0.3, 0.25))
			_ret(img, 8, 36, 7, 4, Color(0.85, 0.3, 0.25))
		"capacete":
			_disco(img, 24, 26, 15, cor)
			_ret(img, 9, 26, 30, 12, Color(0, 0, 0, 0))
			_ret(img, 8, 24, 32, 5, cor.darkened(0.25))
			_ret(img, 21, 8, 6, 12, cor.lightened(0.30))
			_ret(img, 14, 32, 20, 4, cor.darkened(0.40))
		"calca":
			_ret(img, 14, 8, 20, 8, cor.darkened(0.25))
			_ret(img, 14, 16, 9, 24, cor)
			_ret(img, 25, 16, 9, 24, cor.darkened(0.12))
			_ret(img, 14, 37, 9, 4, cor.lightened(0.25))
			_ret(img, 25, 37, 9, 4, cor.lightened(0.25))
		"bota":
			_ret(img, 16, 8, 13, 24, cor)
			_ret(img, 16, 30, 24, 9, cor.darkened(0.15))
			_ret(img, 14, 38, 28, 4, cor.darkened(0.45))
			_ret(img, 16, 8, 13, 5, cor.lightened(0.25))
		"anel":
			_disco(img, 24, 29, 13, cor)
			_disco(img, 24, 29, 8, Color(0, 0, 0, 0))
			_disco(img, 24, 13, 7, cor.lightened(0.35))
			_disco(img, 22, 11, 3, Color.WHITE)
		"livro":
			_ret(img, 12, 8, 25, 33, cor)
			_ret(img, 16, 12, 17, 25, Color(0.94, 0.90, 0.78))
			_ret(img, 12, 8, 5, 33, cor.darkened(0.35))
			for i in 4:
				_ret(img, 20, 17 + i * 6, 10, 2, cor.darkened(0.2))
		"bebida":
			_ret(img, 19, 6, 10, 8, cor.darkened(0.3))
			_ret(img, 15, 14, 18, 27, cor)
			_ret(img, 18, 20, 12, 14, cor.lightened(0.35))
			_ret(img, 20, 8, 3, 30, Color(1, 1, 1, 0.55))
		"ferramenta":
			_ret(img, 21, 18, 6, 24, Color(0.45, 0.30, 0.16))
			_ret(img, 10, 8, 28, 9, cor)
			_ret(img, 10, 8, 7, 14, cor.darkened(0.25))
		"chave":
			_disco(img, 16, 16, 9, cor)
			_disco(img, 16, 16, 4, Color(0, 0, 0, 0))
			_ret(img, 21, 21, 19, 5, cor)
			_ret(img, 32, 26, 5, 8, cor)
			_ret(img, 38, 26, 4, 6, cor)
		"decoracao":
			_ret(img, 10, 30, 28, 5, cor.darkened(0.3))
			_disco(img, 24, 20, 11, cor)
			_disco(img, 19, 15, 4, cor.lightened(0.4))
			_ret(img, 21, 30, 6, 8, cor.darkened(0.2))
		"addon":
			_disco(img, 24, 24, 15, cor)
			_disco(img, 24, 24, 9, cor.lightened(0.3))
			_ret(img, 22, 6, 4, 36, cor.darkened(0.25))
			_ret(img, 6, 22, 36, 4, cor.darkened(0.25))
		"imbuement":
			_disco(img, 24, 24, 14, cor)
			_disco(img, 24, 24, 8, cor.lightened(0.45))
			_disco(img, 19, 18, 3, Color.WHITE)
			_ret(img, 23, 4, 2, 8, cor.lightened(0.3))
			_ret(img, 23, 36, 2, 8, cor.lightened(0.3))
		_:
			_disco(img, 24, 24, 14, cor)
			_disco(img, 19, 19, 6, cor.lightened(0.3))
	return ImageTexture.create_from_image(img)

func _gerar_icones_extra() -> void:
	icones_extra = {
		"pao": _icone_shape(Color(0.85, 0.62, 0.32), "pao"),
		"carne_assada": _icone_shape(Color(0.72, 0.32, 0.22), "pao"),
		"armadura": _icone_shape(Color(0.55, 0.58, 0.65), "armadura"),
		"tunica": _icone_shape(Color(0.45, 0.55, 0.85), "armadura"),
		"pele": _icone_shape(Color(0.55, 0.42, 0.30), "pele"),
		"cristal": _icone_shape(Color(0.55, 0.85, 1.0), "cristal"),
		"osso": _icone_shape(Color(0.92, 0.89, 0.80), "osso"),
		"machado": _icone_shape(Color(0.72, 0.74, 0.78), "machado"),
		"arco": _icone_shape(Color(0.50, 0.34, 0.18), "arco"),
		"flecha": _icone_shape(Color(0.60, 0.42, 0.24), "flecha"),
		"generico": _icone_shape(Color(0.65, 0.55, 0.40), "generico"),
		# v15: tipos gerados cat_* (icone procedural por categoria)
		"capacete": _icone_shape(Color(0.72, 0.62, 0.35), "capacete"),
		"calca": _icone_shape(Color(0.38, 0.45, 0.68), "calca"),
		"bota": _icone_shape(Color(0.48, 0.32, 0.18), "bota"),
		"anel": _icone_shape(Color(0.95, 0.78, 0.25), "anel"),
		"livro_magia": _icone_shape(Color(0.45, 0.25, 0.75), "livro"),
		"livro": _icone_shape(Color(0.55, 0.35, 0.20), "livro"),
		"comida": _icone_shape(Color(0.80, 0.50, 0.25), "pao"),
		"bebida": _icone_shape(Color(0.30, 0.65, 0.85), "bebida"),
		"ferramenta": _icone_shape(Color(0.65, 0.68, 0.72), "ferramenta"),
		"chave": _icone_shape(Color(0.95, 0.80, 0.30), "chave"),
		"decoracao": _icone_shape(Color(0.75, 0.45, 0.65), "decoracao"),
		"addon": _icone_shape(Color(0.85, 0.55, 0.20), "addon"),
		"imbuement": _icone_shape(Color(0.55, 0.35, 0.95), "imbuement"),
	}

func _icon_item(id: String) -> Texture2D:
	# v16: cada item com modelo proprio (forma da base + cor do material
	# + detalhe do id + tier), nao mais 1 imagem por categoria.
	if id == "":
		return null
	if icones_itens == null:
		icones_itens = IconesItensScript.new()
	return icones_itens.icone(id, SistemasScript.item_def(id))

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
	_povoar_bosses()

func _sprite_do_npc(npc_id: String) -> Texture2D:
	if sprites_npc.has(npc_id):
		return sprites_npc[npc_id]
	# NPC novo sem sprite proprio: arquétipo da profissao (pixel-art igual)
	var prof := String(SistemasScript.npc_def(npc_id).get("profissao", ""))
	var arq := {"Ferreiro": "ferreiro_capital", "Ferreira": "ferreira_vulcao",
		"Mercador": "comerciante_capital", "Mercadora": "mercadora_rio",
		"Cacador": "guia_floresta", "Cacadora": "cacadora_neve",
		"Guia": "guia_floresta", "Prefeita": "ancia_luma",
		"Capita do Porto": "capitao_costa", "Capitao do Porto": "capitao_costa",
		"Pescadora": "pescador_porto", "Alquimista": "alquimista_pantano"}
	return sprites_npc.get(String(arq.get(prof, "")), sprite_npc)

# v15: cidades subterraneas z8-15. Interface combinada:
# MapaScript.CIDADES_SUBTERRANEAS = [[nome, x, y, z, raio], ...].
# Guarda: se a constante ainda nao existir (frente paralela), usa a
# lista combinada abaixo — NPCs/mapa nao quebram nem somem.
const CIDADES_SUB_FALLBACK := [
	["Cidade das Cavernas", 430, 530, 8, 30],
	["Vila da Pedra Funda", 620, 430, 9, 30],
	["Cidade das Masmorras", 512, 620, 10, 30],
	["Porto Sem Sol", 380, 600, 11, 30],
	["Cidade dos Tumulos", 430, 512, 12, 30],
	["Vila de Cristal", 560, 560, 13, 30],
	["Forja do Abismo", 600, 600, 14, 30],
	["Capital do Fundo", 512, 430, 15, 30],
]

var _cidades_sub_cache: Array = []

func _cidades_subterraneas() -> Array:
	if not _cidades_sub_cache.is_empty():
		return _cidades_sub_cache
	var script_res: Resource = load("res://mapa1024.gd")
	var consts: Dictionary = script_res.call("get_script_constant_map")
	var lista = consts.get("CIDADES_SUBTERRANEAS", null)
	_cidades_sub_cache = lista if lista is Array \
		and not (lista as Array).is_empty() else CIDADES_SUB_FALLBACK
	return _cidades_sub_cache

func _cidade_subterranea_perto(x: int, y: int, z: int) -> String:
	# helper do mapa se existir; senao, mais perto neste andar (raio+80)
	if mapa and mapa.has_method("cidade_subterranea_mais_perto"):
		var nome := String(mapa.call("cidade_subterranea_mais_perto", x, y, z))
		if nome != "":
			return nome
	var melhor := ""
	var bd := 1 << 30
	var limite := 110
	for c in _cidades_subterraneas():
		if int(c[3]) != z:
			continue
		var d := (x - int(c[1])) * (x - int(c[1])) \
			+ (y - int(c[2])) * (y - int(c[2]))
		if d < bd:
			bd = d
			melhor = String(c[0])
			limite = int(c[4]) + 80 if c.size() > 4 else 110
	return melhor if bd <= limite * limite else ""

func _colocar_npcs() -> void:
	# NPCs de trade/quest do sistemas1024, nas 18 cidades do mapa.
	var offsets := [Vector2(-3, -5), Vector2(6, -7), Vector2(8, 6),
		Vector2(-8, 6), Vector2(0, -10), Vector2(10, -2), Vector2(-10, -3),
		Vector2(3, 9)]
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
	# moradores DENTRO de casas da Capital (interior entravel v10.2)
	for morador in [["aldeao", "Morador", Vector2(497.5, 498.5)],
			["aldeia", "Moradora", Vector2(526.5, 498.5)],
			["aldeao", "Pescador", Vector2(497.5, 530.5)]]:
		if mapa.andavel(int(morador[2].x), int(morador[2].y), 7):
			npcs.append({"id": String(morador[0]), "nome": String(morador[1]),
				"pos": morador[2], "andar": 7, "casa": true})
	# aldeoes andando pela praca/ruas de TODAS as cidades (cidade viva)
	var nomes_moradores := ["Tomas", "Lia", "Rui", "Marta", "Ivo", "Nina",
		"Pedro", "Ana", "Joao", "Rita", "Caio", "Bia", "Leo", "Sara",
		"Enzo", "Mila", "Otto", "Luna", "Rafa", "Gabi", "Hugo", "Iris",
		"Vera", "Noah"]
	var mi := 0
	for cidade in MapaScript.CIDADES:
		var centro2 := Vector2(float(cidade[1]) + 0.5, float(cidade[2]) + 0.5)
		var qtd := 6 if String(cidade[0]) == "Capital Miragem" else 4
		for i in qtd:
			var ang := TAU * float(i) / float(qtd) + float(mi) * 0.35
			var pos2: Vector2 = centro2 + Vector2(cos(ang), sin(ang)) * 9.0
			if not mapa.andavel(int(pos2.x), int(pos2.y), 7):
				pos2 = _tile_andavel_perto(centro2, 7)
			npcs.append({"id": "aldeao" if mi % 2 == 0 else "aldeia",
				"nome": nomes_moradores[mi % nomes_moradores.size()],
				"pos": pos2, "andar": 7, "anda": true, "casa_pos": centro2,
				"alvo": centro2, "pausa": float(mi % 5)})
			mi += 1
		# guarda em cada cidade (flavor, sprite proprio; sem trade)
		var pos_g: Vector2 = centro2 + Vector2(-6, 10)
		if not mapa.andavel(int(pos_g.x), int(pos_g.y), 7):
			pos_g = _tile_andavel_perto(centro2, 7)
		npcs.append({"id": "guarda",
			"nome": "Guarda de " + String(cidade[0]),
			"pos": pos_g, "andar": 7})
	# v15: cidades subterraneas z8-15 — trade/quest do sistemas no andar
	# certo + moradores passeando + guarda (igual superficie).
	var nomes_sub := ["Breno", "Soraia", "Otavio", "Mirela", "Ciro", "Tania",
		"Rurik", "Alba", "Dario", "Nadia", "Felix", "Rosa", "Igor", "Lena",
		"Marco", "Vera", "Silas", "Amara", "Tomas", "Ines", "Rui", "Marta",
		"Ivo", "Nina", "Pedro", "Ana", "Joao", "Rita", "Caio", "Bia",
		"Leo", "Sara"]
	var si := 0
	for cidade in _cidades_subterraneas():
		var cz := int(cidade[3])
		var centro3 := Vector2(float(cidade[1]), float(cidade[2]))
		var lista_sub: Array = sis.npcs_da_cidade(String(cidade[0]))
		for i in lista_sub.size():
			var def2: Dictionary = lista_sub[i]
			var pos3: Vector2 = centro3 + offsets[i % offsets.size()] \
				+ Vector2(0.5, 0.5)
			if not mapa.andavel(int(pos3.x), int(pos3.y), cz):
				pos3 = _tile_andavel_perto(centro3, cz)
			npcs.append({"id": String(def2["id"]),
				"nome": String(def2["nome"]), "pos": pos3, "andar": cz})
		for i in 4:
			var ang2 := TAU * float(i) / 4.0 + float(si) * 0.35
			var pos4: Vector2 = centro3 + Vector2(0.5, 0.5) \
				+ Vector2(cos(ang2), sin(ang2)) * 9.0
			if not mapa.andavel(int(pos4.x), int(pos4.y), cz):
				pos4 = _tile_andavel_perto(centro3, cz)
			npcs.append({"id": "aldeao" if si % 2 == 0 else "aldeia",
				"nome": nomes_sub[si % nomes_sub.size()],
				"pos": pos4, "andar": cz, "anda": true,
				"casa_pos": centro3 + Vector2(0.5, 0.5),
				"alvo": centro3 + Vector2(0.5, 0.5),
				"pausa": float(si % 5)})
			si += 1
		var pos_g2: Vector2 = centro3 + Vector2(-5.5, 10.5)
		if not mapa.andavel(int(pos_g2.x), int(pos_g2.y), cz):
			pos_g2 = _tile_andavel_perto(centro3, cz)
		npcs.append({"id": "guarda",
			"nome": "Guarda de " + String(cidade[0]),
			"pos": pos_g2, "andar": cz})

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

func _povoar_bosses() -> void:
	# v18: 1 boss por andar (fundo ja vem da hunt) perto da hunt do andar
	var bosses := [["lobo_alfa", 512, 612, 7], ["rei_rato", 620, 620, 8],
		["rainha_aranha", 700, 300, 9], ["senhor_orc", 512, 700, 10],
		["minotauro_rei", 300, 600, 11], ["vampiro_lorde", 512, 512, 12],
		["coracao_cristal", 640, 640, 13], ["senhor_lava", 700, 500, 14]]
	for b in bosses:
		var centro := Vector2(float(b[1]), float(b[2]))
		var pos := _tile_andavel_perto(centro + Vector2(6, 6), int(b[3]))
		sis.spawn_monstro(String(b[0]), pos, int(b[3]))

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
	decor_cache.clear()  # decor pre-computado 1x por tile (FPS)
	var vp := get_viewport().get_visible_rect().size
	var rx := int(vp.x / tile_px * 0.5) + 2
	var ry := int(vp.y / tile_px * 0.5) + 2
	for y in range(t.y - ry, t.y + ry + 1):
		for x in range(t.x - rx, t.x + rx + 1):
			var b: int = mapa.bioma_em(x, y, andar)
			if b == MapaScript.T_AGUA or b == MapaScript.T_LAVA:
				tiles_animados.append([Vector2i(x, y), b])
			if b in [1, 2, 3, 4, 5, 6, 7, 8, 13, 25]:
				var h := _hash_mapa(x, y, andar * 17 + 5)
				if h <= 0.34 * [0.35, 0.7, 1.0, 1.0][int(cfg["qualidade"])]:  # decor por qualidade
					decor_cache.append([Vector2(x, y) + Vector2(
						_hash_mapa(x, y, 91) * 0.7 + 0.1,
						_hash_mapa(x, y, 97) * 0.7 + 0.15),
						int(h * 100.0) % 7, int(h * 997.0) % 4, b])

# ---------- desenho do mundo ----------
func _tela_pos(tile_pos: Vector2) -> Vector2:
	var vp := get_viewport().get_visible_rect().size
	return vp * 0.5 + (tile_pos - cam) * tile_px

func _desenhar_mundo(c: Control) -> void:
	var vp := c.size
	cam -= tremor_offset
	tremor_offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * tremor * 0.14 if tremor > 0.01 else Vector2.ZERO
	cam += tremor_offset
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
	for item in (tiles_animados if int(cfg["qualidade"]) > 0 else []):
		var tp: Vector2i = item[0]
		var fase := sin(tempo * 2.4 + float(tp.x * 7 + tp.y * 13)) * 0.5 + 0.5
		var pos := _tela_pos(Vector2(tp))
		var cor := Color(0.65, 0.85, 1.0, 0.10 + fase * 0.16) if int(item[1]) == 0 \
			else Color(1.0, 0.80, 0.25, 0.12 + fase * 0.22)
		c.draw_rect(Rect2(pos + Vector2(tile_px * 0.18, tile_px * (0.25 + fase * 0.4)),
			Vector2(tile_px * 0.64, 3.0)), cor)
	_desenhar_decor(c)
	_desenhar_casas(c)
	if andar == 7:
		_desenhar_praca(c)
		_desenhar_props(c)
	_desenhar_portais_v18(c)
	# entidades ordenadas por y (profundidade top-down)
	var fila: Array = []
	var minha_casa := _casa_do_jogador()
	for ni in npcs.size():
		var n: Dictionary = npcs[ni]
		if int(n["andar"]) != andar:
			continue
		if bool(n.get("casa", false)):
			var casa_npc: Dictionary = mapa.casa_em(
				int((n["pos"] as Vector2).x), int((n["pos"] as Vector2).y))
			if minha_casa.is_empty() or casa_npc.is_empty() \
					or int(casa_npc["ox"]) != int(minha_casa["ox"]) \
					or int(casa_npc["oy"]) != int(minha_casa["oy"]):
				continue  # dentro de casa: telhado esconde
		fila.append({"y": (n["pos"] as Vector2).y, "tipo": "npc", "d": n,
			"chave": "npc_%d" % ni})
	for corpo in sis.corpos:
		if int(corpo["andar"]) == andar \
				and (corpo["pos"] as Vector2).distance_to(p_pos) < 30.0:
			fila.append({"y": (corpo["pos"] as Vector2).y,
				"tipo": "corpo", "d": corpo})
	for git in sis.itens_chao:
		if int(git["andar"]) == andar \
				and (git["pos"] as Vector2).distance_to(p_pos) < 30.0:
			fila.append({"y": (git["pos"] as Vector2).y - 0.01,
				"tipo": "chao", "d": git})
	for m in sis.monstros_ativos:
		if String(m["estado"]) != "morto" and int(m["andar"]) == andar \
				and (m["pos"] as Vector2).distance_to(p_pos) < 30.0:
			fila.append({"y": (m["pos"] as Vector2).y,
				"tipo": "monstro", "d": m})
	for comp_id in sis.party:
		var cpos: Vector2 = party_pos.get(String(comp_id), p_pos)
		fila.append({"y": cpos.y, "tipo": "companheiro",
			"d": {"id": String(comp_id), "pos": cpos}})
	if online:
		for jr in online.jogadores_remotos:
			if int(jr["z"]) == andar \
					and (jr["pos"] as Vector2).distance_to(p_pos) < 30.0:
				fila.append({"y": (jr["pos"] as Vector2).y,
					"tipo": "remoto", "d": jr})
	if lan and lan.ativo:
		for jr in lan.jogadores_remotos:
			if int(jr["z"]) == andar and (jr["pos"] as Vector2).distance_to(p_pos) < 30.0:
				fila.append({"y": (jr["pos"] as Vector2).y, "tipo": "remoto", "d": jr})
	fila.append({"y": p_pos.y, "tipo": "jogador", "d": {}})
	fila.sort_custom(func(a, b): return float(a["y"]) < float(b["y"]))
	for item in fila:
		match String(item["tipo"]):
			"npc":
				var n: Dictionary = item["d"]
				var tex_npc: Texture2D = _sprite_do_npc(String(n["id"]))
				_desenhar_personagem(c, n["pos"], tex_npc,
					String(n["nome"]), Color(1.0, 0.85, 0.4), -1.0,
					1.0, Color.WHITE, false, String(item.get("chave", "")))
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
			"chao":
				var git: Dictionary = item["d"]
				var centro_git := _tela_pos(git["pos"])
				c.draw_circle(centro_git + Vector2(0, 10), 15.0,
					Color(0, 0, 0, 0.35))
				c.draw_arc(centro_git + Vector2(0, 8), 17.0, 0, TAU, 24,
					Color(1.0, 0.85, 0.4, 0.55), 2.0)
				var tex_git := _icon_item(String(git["id"]))
				if tex_git:
					c.draw_texture_rect(tex_git,
						Rect2(centro_git - Vector2(17, 20), Vector2(34, 34)),
						false)
				var rot_git := _nome_curto(String(git["id"]))
				if int(git["qtd"]) > 1:
					rot_git += " x%d" % int(git["qtd"])
				c.draw_string_outline(fonte, centro_git + Vector2(-45, 30),
					rot_git, HORIZONTAL_ALIGNMENT_CENTER, 90.0, 13, 4,
					Color.BLACK)
				c.draw_string(fonte, centro_git + Vector2(-45, 30), rot_git,
					HORIZONTAL_ALIGNMENT_CENTER, 90.0, 13,
					Color(1.0, 0.92, 0.65))
			"monstro":
				var m: Dictionary = item["d"]
				if bool(m.get("boss", false)) or bool(m.get("pvp", false)):
					var centro_b := _tela_pos(m["pos"])
					var pulso := 0.75 + sin(Time.get_ticks_msec() / 220.0) * 0.25
					c.draw_arc(centro_b + Vector2(0, 8), tile_px * 0.95,
						0, TAU, 36, Color(1, 0.72, 0.25, 0.55 * pulso), 4.0)
				var tint := Color.WHITE  # v11: os 36 monstros tem sprite proprio
				_desenhar_personagem(c, m["pos"], _sprite_do_monstro(m),
					(("★ " if bool(m.get("boss", false)) else "") + String(m["nome"])),
					Color(1.0, 0.80, 0.30) if bool(m.get("boss", false))
						else (Color(1.0, 0.35, 0.3) if int(m["uid"]) == sis.alvo_uid
						else Color(1.0, 0.55, 0.5)),
					float(int(m["hp"])) / float(maxi(1, int(m["hp_max"]))),
					clampf(float(m["escala"]), 0.55, 2.8), tint, true,
					"mon_%d" % int(m["uid"]))
				if int(m["uid"]) == sis.alvo_uid:
					var centro_alvo := _tela_pos(m["pos"])
					c.draw_arc(centro_alvo + Vector2(0, 6),
						tile_px * 0.55, 0, TAU, 24,
						Color(1.0, 0.25, 0.2, 0.9), 3.0)
			"companheiro":
				var cd: Dictionary = item["d"]
				var cdef: Array = SistemasScript.COMPANHEIROS.get(String(cd["id"]), ["Companheiro"])
				_desenhar_personagem(c, cd["pos"],
					sprites_npc.get(String(cd["id"]), sprite_npc),
					String(cdef[0]), Color(0.55, 0.9, 1.0), -1.0, 0.95,
					Color(0.8, 0.95, 1.0), false, "party_" + String(cd["id"]))
			"remoto":
				var jr: Dictionary = item["d"]
				var frac_remoto := -1.0
				if int(jr.get("hp_max", -1)) > 0:
					frac_remoto = float(int(jr["hp"])) / float(int(jr["hp_max"]))
				_desenhar_personagem(c, jr["pos"], sprite_jogador,
					String(jr["nick"]),
					Color(1.0, 0.55, 0.45) if (online and online.mundo == "pvp") or (lan and lan.ativo and lan.mundo_modo == "pvp")
						else Color(0.55, 0.9, 1.0),
					frac_remoto, 1.0, OnlineScript.tint_roupa(jr["roupa"]),
					false, "remoto_" + str(jr["id"]))
				# bolha com ID unico + guilda acima do nick
				var centro_jr := _tela_pos(jr["pos"])
				var bolha := "#%s%s" % [str(jr["id"]),
					" · " + String(jr["guild"]) if String(jr["guild"]) != "" else ""]
				var bolha_rect := Rect2(centro_jr + Vector2(-70,
					-tile_px * 1.46 * 0.72 - 44), Vector2(140, 20))
				c.draw_rect(bolha_rect, Color(0.05, 0.05, 0.10, 0.72))
				c.draw_string(fonte, bolha_rect.position + Vector2(0, 15),
					bolha, HORIZONTAL_ALIGNMENT_CENTER, 140.0, 13,
					Color(0.95, 0.92, 0.80))
				if not alvo_remoto.is_empty() \
						and str(alvo_remoto.get("id", "")) == str(jr["id"]):
					c.draw_arc(centro_jr + Vector2(0, 6), tile_px * 0.55,
						0, TAU, 24, Color(1.0, 0.35, 0.25, 0.95), 3.0)
			"jogador":
				if sis.montado:
					_desenhar_montaria(c)
				_desenhar_personagem(c, p_pos, _frame_jogador(), nick_jogador,
					Color(0.5, 1.0, 0.5),
					float(int(sis.jogador["hp"]))
						/ float(maxi(1, int(sis.jogador["hp_max"]))),
					1.0, tint_jogador, false, "jogador")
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
		var tam_num := int(num.get("tam", 19))
		c.draw_string_outline(fonte, pos, String(num["texto"]),
			HORIZONTAL_ALIGNMENT_CENTER, 120.0, tam_num, 5, Color.BLACK)
		c.draw_string(fonte, pos, String(num["texto"]),
			HORIZONTAL_ALIGNMENT_CENTER, 120.0, tam_num, num["cor"])
	# escuridao do subsolo/alto + luz da tocha no jogador
	if andar != 7:
		var alfa := 0.16 + absf(float(andar - 7)) * 0.028
		c.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.02, 0.02, 0.06, alfa))
		var centro := _tela_pos(p_pos)
		c.draw_texture_rect(glow_tex, Rect2(centro - Vector2(190, 190),
			Vector2(380, 380)), false, Color(1, 1, 1, 0.5))
	_desenhar_clima(c)
	_desenhar_mortes(c)
	# vida baixa: vinheta vermelha pulsante (polimento)
	var frac_hp := float(int(sis.jogador["hp"])) / float(maxi(1, int(sis.jogador["hp_max"])))
	if frac_hp < 0.30:
		var alfa_v := (0.30 - frac_hp) * (0.55 + sin(Time.get_ticks_msec() / 180.0) * 0.25)
		c.draw_rect(Rect2(Vector2.ZERO, Vector2(vp.x, 46)), Color(0.7, 0.05, 0.05, alfa_v))
		c.draw_rect(Rect2(Vector2(0, vp.y - 46), Vector2(vp.x, 46)), Color(0.7, 0.05, 0.05, alfa_v))
		c.draw_rect(Rect2(Vector2.ZERO, Vector2(46, vp.y)), Color(0.7, 0.05, 0.05, alfa_v))
		c.draw_rect(Rect2(Vector2(vp.x - 46, 0), Vector2(46, vp.y)), Color(0.7, 0.05, 0.05, alfa_v))

func _hash_mapa(x: int, y: int, sal: int) -> float:
	var h := x * 374761393 + y * 668265263 + sal * 974634211
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return float(h & 0xffff) / 65535.0

func _sprite_decor(c: Control, nome: String, centro: Vector2, w: float,
		h: float, tint := Color.WHITE) -> bool:
	if not sprites_decor.has(nome):
		return false
	c.draw_texture_rect(sprites_decor[nome],
		Rect2(centro - Vector2(w * 0.5, h * 0.82), Vector2(w, h)), false, tint)
	return true

func _desenhar_decor(c: Control) -> void:
	# Decor Blender (assets_pixel/decor) sobre a lista pre-computada;
	# sem sprite, cai no desenho procedural abaixo.
	if not sprites_decor.is_empty():
		var nomes := ["flor", "tufo", "pedra", "arbusto", "cogumelo", "tronco",
			"arbusto_fruta"]
		for item in decor_cache:
			var pos := _tela_pos(item[0])
			if pos.x < -40 or pos.y < -40 or pos.x > c.size.x + 40 \
					or pos.y > c.size.y + 40:
				continue
			var tipo: int = int(item[1]); var b: int = int(item[3])
			var nome: String = nomes[tipo]
			var tint := Color.WHITE
			if tipo == 0:
				if not (b in [1, 2, 7, 25]):
					continue
				tint = [Color(1, 0.62, 0.72), Color(1, 0.88, 0.38),
					Color.WHITE, Color(0.82, 0.62, 1)][int(item[2])]
			elif tipo == 1 and b == 3:
				tint = Color(1.15, 1.02, 0.62)
			elif tipo == 3 and not (b in [1, 2, 4, 7, 25]):
				continue
			elif tipo == 4:
				if b == 13 and int(item[2]) != 0:
					continue  # caixa rara na cidade, nao entulhar a praca
				nome = "cristal_decor" if b == 8 else ("caixa" if b == 13 else "cogumelo")
			elif tipo == 6:
				if b == 13:
					if int(item[2]) != 1:
						continue
					nome = "barril"
				elif not (b in [1, 2, 7]):
					continue
			var tam := tile_px * (0.62 if tipo in [0, 1] else 0.95)
			_sprite_decor(c, nome, pos + Vector2(0, 6), tam, tam, tint)
		return
	# Decor denso pre-computado (decor_cache): flores, tufos, pedras,
	# arbustos, cogumelos, troncos, arbusto com fruta. So desenha a lista.
	for item in decor_cache:
		var pos := _tela_pos(item[0])
		if pos.x < -30 or pos.y < -30 or pos.x > c.size.x + 30 \
				or pos.y > c.size.y + 30:
			continue
		var b: int = int(item[3])
		match int(item[1]):
			0:  # flor
				if b in [1, 2, 7, 25]:
					var cor: Color = [Color(1, 0.55, 0.65), Color(1, 0.85, 0.3),
						Color.WHITE, Color(0.75, 0.55, 1)][int(item[2])]
					for q in 4:
						c.draw_circle(pos + Vector2(cos(q * TAU / 4.0),
							sin(q * TAU / 4.0)) * 3.4, 2.8, cor)
					c.draw_circle(pos, 2.1, Color(1, 0.9, 0.35))
			1:  # tufo
				var cor2: Color = Color(0.22, 0.52, 0.24) if b != 3 \
					else Color(0.62, 0.55, 0.30)
				for q in 6:
					c.draw_line(pos + Vector2(q * 2.4 - 6.0, 3.0),
						pos + Vector2(q * 2.4 - 7.0, -7.0 - (q % 3) * 2.0),
						cor2, 2.0)
			2:  # pedra
				c.draw_circle(pos + Vector2(0, 2), 6.0, Color(0, 0, 0, 0.22))
				c.draw_circle(pos, 5.5, Color(0.55, 0.54, 0.52))
				c.draw_circle(pos + Vector2(-1.5, -1.5), 3.2,
					Color(0.72, 0.71, 0.68))
			3:  # arbusto
				if b in [1, 2, 4, 7, 25]:
					c.draw_circle(pos + Vector2(0, 3), 8.5, Color(0, 0, 0, 0.22))
					c.draw_circle(pos, 8.0, Color(0.16, 0.44, 0.20))
					c.draw_circle(pos + Vector2(-4, -3), 5.5,
						Color(0.24, 0.56, 0.26))
					c.draw_circle(pos + Vector2(4, -2), 5.0,
						Color(0.20, 0.50, 0.23))
			4:  # cogumelo / cristal / caixa
				if b == 8:
					c.draw_circle(pos, 3.8, Color(0.62, 0.92, 1.0, 0.85))
				elif b == 13:
					c.draw_rect(Rect2(pos - Vector2(7, 3), Vector2(14, 6)),
						Color(0.45, 0.30, 0.16))
					c.draw_rect(Rect2(pos - Vector2(7, 3), Vector2(14, 2)),
						Color(0.58, 0.40, 0.22))
				else:
					c.draw_rect(Rect2(pos + Vector2(-1.5, 0), Vector2(3, 5)),
						Color(0.92, 0.88, 0.78))
					c.draw_circle(pos, 4.8, Color(0.82, 0.28, 0.22))
					c.draw_circle(pos + Vector2(-1.5, -1), 1.2, Color.WHITE)
			5:  # tronco caido / toco
				c.draw_rect(Rect2(pos - Vector2(10, 3), Vector2(20, 6)),
					Color(0.42, 0.29, 0.17))
				c.draw_circle(pos + Vector2(10, 0), 3.5, Color(0.72, 0.56, 0.36))
				c.draw_circle(pos + Vector2(-10, 0), 3.5, Color(0.62, 0.47, 0.30))
			6:  # arbusto com fruta / placa / barril na cidade
				if b == 13:
					c.draw_rect(Rect2(pos - Vector2(6, 8), Vector2(12, 14)),
						Color(0.50, 0.35, 0.20))
					c.draw_rect(Rect2(pos - Vector2(6, -1), Vector2(12, 2)),
						Color(0.35, 0.24, 0.14))
					c.draw_circle(pos + Vector2(0, -8), 6.0,
						Color(0.60, 0.44, 0.27))
				elif b in [1, 2, 7]:
					c.draw_circle(pos, 7.5, Color(0.18, 0.48, 0.22))
					for q in 5:
						c.draw_circle(pos + Vector2(cos(q * 2.2), sin(q * 2.2)) * 4.5,
							1.8, Color(0.95, 0.35, 0.30))

func _casa_do_jogador() -> Dictionary:
	if andar != 7:
		return {}
	return mapa.casa_em(int(floor(p_pos.x)), int(floor(p_pos.y)))

func _moveis_bloqueia(x: int, y: int) -> bool:
	if andar != 7:
		return false
	var casa: Dictionary = mapa.casa_em(x, y)
	if casa.is_empty():
		return false
	return Vector2i(int(casa["px"]), int(casa["py"])) in \
		[Vector2i(1, 1), Vector2i(5, 1), Vector2i(5, 2), Vector2i(1, 2)]

func _desenhar_casas(c: Control) -> void:
	# Telhado por cima das casas; some na casa onde o jogador esta
	# (interior com moveis). Fachada sul com porta aberta sempre visivel.
	if andar != 7:
		return
	var minha := _casa_do_jogador()
	var tints := [Color(1, 1, 1), Color(0.82, 0.72, 0.62),
		Color(0.72, 0.80, 1.05), Color(0.78, 1.0, 0.82)]
	for cidade in MapaScript.CIDADES:
		var cx := int(cidade[1]); var cy := int(cidade[2])
		if Vector2(cx, cy).distance_to(cam) > 90.0:
			continue
		for gy in range(-6, 7):
			for gx in range(-6, 7):
				var ox := cx + gx * 9
				var oy := cy + gy * 8
				var casa: Dictionary = mapa.casa_em(ox + 3, oy + 2)
				if casa.is_empty() or int(casa["ox"]) != ox \
						or int(casa["oy"]) != oy:
					continue
				var canto := _tela_pos(Vector2(ox, oy))
				if canto.x < -tile_px * 8 or canto.y < -tile_px * 6 \
						or canto.x > c.size.x + tile_px \
						or canto.y > c.size.y + tile_px:
					continue
				var dentro := not minha.is_empty() \
					and int(minha["ox"]) == ox and int(minha["oy"]) == oy
				var tint: Color = tints[int(abs((ox / 9) * 31 + (oy / 8) * 57)) % 4]
				if dentro:
					_desenhar_interior(c, ox, oy)
				elif sprites_decor.has("casa"):
					# casa inteira modelada no Blender (telhado+fachada+porta)
					c.draw_rect(Rect2(canto + Vector2(6, 10),
						Vector2(tile_px * 7, tile_px * 5)), Color(0, 0, 0, 0.22))
					c.draw_texture_rect(sprites_decor["casa"],
						Rect2(canto + Vector2(-tile_px * 0.35, -tile_px * 0.55),
						Vector2(tile_px * 7.7, tile_px * 5.5)), false, tint)
					c.draw_circle(canto + Vector2(tile_px * 5.85, -tile_px * 0.62),
						6.0 + sin(Time.get_ticks_msec() / 700.0 + ox) * 1.5,
						Color(1, 1, 1, 0.35))  # fumaca da chamine
					_sprite_decor(c, "barril",
						canto + Vector2(tile_px * 4.45, tile_px * 5.05),
						tile_px * 0.72, tile_px * 0.72)
					continue
				else:
					# sombra + telhado (4 fileiras) + chamine
					c.draw_rect(Rect2(canto + Vector2(6, 8),
						Vector2(tile_px * 7, tile_px * 5)), Color(0, 0, 0, 0.22))
					for ty in 4:
						for tx in 7:
							c.draw_texture_rect(roof_tex, Rect2(
								canto + Vector2(tx, ty) * tile_px,
								Vector2(tile_px + 1, tile_px + 1)), false, tint)
					c.draw_rect(Rect2(canto + Vector2(tile_px * 5.3, tile_px * 0.4),
						Vector2(tile_px * 0.55, tile_px * 0.8)),
						Color(0.55, 0.42, 0.38))
					c.draw_circle(canto + Vector2(tile_px * 5.6, tile_px * 0.3),
						6.0 + sin(Time.get_ticks_msec() / 700.0 + ox) * 1.5,
						Color(1, 1, 1, 0.35))
				# fachada sul: parede + janela + porta
				var fachada := canto + Vector2(0, tile_px * 4)
				for tx in 7:
					if tx == 3:
						continue
					c.draw_texture_rect(wall_tex, Rect2(
						fachada + Vector2(tx * tile_px, 0),
						Vector2(tile_px + 1, tile_px + 1)), false, tint)
				var porta := fachada + Vector2(tile_px * 3, 0)
				c.draw_rect(Rect2(porta + Vector2(3, 2),
					Vector2(tile_px - 6, tile_px - 2)), Color(0.30, 0.19, 0.10))
				c.draw_rect(Rect2(porta + Vector2(6, 5),
					Vector2(tile_px - 12, tile_px - 8)), Color(0.42, 0.27, 0.14))
				c.draw_circle(porta + Vector2(tile_px - 11, tile_px * 0.55),
					2.6, Color(0.95, 0.80, 0.35))
				c.draw_rect(Rect2(porta + Vector2(-2, tile_px - 3),
					Vector2(tile_px + 4, 4)), Color(0.55, 0.52, 0.48))
				# barril + caixa ao lado da porta
				var barril := fachada + Vector2(tile_px * 4.25, tile_px * 0.45)
				c.draw_rect(Rect2(barril - Vector2(7, 9), Vector2(14, 16)),
					Color(0.50, 0.35, 0.20))
				c.draw_rect(Rect2(barril - Vector2(7, 1), Vector2(14, 2)),
					Color(0.35, 0.24, 0.14))

func _desenhar_interior(c: Control, ox: int, oy: int) -> void:
	# interior: moveis modelados no Blender (fallback procedural abaixo)
	var canto := _tela_pos(Vector2(ox, oy))
	var tp := tile_px
	if not sprites_decor.is_empty():
		_sprite_decor(c, "tapete", canto + Vector2(tp * 3.5, tp * 2.9),
			tp * 2.9, tp * 2.0)
		_sprite_decor(c, "prateleira", canto + Vector2(tp * 3.5, tp * 1.15),
			tp * 2.4, tp * 1.9)
		_sprite_decor(c, "cama", canto + Vector2(tp * 1.5, tp * 2.05),
			tp * 1.25, tp * 1.9)
		_sprite_decor(c, "bau", canto + Vector2(tp * 5.5, tp * 1.95),
			tp * 1.35, tp * 1.35)
		_sprite_decor(c, "lareira", canto + Vector2(tp * 5.5, tp * 3.05),
			tp * 1.4, tp * 1.9)
		_sprite_decor(c, "mesa", canto + Vector2(tp * 1.5, tp * 3.15),
			tp * 1.4, tp * 1.4)
		return
	c.draw_rect(Rect2(canto + Vector2(tp * 2.1, tp * 1.6),
		Vector2(tp * 2.8, tp * 1.9)), Color(0.55, 0.18, 0.22))
	c.draw_rect(Rect2(canto + Vector2(tp * 2.3, tp * 1.8),
		Vector2(tp * 2.4, tp * 1.5)), Color(0.68, 0.28, 0.30))
	# cama (1,1)
	var cama := canto + Vector2(tp * 1.05, tp * 1.05)
	c.draw_rect(Rect2(cama, Vector2(tp * 0.9, tp * 0.9)), Color(0.40, 0.26, 0.15))
	c.draw_rect(Rect2(cama + Vector2(3, 14), Vector2(tp * 0.9 - 6, tp * 0.9 - 17)),
		Color(0.25, 0.45, 0.85))
	c.draw_rect(Rect2(cama + Vector2(4, 3), Vector2(tp * 0.9 - 8, 10)), Color.WHITE)
	# bau (5,1)
	var bau := canto + Vector2(tp * 5.1, tp * 1.2)
	c.draw_rect(Rect2(bau, Vector2(tp * 0.8, tp * 0.62)), Color(0.48, 0.32, 0.17))
	c.draw_rect(Rect2(bau, Vector2(tp * 0.8, 7)), Color(0.60, 0.42, 0.22))
	c.draw_rect(Rect2(bau + Vector2(tp * 0.34, 6), Vector2(7, 9)),
		Color(0.95, 0.80, 0.35))
	# lareira (5,2) com fogo animado
	var lar := canto + Vector2(tp * 5.05, tp * 2.05)
	c.draw_rect(Rect2(lar, Vector2(tp * 0.9, tp * 0.9)), Color(0.45, 0.42, 0.40))
	c.draw_rect(Rect2(lar + Vector2(7, 12), Vector2(tp * 0.9 - 14, tp * 0.9 - 15)),
		Color(0.12, 0.07, 0.05))
	var chama := 0.75 + sin(Time.get_ticks_msec() / 130.0) * 0.25
	c.draw_circle(lar + Vector2(tp * 0.45, tp * 0.68), 9.0 * chama,
		Color(1.0, 0.50, 0.12))
	c.draw_circle(lar + Vector2(tp * 0.45, tp * 0.74), 5.5 * chama,
		Color(1.0, 0.82, 0.30))
	# mesa (1,2) + cadeira + prato
	var mesa := canto + Vector2(tp * 1.08, tp * 2.15)
	c.draw_rect(Rect2(mesa, Vector2(tp * 0.84, tp * 0.7)), Color(0.52, 0.36, 0.20))
	c.draw_rect(Rect2(mesa, Vector2(tp * 0.84, 5)), Color(0.66, 0.47, 0.28))
	c.draw_circle(mesa + Vector2(tp * 0.42, tp * 0.38), 6.0, Color.WHITE)
	c.draw_circle(mesa + Vector2(tp * 0.42, tp * 0.38), 3.5,
		Color(0.85, 0.62, 0.32))
	c.draw_rect(Rect2(canto + Vector2(tp * 2.15, tp * 2.3),
		Vector2(tp * 0.5, tp * 0.5)), Color(0.45, 0.30, 0.17))
	# prateleira na parede norte
	c.draw_rect(Rect2(canto + Vector2(tp * 2.2, tp * 0.72),
		Vector2(tp * 2.4, 6)), Color(0.45, 0.30, 0.17))
	for i in 5:
		c.draw_rect(Rect2(canto + Vector2(tp * (2.35 + i * 0.45), tp * 0.42),
			Vector2(9, tp * 0.3)),
			[Color(0.8, 0.3, 0.25), Color(0.3, 0.55, 0.85),
			Color(0.35, 0.7, 0.4), Color(0.9, 0.75, 0.3),
			Color(0.65, 0.4, 0.85)][i])

func _desenhar_props(c: Control) -> void:
	# mercado, poco, placas e cercas da Capital (cidade viva)
	if andar != 7 or Vector2(512, 512).distance_to(cam) > 95.0:
		return
	var t := Time.get_ticks_msec() / 1000.0
	if sprites_decor.has("barraca"):
		for barraca in [[Vector2(503, 501), Color(1.0, 0.55, 0.50)],
				[Vector2(519, 501), Color(0.55, 0.72, 1.05)],
				[Vector2(503, 521), Color(0.60, 1.0, 0.68)],
				[Vector2(519, 521), Color(1.05, 0.85, 0.45)]]:
			var p := _tela_pos(barraca[0])
			if p.x < -180 or p.y < -140 or p.x > c.size.x + 180 or p.y > c.size.y + 140:
				continue
			c.draw_circle(p + Vector2(0, tile_px * 0.75), tile_px * 1.5,
				Color(0, 0, 0, 0.20))
			_sprite_decor(c, "barraca", p + Vector2(0, tile_px * 0.85),
				tile_px * 3.1, tile_px * 2.07, barraca[1])
			_sprite_decor(c, "caixa", p + Vector2(-tile_px * 1.55, tile_px * 0.85),
				tile_px * 0.8, tile_px * 0.8)
			_sprite_decor(c, "barril", p + Vector2(tile_px * 1.55, tile_px * 0.85),
				tile_px * 0.72, tile_px * 0.85)
		var poco := _tela_pos(Vector2(524.5, 512.5))
		_sprite_decor(c, "poco", poco + Vector2(0, tile_px * 0.85),
			tile_px * 2.0, tile_px * 2.25)
		for placa in [[Vector2(509, 562), "Saida Sul"], [Vector2(562, 509), "Saida Leste"],
				[Vector2(459, 509), "Saida Oeste"], [Vector2(509, 459), "Saida Norte"]]:
			var p2 := _tela_pos(placa[0])
			if p2.x < -90 or p2.y < -80 or p2.x > c.size.x + 90 or p2.y > c.size.y + 80:
				continue
			_sprite_decor(c, "placa", p2 + Vector2(0, 14), tile_px * 1.9, tile_px * 1.9)
			c.draw_string(fonte, p2 + Vector2(-42, -tile_px * 0.92), String(placa[1]),
				HORIZONTAL_ALIGNMENT_CENTER, 84.0, 14, Color(0.16, 0.10, 0.05))
		for lado in [-3.2, 3.2]:
			for i in range(0, 22, 2):
				var p3 := _tela_pos(Vector2(512.5 + lado, 566.0 + i * 2.0))
				if p3.x < -60 or p3.y < -60 or p3.x > c.size.x + 60 \
						or p3.y > c.size.y + 60:
					continue
				_sprite_decor(c, "cerca", p3 + Vector2(0, 8),
					tile_px * 1.9, tile_px * 0.95)
		return
	# barracas de mercado em volta da praca
	for barraca in [[Vector2(503, 501), Color(0.85, 0.30, 0.25)],
			[Vector2(519, 501), Color(0.25, 0.50, 0.85)],
			[Vector2(503, 521), Color(0.30, 0.70, 0.40)],
			[Vector2(519, 521), Color(0.90, 0.65, 0.20)]]:
		var p := _tela_pos(barraca[0])
		if p.x < -160 or p.y < -120 or p.x > c.size.x + 160 or p.y > c.size.y + 120:
			continue
		var cor: Color = barraca[1]
		c.draw_rect(Rect2(p + Vector2(-52, 18), Vector2(104, 10)),
			Color(0, 0, 0, 0.22))
		c.draw_rect(Rect2(p + Vector2(-46, -2), Vector2(92, 26)),
			Color(0.52, 0.36, 0.20))  # balcao
		for i in 7:  # mercadorias
			c.draw_circle(p + Vector2(-36 + i * 12, 4), 5.0,
				[Color(0.95, 0.55, 0.20), Color(0.85, 0.25, 0.25),
				Color(0.45, 0.80, 0.35), Color(0.95, 0.85, 0.35)][i % 4])
		c.draw_rect(Rect2(p + Vector2(-48, -34), Vector2(5, 36)),
			Color(0.42, 0.29, 0.17))
		c.draw_rect(Rect2(p + Vector2(43, -34), Vector2(5, 36)),
			Color(0.42, 0.29, 0.17))
		for i in 6:  # toldo listrado
			c.draw_rect(Rect2(p + Vector2(-54 + i * 18, -46 - (i % 2) * 2),
				Vector2(18, 15)), cor if i % 2 == 0 else Color.WHITE)
	# poco a leste da praca
	var poco := _tela_pos(Vector2(524.5, 512.5))
	c.draw_circle(poco + Vector2(0, 5), 26.0, Color(0, 0, 0, 0.25))
	c.draw_circle(poco, 24.0, Color(0.52, 0.50, 0.47))
	c.draw_circle(poco, 17.0, Color(0.10, 0.30, 0.62))
	c.draw_rect(Rect2(poco + Vector2(-24, -40), Vector2(5, 34)),
		Color(0.45, 0.31, 0.18))
	c.draw_rect(Rect2(poco + Vector2(19, -40), Vector2(5, 34)),
		Color(0.45, 0.31, 0.18))
	c.draw_rect(Rect2(poco + Vector2(-28, -48), Vector2(56, 9)),
		Color(0.68, 0.30, 0.22))
	# placas nos portoes
	for placa in [[Vector2(509, 562), "Saida Sul"], [Vector2(562, 509), "Saida Leste"],
			[Vector2(459, 509), "Saida Oeste"], [Vector2(509, 459), "Saida Norte"]]:
		var p2 := _tela_pos(placa[0])
		if p2.x < -90 or p2.y < -60 or p2.x > c.size.x + 90 or p2.y > c.size.y + 60:
			continue
		c.draw_rect(Rect2(p2 + Vector2(-2, -6), Vector2(4, 26)),
			Color(0.42, 0.29, 0.17))
		c.draw_rect(Rect2(p2 + Vector2(-42, -30), Vector2(84, 24)),
			Color(0.58, 0.42, 0.25))
		c.draw_string(fonte, p2 + Vector2(-42, -13), String(placa[1]),
			HORIZONTAL_ALIGNMENT_CENTER, 84.0, 14, Color(0.16, 0.10, 0.05))
	# cercas ao longo da estrada sul
	for lado in [-3.2, 3.2]:
		for i in range(0, 22, 2):
			var p3 := _tela_pos(Vector2(512.5 + lado, 566.0 + i * 2.0))
			if p3.x < -40 or p3.y < -40 or p3.x > c.size.x + 40 \
					or p3.y > c.size.y + 40:
				continue
			c.draw_rect(Rect2(p3 + Vector2(-2, -13), Vector2(4, 16)),
				Color(0.50, 0.36, 0.21))
			c.draw_rect(Rect2(p3 + Vector2(-2, -10),
				Vector2(4, tile_px * 1.9)), Color(0.56, 0.41, 0.25))

func _desenhar_praca(c: Control) -> void:
	# fonte de verdade da Capital (512,512): borda de pedra, agua animada,
	# pedestal + estatua, jatos; postes e canteiros em volta
	var centro := _tela_pos(Vector2(512.5, 512.5))
	if centro.x < -260 or centro.y < -260 or centro.x > c.size.x + 260 \
			or centro.y > c.size.y + 260:
		return
	var t := Time.get_ticks_msec() / 1000.0
	if sprites_decor.has("fonte"):
		for canto in [Vector2(-8, -8), Vector2(8, -8), Vector2(-8, 8), Vector2(8, 8)]:
			var p := _tela_pos(Vector2(512.5, 512.5) + canto)
			_sprite_decor(c, "canteiro", p + Vector2(0, tile_px * 0.55),
				tile_px * 2.1, tile_px * 1.5)
		c.draw_circle(centro + Vector2(0, tile_px * 1.55), tile_px * 1.72,
			Color(0, 0, 0, 0.25))
		_sprite_decor(c, "fonte", centro + Vector2(0, tile_px * 1.85),
			tile_px * 4.1, tile_px * 3.42)
		for i in 6:  # jatos animados por cima da fonte Blender
			var ang := TAU * float(i) / 6.0 + 0.4
			var queda := centro + Vector2(cos(ang), sin(ang) * 0.8) * tile_px * 1.05
			var topo := centro + Vector2(0, -tile_px * 1.15)
			var meio := (topo + queda) * 0.5 + Vector2(0, -tile_px * 0.35)
			var pts := PackedVector2Array()
			for j in 9:
				var f := float(j) / 8.0
				pts.append(topo.lerp(meio, f).lerp(meio.lerp(queda, f), f))
			c.draw_polyline(pts, Color(0.70, 0.88, 1.0, 0.75), 2.5)
			c.draw_circle(queda, 3.0 + sin(t * 6.0 + i) * 1.2,
				Color(0.85, 0.94, 1.0, 0.8))
		for i in 8:  # postes Blender + brilho
			var ang2 := TAU * float(i) / 8.0
			var p2 := _tela_pos(Vector2(512.5, 512.5)
				+ Vector2(cos(ang2), sin(ang2)) * 6.0)
			c.draw_circle(p2 + Vector2(0, -tile_px * 1.55), tile_px * 0.55,
				Color(1.0, 0.82, 0.42, 0.20))
			_sprite_decor(c, "poste", p2 + Vector2(0, 6),
				tile_px * 0.85, tile_px * 1.9)
			if i % 2 == 0:
				_sprite_decor(c, "banco", p2 + Vector2(tile_px * 0.9, 8),
					tile_px * 1.5, tile_px * 0.95)
				_sprite_decor(c, "estandarte", p2 + Vector2(-tile_px * 0.9, 6),
					tile_px * 0.95, tile_px * 1.9)
		return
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

# ---------- climas por bioma e horario (v10.4) ----------
# Felipe: "diversos climas para diferentes biomas em diferentes horarios".
# Dia inteiro ~10 min reais: madrugada neblina no pantano, manha limpa,
# meio-dia sol forte, tarde chuva na floresta, por do sol laranja,
# noite escura com lampioes/janelas acesas. Neve sempre na neve, areia
# no deserto de dia, cinzas no vulcao.
func _periodo_clima() -> int:
	return int(hora_jogo * 2.0)  # muda a cada ~75s reais

func _clima_do_bioma(b: int) -> String:
	if clima_forcado != "":
		return clima_forcado
	if andar != 7:
		return "cinzas" if andar >= 14 else "limpo"
	var sorte := _hash_tile(b * 31 + _periodo_clima(), _periodo_clima() * 7) % 100
	match b:
		5, 28:  # neve/gelo: nevando quase sempre
			return "neve" if sorte < 85 else "limpo"
		3, 14:  # deserto/praia: tempestade de areia de dia
			return "areia" if sorte < 55 and hora_jogo > 7.0 \
				and hora_jogo < 19.0 else "limpo"
		6, 10:  # vulcao/lava: cinzas subindo
			return "cinzas"
		4:  # pantano: neblina de madrugada, chuva no resto
			if hora_jogo < 6.5 or hora_jogo > 21.0:
				return "neblina"
			return "chuva" if sorte < 65 else "neblina"
		2:  # floresta: chuva frequente a tarde
			return "chuva" if sorte < 60 else "limpo"
		1, 7, 13, 27:  # planicie/campo/cidade: chuva ocasional
			return "chuva" if sorte < 28 else "limpo"
	return "limpo"

func _luz_ambiente() -> Color:
	# cor/alfa do veu de luz sobre o mundo conforme a hora
	if andar != 7:
		return Color(0, 0, 0, 0)
	var h := hora_jogo
	if h >= 6.0 and h < 8.0:      # amanhecer
		return Color(1.0, 0.62, 0.35, lerpf(0.30, 0.05, (h - 6.0) / 2.0))
	if h >= 8.0 and h < 11.0:     # manha
		return Color(1.0, 0.95, 0.80, 0.04)
	if h >= 11.0 and h < 15.0:    # meio-dia: sol forte, veu quente claro
		return Color(1.0, 0.92, 0.65, 0.10)
	if h >= 15.0 and h < 17.5:    # tarde
		return Color(1.0, 0.85, 0.60, 0.06)
	if h >= 17.5 and h < 19.5:    # por do sol laranja -> anoitecer
		var t := (h - 17.5) / 2.0
		return Color(lerpf(1.0, 0.10, t), lerpf(0.50, 0.12, t),
			lerpf(0.22, 0.35, t), lerpf(0.22, 0.42, t))
	return Color(0.04, 0.07, 0.22, 0.46)  # noite

func _eh_noite() -> bool:
	return andar == 7 and (hora_jogo >= 19.0 or hora_jogo < 6.0)

func _atualizar_clima(delta: float) -> void:
	hora_jogo = fmod(hora_jogo + delta * 24.0 / 600.0, 24.0)
	clima = _clima_do_bioma(cur_bioma)
	var vp := get_viewport().get_visible_rect().size
	var alvo: int = int(float({"chuva": 150, "neve": 110, "areia": 120,
		"cinzas": 80, "neblina": 26}.get(clima, 0))
		* [0.25, 0.6, 1.0, 1.5][int(cfg["qualidade"])])
	while particulas.size() < alvo:
		particulas.append({"pos": Vector2(rng.randf() * vp.x,
			rng.randf() * vp.y), "tam": rng.randf_range(1.5, 3.5),
			"fase": rng.randf_range(0.0, TAU)})
	if particulas.size() > alvo:
		particulas.resize(alvo)
	for pt in particulas:
		var pos: Vector2 = pt["pos"]
		match clima:
			"chuva":
				pos += Vector2(-140.0, 620.0) * delta
			"neve":
				pos += Vector2(sin(Time.get_ticks_msec() / 600.0
					+ float(pt["fase"])) * 36.0, 74.0) * delta
			"areia":
				pos += Vector2(430.0, 26.0) * delta
			"cinzas":
				pos += Vector2(sin(Time.get_ticks_msec() / 500.0
					+ float(pt["fase"])) * 30.0, -58.0) * delta
			"neblina":
				pos += Vector2(22.0, 0.0) * delta
		if pos.y > vp.y + 24.0:
			pos.y = -20.0; pos.x = rng.randf() * vp.x
		if pos.y < -24.0:
			pos.y = vp.y + 18.0; pos.x = rng.randf() * vp.x
		if pos.x > vp.x + 30.0:
			pos.x = -26.0; pos.y = rng.randf() * vp.y
		if pos.x < -30.0:
			pos.x = vp.x + 24.0; pos.y = rng.randf() * vp.y
		pt["pos"] = pos

func _desenhar_clima(c: Control) -> void:
	# veu de luz do horario + particulas do clima + luzes da noite.
	# Chamado no fim de _desenhar_mundo (HUD fica por cima, sem veu).
	var vp := c.size
	var luz := _luz_ambiente()
	if luz.a > 0.005:
		c.draw_rect(Rect2(Vector2.ZERO, vp), luz)
	if clima == "chuva":
		c.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.25, 0.35, 0.55, 0.13))
	elif clima == "areia":
		c.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.85, 0.62, 0.30, 0.16))
	elif clima == "neblina":
		c.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.75, 0.82, 0.85, 0.20))
	for pt in particulas:
		var pos: Vector2 = pt["pos"]
		var tam: float = pt["tam"]
		match clima:
			"chuva":
				c.draw_line(pos, pos + Vector2(-3.5, 15.0),
					Color(0.75, 0.85, 1.0, 0.55), 1.6)
			"neve":
				c.draw_circle(pos, tam, Color(1, 1, 1, 0.92))
			"areia":
				c.draw_line(pos, pos + Vector2(17.0, 1.5),
					Color(0.92, 0.72, 0.42, 0.50), 2.0)
			"cinzas":
				c.draw_circle(pos, tam * 0.8,
					Color(0.55, 0.50, 0.48, 0.75) if int(pt["fase"] * 10.0) % 3
					else Color(1.0, 0.55, 0.20, 0.85))
			"neblina":
				c.draw_circle(pos, 66.0 + tam * 22.0,
					Color(0.82, 0.88, 0.90, 0.055))
	if _eh_noite() and int(cfg["qualidade"]) > 0:
		# lampioes da praca + janelas + luz no jogador (sem glow na Baixa)
		for i in 8:
			var ang := TAU * float(i) / 8.0
			var lp := _tela_pos(Vector2(512.5, 512.5)
				+ Vector2(cos(ang), sin(ang)) * 6.0) + Vector2(0, -26)
			if lp.x > -120 and lp.y > -120 and lp.x < vp.x + 120 \
					and lp.y < vp.y + 120:
				c.draw_texture_rect(glow_tex,
					Rect2(lp - Vector2(85, 85), Vector2(170, 170)),
					false, Color(1.0, 0.82, 0.45, 0.55))
		for cidade in MapaScript.CIDADES:
			var cx := int(cidade[1]); var cy := int(cidade[2])
			if Vector2(cx, cy).distance_to(cam) > 90.0:
				continue
			for gy in range(-6, 7):
				for gx in range(-6, 7):
					var ox := cx + gx * 9; var oy := cy + gy * 8
					var casa: Dictionary = mapa.casa_em(ox + 3, oy + 2)
					if casa.is_empty() or int(casa["ox"]) != ox \
							or int(casa["oy"]) != oy:
						continue
					for janela in [Vector2(ox + 1.5, oy + 4.5),
							Vector2(ox + 5.5, oy + 4.5)]:
						var jp := _tela_pos(janela)
						if jp.x < -60 or jp.y < -60 or jp.x > vp.x + 60 \
								or jp.y > vp.y + 60:
							continue
						c.draw_rect(Rect2(jp - Vector2(7, 9), Vector2(14, 18)),
							Color(1.0, 0.80, 0.38, 0.95))
						c.draw_texture_rect(glow_tex,
							Rect2(jp - Vector2(52, 52), Vector2(104, 104)),
							false, Color(1.0, 0.78, 0.40, 0.42))
		var centro := _tela_pos(p_pos)
		c.draw_texture_rect(glow_tex, Rect2(centro - Vector2(150, 150),
			Vector2(300, 300)), false, Color(1, 0.9, 0.7, 0.38))

# ---------- animacao (v10.4): andar/ataque/dano/morte/idle ----------
# Felipe: "personagem se movimenta e nao fica andando todo duro".
# v13.1: sprite desenhado INTEIRO (fatiar cabeca/tronco/pernas cortava
# o corpo andando — video do Felipe). Andar = frames reais do jogador /
# A-B dos monstros + balanco suave do corpo todo; NPC sem frames ganha
# o mesmo balanco. Direcao vira o sprite (esquerda espelha, cima
# escurece como costas). Ataque = investida, dano = flash + recuo,
# idle = respiracao, morte = cai e some.
func _anim_estado(chave: String) -> Dictionary:
	if not anim.has(chave):
		anim[chave] = {"pos_ant": Vector2(-999, -999), "fase": 0.0,
			"dir": Vector2(0, 1), "andando": false, "ataque_t": 0.0,
			"dano_t": 0.0, "vel": 0.0}
	return anim[chave]

func _atualizar_anim(chave: String, pos: Vector2, delta: float) -> void:
	var a := _anim_estado(chave)
	var ant: Vector2 = a["pos_ant"]
	if ant.x < -900.0:
		a["pos_ant"] = pos
		return
	var desloc := pos - ant
	var dist := desloc.length()
	a["pos_ant"] = pos
	a["vel"] = dist / maxf(delta, 0.001)
	a["andando"] = dist > 0.004
	if a["andando"]:
		a["dir"] = desloc.normalized()
		# v13.1: fase sincronizada com a distancia — 1 ciclo (2 passos)
		# a cada 2 tiles, 1 frame a cada 0.5 tile. Antes (dist*5.2 +
		# frame fase*1.6) o frame trocava ~38x/s e cortava/piscava.
		a["fase"] = float(a["fase"]) + dist * PI
	a["ataque_t"] = maxf(0.0, float(a["ataque_t"]) - delta)
	a["dano_t"] = maxf(0.0, float(a["dano_t"]) - delta)

func _desenhar_personagem(c: Control, pos: Vector2, tex: Texture2D, nome: String,
		cor_nome: Color, fracao_hp: float, escala := 1.0,
		tint := Color.WHITE, quadrado := false, chave := "") -> void:
	var centro := _tela_pos(pos)
	var w := tile_px * (1.18 if quadrado else 1.10) * escala
	var h := w if quadrado else tile_px * 1.46 * escala
	var a := _anim_estado(chave) if chave != "" else {}
	var andando: bool = bool(a.get("andando", false))
	var fase: float = float(a.get("fase", 0.0))
	var dir: Vector2 = a.get("dir", Vector2(0, 1))
	var tempo := Time.get_ticks_msec() / 1000.0
	# sombra encolhe quando o corpo sobe no passo
	var sobe := absf(sin(fase)) * 2.5 if andando else 0.0
	c.draw_circle(centro + Vector2(0, h * 0.34), w * (0.34 - sobe * 0.008),
		Color(0, 0, 0, 0.30))
	# idle: respiracao (escala vertical suave); andar: balanco lateral
	var respiro := 1.0 + sin(tempo * 2.2 + float(chave.hash() % 7)) * 0.015
	var balanco := sin(fase) * 1.4 if andando else 0.0
	# ataque: investida na direcao que encara; dano: recuo + flash
	var investida := Vector2.ZERO
	var at: float = float(a.get("ataque_t", 0.0))
	if at > 0.0:
		investida = dir * sin(clampf(at / 0.28, 0.0, 1.0) * PI) * tile_px * 0.42
	var dt_: float = float(a.get("dano_t", 0.0))
	if dt_ > 0.0:
		investida -= dir * (dt_ / 0.30) * tile_px * 0.16
		tint = tint.lerp(Color(1.6, 0.35, 0.30), clampf(dt_ / 0.30, 0.0, 1.0))
	# costas (andando pra cima): sprite mais escuro, sem rosto
	# (jogador tem frames por direcao: sem escurecer nem espelhar)
	if dir.y < -0.55 and chave != "jogador":
		tint = tint.darkened(0.22)
	var base := centro + investida + Vector2(balanco, -sobe)
	var espelha := dir.x < -0.35 and chave != "jogador"
	# corpo inteiro: leve inclinacao do passo girando pelos pes, sem cortar
	var inclinacao := sin(fase) * 0.035 if andando else 0.0
	c.draw_set_transform(base, inclinacao,
		Vector2(-1.0 if espelha else 1.0, 1.0))
	c.draw_texture_rect(tex, Rect2(-w * 0.5, -h * 0.72 * respiro,
		w, h * respiro), false, tint)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var topo := centro - Vector2(120.0, h * 0.72 + 8.0)
	c.draw_string_outline(fonte, topo, nome, HORIZONTAL_ALIGNMENT_CENTER,
		240.0, 15, 4, Color.BLACK)
	c.draw_string(fonte, topo, nome, HORIZONTAL_ALIGNMENT_CENTER, 240.0, 15, cor_nome)
	if fracao_hp >= 0.0 and fracao_hp < 1.0:
		var bw := 44.0 * escala
		var bp := centro + Vector2(-bw * 0.5, -h * 0.72 - 2.0)
		c.draw_rect(Rect2(bp, Vector2(bw, 5.0)), Color(0.12, 0.05, 0.05))
		c.draw_rect(Rect2(bp, Vector2(bw * clampf(fracao_hp, 0.0, 1.0), 5.0)),
			Color(0.25, 0.85, 0.30))

func _desenhar_mortes(c: Control) -> void:
	# animacao de morte: corpo cai de lado, achata e some
	for mo in mortes:
		var t: float = float(mo["t"])  # 0.7 -> 0
		var prog := 1.0 - t / 0.7
		var centro := _tela_pos(mo["pos"])
		var esc: float = float(mo["escala"])
		var w := tile_px * 1.18 * esc
		var h := w * (1.0 - prog * 0.72)
		var tint: Color = mo["tint"]
		tint.a = 1.0 - prog * 0.85
		c.draw_circle(centro + Vector2(0, 10), w * 0.36, Color(0, 0, 0, 0.3))
		c.draw_texture_rect(mo["tex"], Rect2(
			centro + Vector2(-w * 0.5 + prog * 12.0, -h * 0.30),
			Vector2(w, h)), false, tint)

# ---------- minimapa detalhado + mapa grande (v10.3) ----------
# Felipe: "quero igual o mapa que esta ali na esquerda" = minimapa de
# verdade, legivel: casinhas/telhados, ruas, muralha, lago, arvores.
# Tiles reais assados em Image 4px/tile com detalhe por tipo de tile
# (nao mais amostragem 2 em 2 com cor chapada = borrao). Toque abre o
# mapa grande da regiao com NPCs/hunts/spawns e legenda; +/- dao zoom.
func _hash_tile(x: int, y: int) -> int:
	return int(((x * 374761393 + y * 668265263) >> 13) & 255)

func _assar_mapa(cx: int, cy: int, span_x: int, span_y: int,
		px: int, z: int) -> ImageTexture:
	return ImageTexture.create_from_image(
		_assar_mapa_img(cx, cy, span_x, span_y, px, z, 1))

# Bake amostrado (step>1 pula tiles: span grande nao custa segundos).
func _assar_mapa_img(cx: int, cy: int, span_x: int, span_y: int,
		px: int, z: int, step: int) -> Image:
	var amostras_x := int(ceil(float(span_x) / float(step)))
	var amostras_y := int(ceil(float(span_y) / float(step)))
	var img := Image.create(amostras_x * px, amostras_y * px, false,
		Image.FORMAT_RGB8)
	for jj in amostras_y:
		_assar_linha(img, jj, cx, cy, span_x, span_y, px, z, step)
	return img

# Uma linha de amostras do bake. O mapa grande assa em FATIAS por frame
# (orcamento de ms no _process): abrir/zoom/z nunca bloqueiam a UI.
# (Thread nao serve: arrays const do mapa1024 nao sao thread-safe.)
func _assar_linha(img: Image, jj: int, cx: int, cy: int, span_x: int,
		span_y: int, px: int, z: int, step: int) -> void:
	var amostras_x := int(ceil(float(span_x) / float(step)))
	var x0 := cx - span_x / 2
	var y0 := cy - span_y / 2
	var j := jj * step
	for ii in amostras_x:
		var i := ii * step
		var tx := x0 + i + step / 2
		var ty := y0 + j + step / 2
		var b: int = mapa.bioma_em(tx, ty, z)
		var cor: Color = MapaScript.BIOMA_COR[b]
		var hsh := _hash_tile(tx, ty)
		# variacao deterministica por tile (grama/pedra nao chapadas)
		var v := 0.92 + float(hsh % 17) / 100.0
		cor = Color(cor.r * v, cor.g * v, cor.b * v)
		var ox := ii * px
		var oy := jj * px
		img.fill_rect(Rect2i(ox, oy, px, px), cor)
		if px == 1 or step > 1:
			continue  # amostrado: so cor base (detalhe e do zoom perto)
		var escura := cor.darkened(0.35)
		var clara := cor.lightened(0.30)
		match b:
			12:  # telhado: cumeeira + fileiras de telha
				img.fill_rect(Rect2i(ox, oy, px, 1), clara)
				img.fill_rect(Rect2i(ox, oy + px / 2, px, 1), escura)
				if px >= 4:
					img.fill_rect(Rect2i(ox + (hsh % px), oy + 1, 1, px - 1), escura)
			13:  # rua/pavimento: junta da pedra + xadrez
				if (tx + ty) % 2 == 0:
					img.fill_rect(Rect2i(ox, oy, px, px), cor.lightened(0.07))
				img.fill_rect(Rect2i(ox, oy + px - 1, px, 1), escura)
				img.fill_rect(Rect2i(ox + px - 1, oy, 1, px), escura)
			16, 24:  # parede/muralha: tijolo + topo claro
				img.fill_rect(Rect2i(ox, oy, px, 1), clara)
				img.fill_rect(Rect2i(ox, oy + px / 2, px, 1), escura)
				img.fill_rect(Rect2i(ox + ((ty % 2) * px / 2), oy, 1, px), escura)
			0, 28:  # agua/gelo: onda/brilho
				if hsh % 3 == 0:
					img.fill_rect(Rect2i(ox + 1, oy + px / 2, px - 2, 1), clara)
			22:  # arvore: copa redonda sobre grama
				img.fill_rect(Rect2i(ox, oy, px, px),
					MapaScript.BIOMA_COR[1].darkened(0.10))
				img.fill_rect(Rect2i(ox + 1, oy, px - 2, px - 1),
					Color(0.10, 0.36, 0.14))
				img.fill_rect(Rect2i(ox + 1, oy, px - 2, 1),
					Color(0.22, 0.55, 0.24))
			2:  # floresta: copas pontilhadas
				if hsh % 2 == 0:
					img.fill_rect(Rect2i(ox + 1, oy + 1, px - 2, px - 2),
						Color(0.12, 0.40, 0.16))
			27:  # estrada de terra: centro gasto
				img.fill_rect(Rect2i(ox + px / 4, oy, px / 2, px), clara)
			17, 26:  # madeira/ponte: tabuas
				img.fill_rect(Rect2i(ox, oy + px / 2, px, 1), escura)
				img.fill_rect(Rect2i(ox + px - 1, oy, 1, px), escura)
			20, 21:  # escada: degraus bem marcados
				img.fill_rect(Rect2i(ox, oy, px, px), Color(0.85, 0.70, 0.35))
				for d in 3:
					img.fill_rect(Rect2i(ox, oy + d * px / 3, px, 1),
						Color(0.35, 0.25, 0.12))
			10:  # lava: bolha clara
				if hsh % 4 == 0:
					img.fill_rect(Rect2i(ox + 1, oy + 1, 2, 2),
						Color(1.0, 0.75, 0.25))
			15, 23, 25:  # montanha/rocha/colina: face sombreada
				img.fill_rect(Rect2i(ox + px / 2, oy, px / 2, px), escura)
				img.fill_rect(Rect2i(ox, oy, px / 2, 1), clara)
			30, 11:  # cristal: brilho
				if hsh % 3 == 0:
					img.set_pixel(ox + px / 2, oy + px / 2, Color.WHITE)
			1, 7, 3, 4, 5, 6, 14:  # chao natural: pontinhos
				if hsh % 5 == 0:
					img.set_pixel(ox + hsh % px, oy + (hsh / 7) % px, escura)
				elif hsh % 7 == 0:
					img.set_pixel(ox + (hsh / 3) % px, oy + hsh % px, clara)

# ---------- camada BASE do mapa grande (v15) ----------
func _base_alvo() -> int:
	# prioridade: andar aberto no mapa sem base > z7 > andar atual >
	# andar do mapa > resto (subsolo primeiro, depois torres)
	if base_prioritaria >= 0 and not mapa_base_tex.has(base_prioritaria):
		return base_prioritaria
	if not mapa_base_tex.has(7):
		return 7
	if not mapa_base_tex.has(andar):
		return andar
	if mapa_aberto and not mapa_base_tex.has(mapa_andar):
		return mapa_andar
	for z in [8, 9, 10, 11, 12, 13, 14, 15, 6, 5, 4, 3, 2, 1, 0]:
		if not mapa_base_tex.has(z):
			return z
	return -1

func _priorizar_base(z: int) -> void:
	if not mapa_base_tex.has(z):
		base_prioritaria = z

func _base_grossa(z: int) -> Texture2D:
	# Geografia INSTANTANEA do andar (64x64, step16 = 4096 amostras,
	# ~0,14s aqui): abrir/trocar andar nunca mostra fundo solido/preto
	# esperando a base fina de 256px assar em fatias. A fina substitui
	# esta por cima, alinhada, quando pronta.
	if mapa_base_grossa.has(z):
		return mapa_base_grossa[z]
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for yy in 64:
		var ty := yy * 16 + 8
		for xx in 64:
			var tx := xx * 16 + 8
			var cor: Color = MapaScript.BIOMA_COR[mapa.bioma_em(tx, ty, z)]
			var v := 0.92 + float(_hash_tile(tx, ty) % 17) / 100.0
			img.set_pixel(xx, yy, Color(cor.r * v, cor.g * v, cor.b * v))
	var tex := ImageTexture.create_from_image(img)
	mapa_base_grossa[z] = tex
	return tex

func _bake_base_fatia(orcamento_ms: float) -> void:
	# assa linhas da base (256x256, step4) ate gastar o orcamento.
	# Chamado todo frame: ~3ms fora do mapa, mais com o mapa aberto.
	var t0 := Time.get_ticks_usec()
	var limite := int(orcamento_ms * 1000.0)
	while true:
		var alvo := _base_alvo()
		if alvo < 0:
			base_bake_z = -1
			base_bake_img = null
			return
		if base_bake_z != alvo or base_bake_img == null:
			# prioridade mudou: recomeca no andar certo (parcial e barato)
			base_bake_z = alvo
			base_bake_linha = 0
			base_bake_coluna = 0
			base_bake_ativo_usec = 0
			base_bake_img = Image.create(MAPA_BASE_TAM, MAPA_BASE_TAM,
				false, Image.FORMAT_RGB8)
		while base_bake_linha < MAPA_BASE_TAM:
			# segmentos de 16 amostras (~0,6ms): orcamento de verdade,
			# sem estourar o frame com uma linha inteira de bioma_em
			var fim_col := mini(base_bake_coluna + 16, MAPA_BASE_TAM)
			var ty := base_bake_linha * MAPA_BASE_STEP + MAPA_BASE_STEP / 2
			for ii in range(base_bake_coluna, fim_col):
				var tx := ii * MAPA_BASE_STEP + MAPA_BASE_STEP / 2
				var cor: Color = MapaScript.BIOMA_COR[
					mapa.bioma_em(tx, ty, base_bake_z)]
				var v := 0.92 + float(_hash_tile(tx, ty) % 17) / 100.0
				base_bake_img.set_pixel(ii, base_bake_linha,
					Color(cor.r * v, cor.g * v, cor.b * v))
			base_bake_coluna = fim_col
			if base_bake_coluna >= MAPA_BASE_TAM:
				base_bake_coluna = 0
				base_bake_linha += 1
			if Time.get_ticks_usec() - t0 >= limite:
				base_bake_ativo_usec += Time.get_ticks_usec() - t0
				return
		# andar pronto: textura + cor media exata + tempo ativo medido
		base_bake_ativo_usec += Time.get_ticks_usec() - t0
		mapa_base_tex[base_bake_z] = ImageTexture.create_from_image(
			base_bake_img)
		mapa_base_tempo_ms[base_bake_z] = \
			float(base_bake_ativo_usec) / 1000.0
		var soma := Vector3.ZERO
		for yy in range(0, MAPA_BASE_TAM, 4):
			for xx in range(0, MAPA_BASE_TAM, 4):
				var px := base_bake_img.get_pixel(xx, yy)
				soma += Vector3(px.r, px.g, px.b)
		soma /= float((MAPA_BASE_TAM / 4) * (MAPA_BASE_TAM / 4))
		mapa_base_cor[base_bake_z] = Color(soma.x, soma.y, soma.z)
		if base_bake_z == 7:
			print("MAPA BASE z7 pronta: %.1f ms ativos de bake" % \
				float(mapa_base_tempo_ms[7]))
		if base_prioritaria == base_bake_z:
			base_prioritaria = -1
		base_bake_z = -1
		base_bake_img = null
		if mapa_aberto:
			mapa_sujo = true
			if mapa_grande:
				mapa_grande.queue_redraw()
		if Time.get_ticks_usec() - t0 >= limite:
			return
		t0 = Time.get_ticks_usec()  # proximo andar, mesmo orcamento

func _cor_media_andar(z: int) -> Color:
	# fundo enquanto a base do andar nao assou: media amostrada (16x16)
	if mapa_base_cor.has(z):
		return mapa_base_cor[z]
	var soma := Vector3.ZERO
	var n := 0
	for yy in range(32, 1024, 64):
		for xx in range(32, 1024, 64):
			var cor: Color = MapaScript.BIOMA_COR[mapa.bioma_em(xx, yy, z)]
			soma += Vector3(cor.r, cor.g, cor.b)
			n += 1
	soma /= float(maxi(1, n))
	var media := Color(soma.x, soma.y, soma.z)
	mapa_base_cor[z] = media
	return media

func _clamp_mapa_centro() -> void:
	# centro preso p/ a vista nunca sair do mundo: crop da base sempre
	# dentro da textura e destino sempre o retangulo inteiro.
	var span_x: float = MAPA_SPANS[mapa_span]
	var span_y := span_x * 0.62
	mapa_centro.x = clampf(mapa_centro.x, span_x * 0.5,
		1024.0 - span_x * 0.5)
	mapa_centro.y = clampf(mapa_centro.y, span_y * 0.5,
		1024.0 - span_y * 0.5)

func _mapa_base_rect(centro: Vector2, span_x: float, span_y: float,
		tamanho: Vector2, tam_tex: int = MAPA_BASE_TAM) -> Dictionary:
	# crop exato centro/span na base (1024 tiles -> tam_tex px; 256 fina
	# ou 64 grossa) com destino = retangulo inteiro. Testavel headless.
	var escala := float(tam_tex) / 1024.0
	return {
		"destino": Rect2(Vector2.ZERO, tamanho),
		"origem": Rect2(
			(centro.x - span_x * 0.5) * escala,
			(centro.y - span_y * 0.5) * escala,
			span_x * escala, span_y * escala),
	}

func _minimap_span() -> Vector2i:
	var sx: int = MINIMAP_ZOOMS[minimap_zoom]
	return Vector2i(sx, maxi(10, int(round(sx * 104.0 / 284.0))))

func _atualizar_minimapa_tex(force := false) -> void:
	var centro := Vector3i(andar, int(floor(p_pos.x)), int(floor(p_pos.y)))
	if not force and minimap_tex and centro == minimap_centro:
		return
	minimap_centro = centro
	var span := _minimap_span()
	minimap_tex = _assar_mapa(centro.y, centro.z, span.x, span.y, 4, andar)

func _npcs_quest() -> Dictionary:
	# npc_id -> "!" disponivel / "?" ativa (marcador no mapa)
	var out := {}
	for q in SistemasScript.QUESTS:  # [id, nome, cidade, npc_id, ...]
		var estado: String = sis.estado_quest(String(q[0]))
		if estado == "disponivel":
			out[String(q[3])] = "!"
		elif estado == "ativa" and not out.has(String(q[3])):
			out[String(q[3])] = "?"
	return out

func _desenhar_minimapa(c: Control) -> void:
	var w := c.size.x; var h := c.size.y
	c.draw_rect(Rect2(0, 0, w, h), Color(0.04, 0.06, 0.10))
	if minimap_tex:
		c.draw_texture_rect(minimap_tex, Rect2(0, 0, w, h), false)
	var span := _minimap_span()
	var quest_npcs := _npcs_quest()
	# hunts do andar: AREA vermelha + nome + criaturas + pontos de respawn
	for hunt in MapaScript.HUNTS:
		if int(hunt[3]) != andar:
			continue
		var hp := Vector2((float(hunt[1]) - p_pos.x) / span.x + 0.5,
			(float(hunt[2]) - p_pos.y) / span.y + 0.5) * Vector2(w, h)
		var raio_px := float(hunt[4]) / span.x * w
		if hp.x < -raio_px or hp.y < -raio_px or hp.x > w + raio_px \
				or hp.y > h + raio_px:
			continue
		c.draw_circle(hp, raio_px, Color(0.9, 0.15, 0.12, 0.20))
		c.draw_arc(hp, raio_px, 0, TAU, 40, Color(0.95, 0.30, 0.25, 0.9), 1.6)
		for rp in _pontos_respawn(hunt):
			var pp := Vector2((rp.x - p_pos.x) / span.x + 0.5,
				(rp.y - p_pos.y) / span.y + 0.5) * Vector2(w, h)
			if pp.x >= 0 and pp.y >= 0 and pp.x < w and pp.y < h:
				c.draw_circle(pp, 2.6, Color(1, 0.35, 0.25))
				c.draw_arc(pp, 2.6, 0, TAU, 10, Color.WHITE, 0.9)
		if hp.x >= 0 and hp.y >= 0 and hp.x < w and hp.y < h:
			c.draw_circle(hp, 4.0, Color(0.9, 0.15, 0.12))
			c.draw_arc(hp, 4.0, 0, TAU, 16, Color.WHITE, 1.2)
			var rot := "%s: %s" % [String(hunt[0]),
				", ".join(PackedStringArray(hunt[5]))]
			c.draw_string_outline(fonte, hp + Vector2(-70, -raio_px - 3), rot,
				HORIZONTAL_ALIGNMENT_CENTER, 140.0, 11, 3, Color.BLACK)
			c.draw_string(fonte, hp + Vector2(-70, -raio_px - 3), rot,
				HORIZONTAL_ALIGNMENT_CENTER, 140.0, 11, Color(1, 0.82, 0.72))
	# cidades do andar: superficie no z7, subterranea no andar dela
	var cidades_minimap: Array = MapaScript.CIDADES if andar == 7 else \
		_cidades_subterraneas().filter(
			func(c): return int(c[3]) == andar)
	for cidade in cidades_minimap:
		var mp := Vector2((float(cidade[1]) - p_pos.x) / span.x + 0.5,
			(float(cidade[2]) - p_pos.y) / span.y + 0.5) * Vector2(w, h)
		if mp.x >= 0 and mp.y >= 0 and mp.x < w and mp.y < h:
			c.draw_circle(mp, 3.5, Color(1.0, 0.82, 0.3) if andar == 7
				else Color(0.80, 0.60, 1.0))
			c.draw_arc(mp, 3.5, 0, TAU, 12, Color(0.15, 0.10, 0.25), 1.0)
			c.draw_string_outline(fonte, mp + Vector2(-60, -7),
				String(cidade[0]), HORIZONTAL_ALIGNMENT_CENTER, 120.0, 11,
				3, Color.BLACK)
			c.draw_string(fonte, mp + Vector2(-60, -7), String(cidade[0]),
				HORIZONTAL_ALIGNMENT_CENTER, 120.0, 11, Color(1, 0.95, 0.75))
	# NPCs (dourado) e quest (!/? amarelo grande)
	for n in npcs:
		if int(n["andar"]) != andar:
			continue
		var np: Vector2 = n["pos"]
		var mp2 := Vector2((np.x - p_pos.x) / span.x + 0.5,
			(np.y - p_pos.y) / span.y + 0.5) * Vector2(w, h)
		if mp2.x < 0 or mp2.y < 0 or mp2.x >= w or mp2.y >= h:
			continue
		c.draw_circle(mp2, 3.0, Color(1.0, 0.85, 0.25))
		c.draw_arc(mp2, 3.0, 0, TAU, 12, Color(0.25, 0.18, 0.05), 1.0)
		var marca := String(quest_npcs.get(String(n["id"]), ""))
		if marca != "":
			c.draw_string_outline(fonte, mp2 + Vector2(-8, -6), marca,
				HORIZONTAL_ALIGNMENT_CENTER, 16.0, 16, 4, Color.BLACK)
			c.draw_string(fonte, mp2 + Vector2(-8, -6), marca,
				HORIZONTAL_ALIGNMENT_CENTER, 16.0, 16, Color(1.0, 0.85, 0.15))
	# marcadores do jogador (alfinete ciano) neste andar
	for mk in marcadores:
		if int(mk["z"]) != andar:
			continue
		var mp3 := Vector2((float(mk["x"]) - p_pos.x) / span.x + 0.5,
			(float(mk["y"]) - p_pos.y) / span.y + 0.5) * Vector2(w, h)
		if mp3.x >= 0 and mp3.y >= 0 and mp3.x < w and mp3.y < h:
			_desenhar_alfinete(c, mp3, 7.0)
	# jogador no centro (seta branca com contorno + ponto vermelho)
	var centro := Vector2(w * 0.5, h * 0.5)
	c.draw_circle(centro, 5.0, Color(1, 0.25, 0.2))
	c.draw_arc(centro, 7.0, 0, TAU, 20, Color.WHITE, 2.0)
	c.draw_string_outline(fonte, Vector2(w - 16, 15), "N",
		HORIZONTAL_ALIGNMENT_CENTER, 14.0, 13, 3, Color.BLACK)
	c.draw_string(fonte, Vector2(w - 16, 15), "N",
		HORIZONTAL_ALIGNMENT_CENTER, 14.0, 13, Color.WHITE)

func _zoom_minimapa(delta_zoom: int) -> void:
	minimap_zoom = clampi(minimap_zoom + delta_zoom, 0, MINIMAP_ZOOMS.size() - 1)
	_atualizar_minimapa_tex(true)
	if minimap:
		minimap.queue_redraw()

func _abrir_mapa_grande() -> void:
	# toque no minimapa abre o mapa no jogador, zoom que da pra arrastar
	mapa_aberto = true
	mapa_andar = andar
	mapa_centro = Vector2(512, 512) if MAPA_SPANS[mapa_span] >= 1024 else p_pos
	_clamp_mapa_centro()
	_priorizar_base(mapa_andar)
	_base_grossa(mapa_andar)  # geografia instantanea ao abrir
	_atualizar_cache_mapa()
	_assar_mapa_grande()  # cache ou fatias: abrir nao trava (v14.1)
	_atualizar_titulo_mapa()
	if mapa_overlay:
		mapa_overlay.visible = true
	if mapa_grande:
		mapa_grande.queue_redraw()

func _atualizar_cache_mapa() -> void:
	# quest !/? + vivos por hunt: 1x ao abrir e 1x/s (antes: todo frame)
	mapa_quest_cache = _npcs_quest()
	mapa_vivos_cache.clear()
	for hunt in MapaScript.HUNTS:
		mapa_vivos_cache[String(hunt[0])] = _vivos_na_hunt(hunt)

func _atualizar_titulo_mapa() -> void:
	if lbl_mapa_titulo:
		lbl_mapa_titulo.text = "MAPA — andar z%d · arraste p/ mover · toque = marcador · toque no marcador apaga" % mapa_andar

func _mudar_andar_mapa(dz: int) -> void:
	mapa_andar = clampi(mapa_andar + dz, 0, 15)
	_priorizar_base(mapa_andar)  # base do andar novo fura a fila
	_base_grossa(mapa_andar)  # e a grossa entra na hora, sem solido
	_assar_mapa_grande()
	_atualizar_titulo_mapa()
	if mapa_grande:
		mapa_grande.queue_redraw()

func _pontos_respawn(hunt: Array) -> Array:
	# pontos fixos onde os animais da hunt nascem/renascem (anel na area)
	var out: Array = []
	var centro := Vector2(float(hunt[1]), float(hunt[2]))
	out.append(centro)
	for i in 8:
		var ang := TAU * float(i) / 8.0
		out.append(centro + Vector2(cos(ang), sin(ang)) * float(hunt[4]) * 0.55)
	return out

func _vivos_na_hunt(hunt: Array) -> int:
	var n := 0
	var centro := Vector2(float(hunt[1]), float(hunt[2]))
	for m in sis.monstros_ativos:
		if int(m["andar"]) == int(hunt[3]) and String(m["estado"]) != "morto" \
				and (m["pos"] as Vector2).distance_to(centro) <= float(hunt[4]):
			n += 1
	return n

func _desenhar_alfinete(c: Control, pos: Vector2, r: float) -> void:
	c.draw_circle(pos + Vector2(0, -r), r * 0.72, Color(0.15, 0.85, 0.95))
	c.draw_arc(pos + Vector2(0, -r), r * 0.72, 0, TAU, 20, Color.WHITE, 1.6)
	c.draw_colored_polygon(PackedVector2Array([pos + Vector2(-r * 0.45, -r * 0.45),
		pos + Vector2(r * 0.45, -r * 0.45), pos]), Color(0.15, 0.85, 0.95))
	c.draw_circle(pos + Vector2(0, -r), r * 0.30, Color.WHITE)

func _mapa_tile_de_tela(c: Control, tela_pos: Vector2) -> Vector2:
	var span_x: float = MAPA_SPANS[mapa_span]
	var span_y := span_x * 0.62
	return mapa_centro + Vector2((tela_pos.x / c.size.x - 0.5) * span_x,
		(tela_pos.y / c.size.y - 0.5) * span_y)

func _mapa_input(ev: InputEvent) -> void:
	# arrastar move o mapa (pan); toque curto cria/apaga marcador; roda = zoom
	if not mapa_grande:
		return
	var c := mapa_grande
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom_mapa_grande(-1); return
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom_mapa_grande(1); return
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			_mapa_comecar_arrasto(mb.position)
		else:
			_mapa_soltar(mb.position)
	elif ev is InputEventMouseMotion and mapa_arrastando:
		_mapa_arrastar((ev as InputEventMouseMotion).position)
	# v14.1: SEM ScreenTouch/Drag aqui — o iOS emula mouse do toque e os
	# dois eventos juntos criavam+apagavam o marcador e reiniciavam o pan.

func _mapa_comecar_arrasto(pos: Vector2) -> void:
	mapa_arrastando = true
	mapa_drag_ini = pos
	mapa_centro_ini = mapa_centro
	mapa_moveu = 0.0

func _mapa_arrastar(pos: Vector2) -> void:
	if not mapa_grande:
		return
	var delta := pos - mapa_drag_ini
	mapa_moveu = maxf(mapa_moveu, delta.length())
	var span_x: float = MAPA_SPANS[mapa_span]
	var span_y := span_x * 0.62
	mapa_centro = mapa_centro_ini - Vector2(
		delta.x / mapa_grande.size.x * span_x,
		delta.y / mapa_grande.size.y * span_y)
	_clamp_mapa_centro()
	# pan NAO assa nada: a BASE (andar inteiro) e recortada no centro
	# novo na hora, cobrindo tudo; detalhe volta quando alinhar (v15)
	mapa_sujo = true
	mapa_grande.queue_redraw()

func _mapa_soltar(pos: Vector2) -> void:
	var foi_toque := mapa_arrastando and mapa_moveu < 14.0
	mapa_arrastando = false
	if foi_toque:
		_alternar_marcador(_mapa_tile_de_tela(mapa_grande, pos))
	elif mapa_centro.distance_to(mapa_tex_centro) > MAPA_SPANS[mapa_span] * 0.18:
		_assar_mapa_grande()  # so ao soltar, em fatias
	mapa_sujo = true
	if mapa_grande:
		mapa_grande.queue_redraw()

func _alternar_marcador(tile: Vector2) -> void:
	# toque perto de marcador existente apaga; senao cria (max 20, salvo)
	for i in marcadores.size():
		var mk: Dictionary = marcadores[i]
		if int(mk["z"]) == mapa_andar and Vector2(float(mk["x"]),
				float(mk["y"])).distance_to(tile) < 14.0:
			marcadores.remove_at(i)
			_log("Marcador removido.")
			_save()
			return
	if marcadores.size() >= 20:
		marcadores.pop_front()
	var nome := "Marcador %d" % (marcadores.size() + 1)
	var cidade: String = mapa.cidade_mais_perto(int(tile.x), int(tile.y)) \
		if mapa_andar == 7 else _cidade_subterranea_perto(
			int(tile.x), int(tile.y), mapa_andar)
	if cidade != "":
		nome = cidade
	marcadores.append({"x": int(round(tile.x)), "y": int(round(tile.y)),
		"z": mapa_andar, "nome": nome})
	_log("Marcador: %s (%d, %d, z%d)" % [nome, int(tile.x), int(tile.y),
		mapa_andar])
	_save()

func _fechar_mapa_grande() -> void:
	mapa_aberto = false
	if mapa_overlay:
		mapa_overlay.visible = false

func _zoom_mapa_grande(delta_zoom: int) -> void:
	mapa_span = clampi(mapa_span + delta_zoom, 0, MAPA_SPANS.size() - 1)
	if MAPA_SPANS[mapa_span] >= 1024:
		mapa_centro = Vector2(512, 512)
	_clamp_mapa_centro()
	_priorizar_base(mapa_andar)
	_base_grossa(mapa_andar)  # geografia instantanea ao abrir
	# zoom mantem o centro atual (nao teleporta pro jogador)
	_assar_mapa_grande()
	if mapa_grande:
		mapa_grande.queue_redraw()

func _mapa_chave_cache() -> String:
	# centro arredondado p/ grade: pan pequeno reusa a mesma textura
	var span_x: int = MAPA_SPANS[mapa_span]
	var grade := maxi(16, span_x / 4)
	return "%d_%d_%d_%d" % [mapa_andar, span_x,
		int(round(mapa_centro.x / grade)) * grade,
		int(round(mapa_centro.y / grade)) * grade]

func _assar_mapa_grande() -> void:
	# v14.1: NAO assa na thread principal. Cache hit = instantaneo;
	# miss = bake em fatias por frame e a textura velha segue desenhada
	# deslocada/escalada (pan/zoom respondem na hora, botoes vivos).
	mapa_sujo = true
	var chave := _mapa_chave_cache()
	if mapa_cache.has(chave):
		var ent: Dictionary = mapa_cache[chave]
		mapa_tex = ent["tex"]; mapa_tex_centro = ent["centro"]
		mapa_tex_span = int(ent["span"]); mapa_tex_andar = int(ent["andar"])
		mapa_bake_centro = mapa_tex_centro
		mapa_carregando = false
		mapa_bake_gen += 1  # cancela bake pendente de outra regiao
		return
	mapa_bake_gen += 1
	mapa_carregando = true
	var span_x: int = MAPA_SPANS[mapa_span]
	var span_y := int(round(span_x * 0.62))
	var step: int = MAPA_STEPS[mapa_span]
	var px := 4 if step == 1 else 3
	mapa_bake_centro = mapa_centro
	bake_params = {"gen": mapa_bake_gen, "chave": chave,
		"cx": int(floor(mapa_centro.x)), "cy": int(floor(mapa_centro.y)),
		"span_x": span_x, "span_y": span_y, "px": px, "z": mapa_andar,
		"step": step, "centro": mapa_centro,
		"amostras_y": int(ceil(float(span_y) / float(step)))}
	bake_img = Image.create(
		int(ceil(float(span_x) / float(step))) * px,
		int(ceil(float(span_y) / float(step))) * px, false,
		Image.FORMAT_RGB8)
	bake_linha = 0

func _bake_fatia() -> void:
	# assa linhas ate gastar ~6ms; resto fica pros proximos frames
	if not mapa_carregando or bake_img == null:
		return
	var t0 := Time.get_ticks_msec()
	while bake_linha < int(bake_params["amostras_y"]):
		_assar_linha(bake_img, bake_linha, int(bake_params["cx"]),
			int(bake_params["cy"]), int(bake_params["span_x"]),
			int(bake_params["span_y"]), int(bake_params["px"]),
			int(bake_params["z"]), int(bake_params["step"]))
		bake_linha += 1
		if Time.get_ticks_msec() - t0 >= 6:
			return
	var img := bake_img
	bake_img = null
	_bake_mapa_pronto(int(bake_params["gen"]), String(bake_params["chave"]),
		img, bake_params["centro"], int(bake_params["span_x"]),
		int(bake_params["z"]))

func _bake_mapa_pronto(gen: int, chave: String, img: Image,
		centro: Vector2, span_x: int, andar_bake: int) -> void:
	var tex := ImageTexture.create_from_image(img)
	mapa_cache[chave] = {"tex": tex, "centro": centro, "span": span_x,
		"andar": andar_bake}
	mapa_cache_ordem.erase(chave)
	mapa_cache_ordem.append(chave)
	while mapa_cache_ordem.size() > 10:
		mapa_cache.erase(mapa_cache_ordem.pop_front())
	if gen == mapa_bake_gen:
		mapa_tex = tex; mapa_tex_centro = centro
		mapa_tex_span = span_x; mapa_tex_andar = andar_bake
		mapa_carregando = false
		mapa_sujo = true
		if mapa_grande:
			mapa_grande.queue_redraw()

func _desenhar_mapa_grande(c: Control) -> void:
	# mapa grande da regiao: tiles detalhados + casinhas (telhado real do
	# tile), NPCs com nome, hunts/spawns com criaturas, cidades, jogador.
	var w := c.size.x; var h := c.size.y
	var span_x: float = MAPA_SPANS[mapa_span]
	var span_y := span_x * 0.62
	# v15: fundo = cor media do andar (nunca preto). Por cima, a BASE do
	# andar inteiro recortada no centro/span atuais cobre TODO o
	# retangulo — pan/zoom/z trocam na hora (cache por andar), sem
	# textura velha deslocada e sem texto de espera.
	c.draw_rect(Rect2(0, 0, w, h), _cor_media_andar(mapa_andar))
	var base_tex: Texture2D = mapa_base_tex.get(mapa_andar, null)
	if base_tex == null:
		base_tex = _base_grossa(mapa_andar)  # geografia ja, sem solido
	if base_tex:
		var tam_tex := int(base_tex.get_width())
		var rects := _mapa_base_rect(mapa_centro, span_x, span_y,
			Vector2(w, h), tam_tex)
		var origem: Rect2 = rects["origem"]
		if origem.position.x >= 0.0 and origem.position.y >= 0.0 \
				and origem.end.x <= tam_tex \
				and origem.end.y <= tam_tex:
			c.draw_texture_rect_region(base_tex, rects["destino"],
				origem)
		else:
			# centro fora do clamp (so via codigo): recorta o que existe
			# no sub-retangulo certo; o resto fica na cor media.
			var recorte := origem.intersection(
				Rect2(0, 0, tam_tex, tam_tex))
			if recorte.size.x > 0.0 and recorte.size.y > 0.0:
				var destino := Rect2(
					(recorte.position - origem.position) / origem.size
						* Vector2(w, h),
					recorte.size / origem.size * Vector2(w, h))
				c.draw_texture_rect_region(base_tex, destino, recorte)
	else:
		_priorizar_base(mapa_andar)
	# detalhe por cima SO quando pronto, do mesmo andar e alinhado com
	# a vista atual (mesmo span, centro perto): senao a base segura.
	if mapa_tex and mapa_tex_andar == mapa_andar \
			and mapa_tex_span == int(span_x) \
			and mapa_tex_centro.distance_to(mapa_centro) <= span_x * 0.20:
		var tam := Vector2(w, h)
		var pos_tex := Vector2(w, h) * 0.5 + Vector2(
			(mapa_tex_centro.x - mapa_centro.x) / span_x * w,
			(mapa_tex_centro.y - mapa_centro.y) / span_y * h) - tam * 0.5
		c.draw_texture_rect(mapa_tex, Rect2(pos_tex, tam), false)
	var conv := func(pos: Vector2) -> Vector2:
		return Vector2((pos.x - mapa_centro.x) / span_x + 0.5,
			(pos.y - mapa_centro.y) / span_y + 0.5) * Vector2(w, h)
	var quest_npcs := mapa_quest_cache
	# hunts/spawns do andar: circulo da area + nome + criaturas
	for hunt in MapaScript.HUNTS:
		if int(hunt[3]) != mapa_andar:
			continue
		var hp: Vector2 = conv.call(Vector2(float(hunt[1]), float(hunt[2])))
		var raio_px := float(hunt[4]) / span_x * w
		if hp.x < -raio_px or hp.y < -raio_px or hp.x > w + raio_px \
				or hp.y > h + raio_px:
			continue
		c.draw_circle(hp, raio_px, Color(0.9, 0.15, 0.12, 0.16))
		c.draw_arc(hp, raio_px, 0, TAU, 48, Color(0.95, 0.30, 0.25, 0.85), 2.0)
		c.draw_circle(hp, 5.0, Color(0.9, 0.15, 0.12))
		# pontos de respawn dos animais (onde nascem/renascem)
		for rp in _pontos_respawn(hunt):
			var pp: Vector2 = conv.call(rp)
			if pp.x >= 0 and pp.y >= 0 and pp.x < w and pp.y < h:
				c.draw_circle(pp, 4.0, Color(1, 0.35, 0.25))
				c.draw_arc(pp, 4.0, 0, TAU, 12, Color.WHITE, 1.2)
		var rotulo := String(hunt[0])
		var rotulo2 := "respawn: %s · vivos %d" % [
			", ".join(PackedStringArray(hunt[5])),
			int(mapa_vivos_cache.get(String(hunt[0]), 0))]
		c.draw_string_outline(fonte, hp + Vector2(-170, -raio_px - 22), rotulo,
			HORIZONTAL_ALIGNMENT_CENTER, 340.0, 15, 4, Color.BLACK)
		c.draw_string(fonte, hp + Vector2(-170, -raio_px - 22), rotulo,
			HORIZONTAL_ALIGNMENT_CENTER, 340.0, 15, Color(1, 0.80, 0.72))
		c.draw_string_outline(fonte, hp + Vector2(-170, -raio_px - 6), rotulo2,
			HORIZONTAL_ALIGNMENT_CENTER, 340.0, 13, 4, Color.BLACK)
		c.draw_string(fonte, hp + Vector2(-170, -raio_px - 6), rotulo2,
			HORIZONTAL_ALIGNMENT_CENTER, 340.0, 13, Color(1, 0.92, 0.82))
	# entradas de caverna (superficie)
	if mapa_andar == 7:
		for entrada in MapaScript.ENTRADAS:
			var ep: Vector2 = conv.call(
				Vector2(float(entrada[0]), float(entrada[1])))
			if ep.x >= 0 and ep.y >= 0 and ep.x < w and ep.y < h:
				c.draw_rect(Rect2(ep - Vector2(6, 6), Vector2(12, 12)),
					Color(0.12, 0.10, 0.16))
				c.draw_rect(Rect2(ep - Vector2(6, 6), Vector2(12, 12)),
					Color(0.80, 0.85, 1.0), false, 2.0)
				c.draw_string_outline(fonte, ep + Vector2(-50, 22), "Caverna",
					HORIZONTAL_ALIGNMENT_CENTER, 100.0, 12, 3, Color.BLACK)
				c.draw_string(fonte, ep + Vector2(-50, 22), "Caverna",
					HORIZONTAL_ALIGNMENT_CENTER, 100.0, 12,
					Color(0.85, 0.90, 1.0))
	# cidades com nome: superficie no z7, subterranea no andar dela
	var cidades_mapa: Array = MapaScript.CIDADES if mapa_andar == 7 else \
		_cidades_subterraneas().filter(
			func(cd): return int(cd[3]) == mapa_andar)
	for cidade in cidades_mapa:
		var cp: Vector2 = conv.call(
			Vector2(float(cidade[1]), float(cidade[2])))
		if cp.x < -80 or cp.y < -40 or cp.x > w + 80 or cp.y > h + 40:
			continue
		c.draw_circle(cp, 5.0, Color(1.0, 0.82, 0.3) if mapa_andar == 7
			else Color(0.80, 0.60, 1.0))
		c.draw_arc(cp, 5.0, 0, TAU, 16, Color(0.25, 0.18, 0.05), 1.5)
		c.draw_string_outline(fonte, cp + Vector2(-90, -12),
			String(cidade[0]), HORIZONTAL_ALIGNMENT_CENTER, 180.0, 17,
			5, Color.BLACK)
		c.draw_string(fonte, cp + Vector2(-90, -12), String(cidade[0]),
			HORIZONTAL_ALIGNMENT_CENTER, 180.0, 17, Color(1, 0.92, 0.60))
	# NPCs com nome (+ !/? de quest)
	for n in npcs:
		if int(n["andar"]) != mapa_andar:
			continue
		var np: Vector2 = conv.call(n["pos"])
		if np.x < 0 or np.y < 0 or np.x >= w or np.y >= h:
			continue
		c.draw_circle(np, 4.5, Color(1.0, 0.85, 0.25))
		c.draw_arc(np, 4.5, 0, TAU, 14, Color(0.25, 0.18, 0.05), 1.2)
		var marca := String(quest_npcs.get(String(n["id"]), ""))
		if span_x >= 220 and marca == "":
			continue  # zoom longe: so quest marcada, nome so de perto
		var nome := String(n["nome"]) + (" " + marca if marca != "" else "")
		c.draw_string_outline(fonte, np + Vector2(-60, -9), nome,
			HORIZONTAL_ALIGNMENT_CENTER, 120.0, 13, 4, Color.BLACK)
		c.draw_string(fonte, np + Vector2(-60, -9), nome,
			HORIZONTAL_ALIGNMENT_CENTER, 120.0, 13,
			Color(1.0, 0.88, 0.35) if marca != "" else Color(1, 0.97, 0.85))
	# marcadores do jogador neste andar (alfinete + nome/coords)
	for mk in marcadores:
		if int(mk["z"]) != mapa_andar:
			continue
		var mp4: Vector2 = conv.call(Vector2(float(mk["x"]), float(mk["y"])))
		if mp4.x < -60 or mp4.y < -60 or mp4.x > w + 60 or mp4.y > h + 60:
			continue
		_desenhar_alfinete(c, mp4, 13.0)
		var rot_mk := "%s (%d,%d)" % [String(mk["nome"]), int(mk["x"]),
			int(mk["y"])]
		c.draw_string_outline(fonte, mp4 + Vector2(-80, 24), rot_mk,
			HORIZONTAL_ALIGNMENT_CENTER, 160.0, 14, 4, Color.BLACK)
		c.draw_string(fonte, mp4 + Vector2(-80, 24), rot_mk,
			HORIZONTAL_ALIGNMENT_CENTER, 160.0, 14, Color(0.65, 0.95, 1.0))
	# jogador (so se estiver neste andar)
	if andar != mapa_andar:
		return
	var jp: Vector2 = conv.call(p_pos)
	c.draw_circle(jp, 7.0, Color(1, 0.25, 0.2))
	c.draw_arc(jp, 10.0, 0, TAU, 24, Color.WHITE, 2.5)
	c.draw_string_outline(fonte, jp + Vector2(-50, -16), "VOCE",
		HORIZONTAL_ALIGNMENT_CENTER, 100.0, 14, 4, Color.BLACK)
	c.draw_string(fonte, jp + Vector2(-50, -16), "VOCE",
		HORIZONTAL_ALIGNMENT_CENTER, 100.0, 14, Color.WHITE)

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


func _estilo(cor: Color, borda: Color, raio := 6, largura_borda := 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = cor
	sb.border_color = borda
	sb.set_border_width_all(largura_borda)
	sb.set_corner_radius_all(raio)
	return sb

func _slot(parent: Control, pos: Vector2, lado: float) -> Dictionary:
	# slot classico: fundo escuro, borda dourada, icone, quantidade, nome
	var painel := Panel.new()
	painel.position = pos; painel.size = Vector2(lado, lado)
	painel.add_theme_stylebox_override("panel",
		_estilo(Color(0.13, 0.10, 0.07, 0.96), Color(0.72, 0.55, 0.30), 5))
	parent.add_child(painel)
	var icon := TextureRect.new()
	icon.position = Vector2(5, 3); icon.size = Vector2(lado - 10, lado - 16)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	painel.add_child(icon)
	var qty := _label(painel, "", Vector2(lado - 26, 1), 14,
		Color(1, 0.95, 0.75))
	qty.size = Vector2(24, 18)
	qty.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var nome := _label(painel, "", Vector2(1, lado - 15), 9,
		Color(0.92, 0.88, 0.78))
	nome.size = Vector2(lado - 2, 14)
	nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var btn := Button.new()
	btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	btn.focus_mode = Control.FOCUS_NONE
	var vazio := StyleBoxEmpty.new()
	btn.add_theme_stylebox_override("normal", vazio)
	btn.add_theme_stylebox_override("hover", vazio)
	btn.add_theme_stylebox_override("pressed",
		_estilo(Color(1, 0.9, 0.5, 0.25), Color(1, 0.9, 0.5), 5))
	painel.add_child(btn)
	return {"painel": painel, "icon": icon, "qty": qty, "nome": nome,
		"btn": btn, "item": ""}

func _barra(parent: Control, pos: Vector2, tam: Vector2, cor: Color) -> ColorRect:
	var bg := ColorRect.new(); bg.position = pos; bg.size = tam
	bg.color = Color(0.08, 0.06, 0.05)
	parent.add_child(bg)
	var moldura := Panel.new(); moldura.position = pos; moldura.size = tam
	moldura.add_theme_stylebox_override("panel",
		_estilo(Color(0, 0, 0, 0), Color(0.72, 0.55, 0.30), 4, 1))
	moldura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(moldura)
	var fill := ColorRect.new(); fill.position = pos + Vector2(1, 1)
	fill.size = tam - Vector2(2, 2); fill.color = cor
	parent.add_child(fill)
	fill.set_meta("bg", bg)
	fill.set_meta("moldura", moldura)
	return fill

func _botao_acao(parent: Control, texto: String, icone: Texture2D,
		cor: Color, acao: Callable) -> Label:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(78, 66)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_stylebox_override("normal",
		_estilo(cor, Color(0.90, 0.75, 0.45), 10))
	btn.add_theme_stylebox_override("pressed",
		_estilo(cor.lightened(0.35), Color(1, 0.95, 0.6), 10))
	btn.add_theme_stylebox_override("hover",
		_estilo(cor.lightened(0.15), Color(0.90, 0.75, 0.45), 10))
	btn.pressed.connect(acao)
	parent.add_child(btn)
	if icone:
		var tr := TextureRect.new()
		tr.position = Vector2(23, 4); tr.size = Vector2(32, 32)
		tr.texture = icone
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(tr)
	var l := _label(btn, texto, Vector2(0, 38), 15, Color.WHITE)
	l.size = Vector2(78, 24)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _cabecalho(parent: Control, texto: String, y: float) -> void:
	var faixa := ColorRect.new()
	faixa.position = Vector2(8, y); faixa.size = Vector2(300, 22)
	faixa.color = Color(0.22, 0.16, 0.10, 0.95)
	parent.add_child(faixa)
	var l := _label(parent, texto, Vector2(8, y + 1), 15, Color(1, 0.88, 0.58))
	l.size = Vector2(300, 20)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _build_hud() -> void:
	# HUD classico v10.2: painel direito continuo (minimapa, vida/mana,
	# equipamento em slots, inventario em grade, skills com barras),
	# missoes + battle list a esquerda, chat embaixo, hotkeys grandes.
	var layer := CanvasLayer.new(); layer.layer = 10; add_child(layer)
	var hud := Control.new(); hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	hud_root = hud
	get_viewport().size_changed.connect(func() -> void: _aplicar_hud())
	# ---------- painel direito continuo ----------
	var dir := Panel.new()
	dir.add_theme_stylebox_override("panel",
		_estilo(Color(0.10, 0.08, 0.06, 0.94), Color(0.85, 0.65, 0.30), 0, 3))
	hud.add_child(dir)
	hud_dir = dir
	_anchor(dir, 1, 0, 1, 1, -316, 0, 0, 0)
	_label(dir, "H4 MIRAGEM", Vector2(12, 4), 19, Color(1, 0.88, 0.55))
	lbl_nivel = _label(dir, "Lv. 1", Vector2(210, 5), 17, Color(0.9, 1, 0.9))
	# minimapa
	var mm_bg := Panel.new(); mm_bg.position = Vector2(12, 32)
	mm_bg.size = Vector2(292, 112)
	mm_bg.add_theme_stylebox_override("panel",
		_estilo(Color(0.04, 0.06, 0.10), Color(0.72, 0.55, 0.30), 5))
	dir.add_child(mm_bg)
	minimap = MiniMapa.new(); minimap.jogo = self
	minimap.position = Vector2(4, 4); minimap.size = Vector2(284, 104)
	minimap.mouse_filter = Control.MOUSE_FILTER_STOP
	minimap.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed \
				and ev.button_index == MOUSE_BUTTON_LEFT:
			_abrir_mapa_grande())
	mm_bg.add_child(minimap)
	lbl_minimap = _label(dir, "Capital Miragem", Vector2(16, 34), 13,
		Color(1, 0.95, 0.75))
	lbl_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# zoom +/- do minimapa (canto inferior direito, botoes tocaveis)
	for zb in [["+", -1, Vector2(216, 72)], ["-", 1, Vector2(252, 72)]]:
		var btn_z := Button.new()
		btn_z.text = String(zb[0])
		btn_z.position = zb[2]; btn_z.size = Vector2(32, 32)
		btn_z.add_theme_font_size_override("font_size", 20)
		btn_z.add_theme_stylebox_override("normal",
			_estilo(Color(0.10, 0.08, 0.06, 0.88), Color(0.85, 0.65, 0.30), 6))
		btn_z.add_theme_stylebox_override("hover",
			_estilo(Color(0.22, 0.16, 0.10, 0.95), Color(0.95, 0.78, 0.45), 6))
		btn_z.add_theme_stylebox_override("pressed",
			_estilo(Color(0.35, 0.25, 0.12, 0.95), Color(1.0, 0.85, 0.5), 6))
		var dz := int(zb[1])
		btn_z.pressed.connect(func() -> void: _zoom_minimapa(dz))
		mm_bg.add_child(btn_z)
	# vida / mana / xp (v15: comprimido p/ caber 8 slots de equipamento
	# no painel direito 316x720 sem sobrepor inventario/skills; no
	# expand do iPhone sobra altura embaixo, nada se move)
	if icones.has("vida"):
		var iv := TextureRect.new(); iv.position = Vector2(12, 146)
		iv.size = Vector2(24, 24); iv.texture = icones["vida"]
		iv.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		iv.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		dir.add_child(iv)
	bar_hp = _barra(dir, Vector2(44, 147), Vector2(260, 20), Color(0.88, 0.12, 0.14))
	lbl_hp = _label(dir, "", Vector2(44, 148), 15)
	lbl_hp.size = Vector2(260, 18)
	lbl_hp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if icones.has("mana"):
		var im := TextureRect.new(); im.position = Vector2(12, 170)
		im.size = Vector2(24, 24); im.texture = icones["mana"]
		im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		im.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		dir.add_child(im)
	bar_mp = _barra(dir, Vector2(44, 171), Vector2(260, 18), Color(0.15, 0.42, 1.0))
	lbl_mp = _label(dir, "", Vector2(44, 172), 14)
	lbl_mp.size = Vector2(260, 16)
	lbl_mp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar_xp = _barra(dir, Vector2(44, 192), Vector2(260, 8), Color(0.55, 0.35, 0.95))
	lbl_xp = _label(dir, "", Vector2(44, 201), 12, Color(0.85, 0.80, 1))
	lbl_ouro = _label(dir, "", Vector2(170, 201), 13, Color(1, 0.88, 0.45))
	# equipamento em 8 slots (4x2, 60px): arma/escudo/armadura/capacete,
	# calca/bota/anel/mochila — rotulo do slot aparece quando vazio
	_cabecalho(dir, "Equipamento", 220)
	var slots_eq := [["arma", "Arma"], ["escudo", "Escudo"],
		["armadura", "Armadura"], ["capacete", "Capacete"],
		["calca", "Calca"], ["bota", "Bota"], ["anel", "Anel"],
		["mochila", "Mochila"]]
	equip_slots.clear()
	for i in slots_eq.size():
		var slot := _slot(dir,
			Vector2(14 + (i % 4) * 74, 246 + (i / 4) * 64), 60)
		slot["rotulo"] = slots_eq[i][1]
		equip_slots[slots_eq[i][0]] = slot
		var slot_id := String(slots_eq[i][0])
		(slot["btn"] as Button).name = "SlotEquip_" + slot_id
		(slot["btn"] as Button).gui_input.connect(
			func(ev: InputEvent) -> void:
				_item_gui_input(ev, "equip", slot_id))
	# inventario em grade 5x3 (tocar: equipavel equipa, usavel usa)
	_cabecalho(dir, "Inventario", 376)
	inv_slots.clear()
	for i in 15:
		var slot2 := _slot(dir, Vector2(14 + (i % 5) * 59, 402 + (i / 5) * 53), 48)
		inv_slots.append(slot2)
		var idx := i
		(slot2["btn"] as Button).name = "SlotInv_%d" % idx
		(slot2["btn"] as Button).gui_input.connect(
			func(ev: InputEvent) -> void:
				_item_gui_input(ev, "inventario", idx))
	lbl_inv = _label(dir, "", Vector2(14, 558), 12, Color(0.9, 0.88, 0.8))
	# skills com barras de progresso (7 linhas de 16px: termina em ~710)
	_cabecalho(dir, "Skills", 576)
	skill_rows.clear()
	for i in SistemasScript.SKILLS.size():
		var y := 602.0 + i * 16.0
		var l := _label(dir, "", Vector2(14, y), 12)
		l.size = Vector2(128, 15)
		var b := _barra(dir, Vector2(146, y + 2), Vector2(158, 11),
			Color(0.35, 0.80, 0.40))
		skill_rows.append({"lbl": l, "bar": b})
	# ---------- esquerda: missoes + battle list ----------
	var ms := _panel(hud, Rect2(0, 0, 10, 10))
	hud_ms = ms
	_anchor(ms, 0, 0, 0, 0, 12, 10, 262, 118)
	_label(ms, "Missoes", Vector2(12, 6), 16, Color(1, 0.85, 0.5))
	lbl_mission = _label(ms, "", Vector2(12, 30), 13)
	lbl_mission.size = Vector2(228, 74)
	lbl_mission.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var bt := _panel(hud, Rect2(0, 0, 10, 10))
	hud_bt = bt
	_anchor(bt, 0, 0, 0, 0, 12, 126, 262, 286)
	_label(bt, "Battle List", Vector2(12, 6), 16, Color(1, 0.65, 0.55))
	battle_rows.clear()
	for i in 5:
		var y2 := 34.0 + i * 25.0
		var l2 := _label(bt, "", Vector2(12, y2), 13)
		l2.size = Vector2(140, 18)
		var b2 := _barra(bt, Vector2(156, y2 + 3), Vector2(82, 11),
			Color(0.30, 0.85, 0.35))
		battle_rows.append({"lbl": l2, "bar": b2})
	lbl_top = _label(hud, "", Vector2(0, 6), 14, Color(0.85, 1.0, 0.85))
	_anchor(lbl_top, 0.5, 0, 0.5, 0, -260, 6, 260, 28)
	lbl_top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# ---------- chat embaixo ----------
	var ch := _panel(hud, Rect2(0, 0, 10, 10))
	hud_chat = ch
	_anchor(ch, 0, 1, 1, 1, 178, -118, -330, -10)
	_label(ch, "Padrao    Global    Comercio    Guild    Party",
		Vector2(14, 5), 13, Color(0.95, 0.88, 0.65))
	lbl_chat = _label(ch, "", Vector2(14, 27), 13)
	lbl_chat.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl_chat.offset_left = 14; lbl_chat.offset_top = 27
	lbl_chat.offset_right = -12; lbl_chat.offset_bottom = -40
	lbl_chat.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	chat_input = LineEdit.new()
	chat_input.name = "ChatGlobalInput"
	chat_input.placeholder_text = "Chat Global: digite e aperte Enter..."
	chat_input.max_length = 200
	chat_input.add_theme_font_size_override("font_size", 14)
	chat_input.add_theme_stylebox_override("normal",
		_estilo(Color(0.05, 0.04, 0.03, 0.95), Color(0.72, 0.55, 0.30), 5))
	chat_input.anchor_left = 0; chat_input.anchor_right = 1
	chat_input.anchor_top = 1; chat_input.anchor_bottom = 1
	chat_input.offset_left = 12; chat_input.offset_right = -12
	chat_input.offset_top = -34; chat_input.offset_bottom = -6
	chat_input.text_submitted.connect(_enviar_chat_local)
	ch.add_child(chat_input)
	# ---------- hotkeys grandes (botoes de verdade) ----------
	var acoes := HBoxContainer.new()
	hud_acoes = acoes
	acoes.add_theme_constant_override("separation", 8)
	hud.add_child(acoes)
	_anchor(acoes, 0.5, 1, 0.5, 1, -292, -196, 292, -126)
	_botao_acao(acoes, "Atacar", icones.get("espada"),
		Color(0.42, 0.26, 0.10, 0.92), func() -> void: _attack())
	_botao_acao(acoes, "Fogo", icones_extra.get("cristal"),
		Color(0.72, 0.24, 0.07, 0.92), func() -> void: _skill(0))
	_botao_acao(acoes, "Gelo", icones.get("mana"),
		Color(0.13, 0.36, 0.80, 0.92), func() -> void: _skill(1))
	_botao_acao(acoes, "Curar", icones.get("vida"),
		Color(0.14, 0.55, 0.28, 0.95), func() -> void: _curar_magia())
	lbl_btn_pocao = _botao_acao(acoes, "Pocao", icones.get("pocao_vida"),
		Color(0.68, 0.14, 0.20, 0.95), func() -> void: _potion())
	lbl_btn_pao = _botao_acao(acoes, "Pao", icones_extra.get("pao"),
		Color(0.55, 0.40, 0.16, 0.92), func() -> void: _comer())
	_botao_acao(acoes, "Falar", icones.get("mochila"),
		Color(0.30, 0.30, 0.42, 0.92), func() -> void: _talk())
	# joystick canto esquerdo (v16: base/knob centrados no mesmo ponto,
	# tamanho/opacidade da config; toque tratado em _unhandled_input)
	joy_base = _round(hud, "", 0, 1, 34, -166, 154, -46, 60,
		Color(0.1, 0.1, 0.12, 0.45), 20)
	joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_knob = _round(hud, "✥", 0, 1, 66, -134, 122, -78, 28,
		Color(0.25, 0.22, 0.16, 0.9), 24)
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_mapa_grande(layer)
	_build_overlays_v11(layer)
	# botao Menu (casa/guild/party/vocacao) sob a battle list
	var btn_menu := Button.new(); btn_menu.text = "Menu: Casa / Guild / Party"
	btn_menu.add_theme_font_size_override("font_size", 15)
	btn_menu.add_theme_stylebox_override("normal",
		_estilo(Color(0.16, 0.10, 0.06, 0.95), Color(0.85, 0.65, 0.30), 8))
	btn_menu.pressed.connect(func() -> void: _abrir_menu())
	hud.add_child(btn_menu)
	btn_menu_hud = btn_menu
	_anchor(btn_menu, 0, 0, 0, 0, 12, 292, 262, 332)
	# v16: pause/config logo abaixo do menu, sempre alcancavel
	btn_pause_hud = Button.new()
	btn_pause_hud.name = "BtnPause"
	btn_pause_hud.text = "❚❚  Pause / Config"
	btn_pause_hud.focus_mode = Control.FOCUS_NONE
	btn_pause_hud.add_theme_font_size_override("font_size", 16)
	btn_pause_hud.add_theme_stylebox_override("normal",
		_estilo(Color(0.16, 0.10, 0.06, 0.95), Color(0.85, 0.65, 0.30), 8))
	btn_pause_hud.add_theme_stylebox_override("pressed",
		_estilo(Color(0.40, 0.26, 0.12, 0.95), Color(1.0, 0.85, 0.5), 8))
	btn_pause_hud.pressed.connect(func() -> void: _abrir_pause())
	hud.add_child(btn_pause_hud)
	_anchor(btn_pause_hud, 0, 0, 0, 0, 12, 340, 262, 384)
	btn_montaria_hud = Button.new()
	btn_montaria_hud.name = "BtnMontaria"
	btn_montaria_hud.text = "Montaria"
	btn_montaria_hud.focus_mode = Control.FOCUS_NONE
	btn_montaria_hud.add_theme_font_size_override("font_size", 16)
	btn_montaria_hud.add_theme_stylebox_override("normal",
		_estilo(Color(0.16, 0.10, 0.06, 0.95), Color(0.85, 0.65, 0.30), 8))
	btn_montaria_hud.add_theme_stylebox_override("pressed",
		_estilo(Color(0.40, 0.26, 0.12, 0.95), Color(1.0, 0.85, 0.5), 8))
	btn_montaria_hud.pressed.connect(func() -> void: _alternar_montaria())
	hud.add_child(btn_montaria_hud)
	_anchor(btn_montaria_hud, 0, 0, 0, 0, 12, 392, 262, 436)
	# v18 barra de boss/rival + objetivo (topo, centro)
	boss_bar = Panel.new(); boss_bar.name = "BossBar"; boss_bar.visible = false
	boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_bar.add_theme_stylebox_override("panel",
		_estilo(Color(0.10, 0.04, 0.04, 0.92), Color(0.95, 0.70, 0.30), 8, 2))
	hud.add_child(boss_bar)
	_anchor(boss_bar, 0.5, 0, 0.5, 0, -230, 34, 230, 82)
	boss_bar_lbl = _label(boss_bar, "", Vector2(10, 3), 16, Color(1, 0.88, 0.55))
	boss_bar_lbl.size = Vector2(440, 20)
	boss_bar_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bb_bg := ColorRect.new(); bb_bg.color = Color(0.25, 0.08, 0.08)
	bb_bg.position = Vector2(12, 27); bb_bg.size = Vector2(436, 13)
	boss_bar.add_child(bb_bg)
	boss_bar_fill = ColorRect.new(); boss_bar_fill.color = Color(0.92, 0.22, 0.18)
	boss_bar_fill.position = Vector2(12, 27); boss_bar_fill.size = Vector2(436, 13)
	boss_bar.add_child(boss_bar_fill)
	lbl_objetivo = _label(hud, "", Vector2(0, 86), 15, Color(1, 0.95, 0.75))
	lbl_objetivo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_anchor(lbl_objetivo, 0.5, 0, 0.5, 0, -320, 86, 320, 112)
	lbl_objetivo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# v19: botao Online sob a montaria + telas online (topo da layer)
	var btn_online := Button.new()
	btn_online.name = "BtnOnline"
	btn_online.text = "Online: Amigos / Party / Casas"
	btn_online.focus_mode = Control.FOCUS_NONE
	btn_online.add_theme_font_size_override("font_size", 15)
	btn_online.add_theme_stylebox_override("normal",
		_estilo(Color(0.08, 0.16, 0.20, 0.95), Color(0.45, 0.85, 1.0), 8))
	btn_online.add_theme_stylebox_override("pressed",
		_estilo(Color(0.14, 0.30, 0.38, 0.95), Color(0.7, 0.95, 1.0), 8))
	btn_online.pressed.connect(func() -> void: _abrir_painel_online("amigos"))
	hud.add_child(btn_online)
	_anchor(btn_online, 0, 0, 0, 0, 12, 444, 262, 488)
	btn_lan_hud = Button.new()
	btn_lan_hud.name = "BtnLan"
	btn_lan_hud.text = "Mundo LAN: criar / entrar"
	btn_lan_hud.focus_mode = Control.FOCUS_NONE
	btn_lan_hud.add_theme_font_size_override("font_size", 15)
	btn_lan_hud.add_theme_stylebox_override("normal",
		_estilo(Color(0.08, 0.20, 0.14, 0.95), Color(0.45, 1.0, 0.65), 8))
	btn_lan_hud.add_theme_stylebox_override("pressed",
		_estilo(Color(0.14, 0.34, 0.22, 0.95), Color(0.7, 1.0, 0.8), 8))
	btn_lan_hud.pressed.connect(func() -> void: _abrir_lan())
	hud.add_child(btn_lan_hud)
	_anchor(btn_lan_hud, 0, 0, 0, 0, 12, 496, 262, 540)
	_build_pause()
	_build_inspecao()
	_build_container()
	_build_online(layer)
	_build_lan(layer)
	_refresh_hud(true)

func _build_mapa_grande(_layer: CanvasLayer) -> void:
	# overlay do mapa grande: toque no minimapa (ou tecla M) abre; X/Esc fecha
	# v14.1: CanvasLayer PROPRIA no topo (40) — nenhum overlay do HUD
	# (loja/menu/vocacao) fica por cima dos botoes do mapa.
	var camada := CanvasLayer.new(); camada.layer = 40; add_child(camada)
	mapa_overlay = Control.new()
	mapa_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	mapa_overlay.visible = false
	camada.add_child(mapa_overlay)
	var fundo := ColorRect.new()
	fundo.color = Color(0.02, 0.02, 0.05, 0.88)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	mapa_overlay.add_child(fundo)
	var titulo := _label(mapa_overlay, "MAPA — arraste p/ mover · toque = marcador",
		Vector2(24, 22), 20, Color(1, 0.88, 0.55))
	titulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_mapa_titulo = titulo
	mapa_grande = MapaGrande.new(); mapa_grande.jogo = self
	mapa_grande.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mapa_grande.mouse_filter = Control.MOUSE_FILTER_STOP
	mapa_grande.gui_input.connect(_mapa_input)
	mapa_overlay.add_child(mapa_grande)
	_anchor(mapa_grande, 0, 0, 1, 1, 24, 80, -24, -64)
	var legenda := _label(mapa_overlay,
		"Arrastar: mover mapa · Toque: marcador (toque de novo apaga) · Vermelho: hunt + respawn · Dourado: cidade/NPC · Roxo: cidade subterranea (z8-15, no andar dela) · ! quest · z-/z+: andar",
		Vector2(24, 0), 15, Color(0.95, 0.92, 0.82))
	legenda.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	legenda.offset_left = 24; legenda.offset_top = -52
	legenda.offset_right = 1100; legenda.offset_bottom = -24
	legenda.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for zb in [["X", Vector2(-80, 14)], ["+", Vector2(-156, 14)],
			["-", Vector2(-232, 14)], ["z+", Vector2(-308, 14)],
			["z-", Vector2(-384, 14)]]:
		var btn := Button.new()
		btn.text = String(zb[0])
		btn.name = "BtnMapa_" + String(zb[0]).replace("+", "mais").replace("-", "menos")
		btn.size = Vector2(68, 54)
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_filter = Control.MOUSE_FILTER_STOP
		btn.add_theme_font_size_override("font_size", 26)
		btn.add_theme_stylebox_override("normal",
			_estilo(Color(0.16, 0.10, 0.06, 0.95), Color(0.85, 0.65, 0.30), 8))
		btn.add_theme_stylebox_override("pressed",
			_estilo(Color(0.40, 0.26, 0.12, 0.95), Color(1.0, 0.85, 0.5), 8))
		mapa_overlay.add_child(btn)
		var off: Vector2 = zb[1]
		_anchor(btn, 1, 0, 1, 0, off.x, off.y, off.x + 68, off.y + 54)
		if String(zb[0]) == "X":
			btn.pressed.connect(func() -> void: _fechar_mapa_grande())
		elif String(zb[0]) == "+":
			btn.pressed.connect(func() -> void: _zoom_mapa_grande(-1))
		elif String(zb[0]) == "-":
			btn.pressed.connect(func() -> void: _zoom_mapa_grande(1))
		elif String(zb[0]) == "z+":
			btn.pressed.connect(func() -> void: _mudar_andar_mapa(1))
		else:
			btn.pressed.connect(func() -> void: _mudar_andar_mapa(-1))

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
		l.offset_left = 0; l.offset_top = 0
		l.offset_right = 0; l.offset_bottom = 0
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

func _nome_curto(id: String) -> String:
	var nome := SistemasScript.nome_item(id)
	return nome.split(" ")[0] if nome.length() > 11 else nome

func _refresh_hud(force := false) -> void:
	if not lbl_hp:
		return
	var j: Dictionary = sis.jogador
	bar_hp.size.x = 258.0 * clampf(
		float(int(j["hp"])) / float(maxi(1, int(j["hp_max"]))), 0.0, 1.0)
	bar_mp.size.x = 258.0 * clampf(
		float(int(j["mp"])) / float(maxi(1, int(j["mp_max"]))), 0.0, 1.0)
	if not force and hud_t > 0.0:
		return
	hud_t = 0.15
	lbl_nivel.text = "Lv. %d" % int(j["nivel"])
	lbl_hp.text = "Vida %d / %d" % [int(j["hp"]), int(j["hp_max"])]
	lbl_mp.text = "Mana %d / %d" % [int(j["mp"]), int(j["mp_max"])]
	var xp_atual := SistemasScript.xp_total_para_nivel_jogador(int(j["nivel"]))
	var xp_prox := SistemasScript.xp_total_para_nivel_jogador(int(j["nivel"]) + 1)
	bar_xp.size.x = 258.0 * clampf(float(int(j["xp"]) - xp_atual)
		/ float(maxi(1, xp_prox - xp_atual)), 0.0, 1.0)
	lbl_xp.text = "XP %d" % int(j["xp"])
	lbl_ouro.text = "%d ouro" % int(j["ouro"])
	var hh := int(hora_jogo); var mm2 := int((hora_jogo - hh) * 60.0)
	lbl_top.text = "%d FPS · %s · (%d, %d, z%d) · %02d:%02d%s" % [
		Engine.get_frames_per_second(),
		MapaScript.BIOMA_NOME[maxi(cur_bioma, 0)], int(p_pos.x),
		int(p_pos.y), andar, hh, mm2,
		" · " + clima if clima != "limpo" else ""]
	lbl_mission.text = "%s

Criaturas eliminadas: %d" % [
		sis.quest_atual(), int(j["kills"])]
	var lugar := ""
	if andar == 7:
		lugar = mapa.cidade_mais_perto(int(p_pos.x), int(p_pos.y))
	elif andar > 7:
		lugar = _cidade_subterranea_perto(int(p_pos.x), int(p_pos.y), andar)
	if lugar == "":
		lugar = MapaScript.BIOMA_NOME[maxi(cur_bioma, 0)]
	lbl_minimap.text = "%s · andar %d" % [lugar, andar]
	if lbl_btn_pocao:
		lbl_btn_pocao.text = "Pocao x%d" % sis.mochila_contar("pocao_vida")
	if lbl_btn_pao:
		lbl_btn_pao.text = "Pao x%d" % sis.mochila_contar("pao")
	# skills com barra
	for i in skill_rows.size():
		var xp_skill := int(sis.skill_xp[i])
		var nv := SistemasScript.nivel_por_xp(xp_skill)
		(skill_rows[i]["lbl"] as Label).text = "%s  nv %d" % [
			SistemasScript.SKILLS[i], nv]
		var ini := SistemasScript.xp_para_nivel(nv)
		var fim := SistemasScript.xp_para_nivel(nv + 1)
		(skill_rows[i]["bar"] as ColorRect).size.x = 156.0 * clampf(
			float(xp_skill - ini) / float(maxi(1, fim - ini)), 0.0, 1.0)
	# battle list: monstros perto, alvo destacado
	var perto: Array = []
	for m in sis.monstros_ativos:
		if String(m["estado"]) != "morto" and int(m["andar"]) == andar \
				and (m["pos"] as Vector2).distance_to(p_pos) < 14.0:
			perto.append(m)
	perto.sort_custom(func(a, b):
		return (a["pos"] as Vector2).distance_to(p_pos) \
			< (b["pos"] as Vector2).distance_to(p_pos))
	for i in battle_rows.size():
		var l: Label = battle_rows[i]["lbl"]
		var b: ColorRect = battle_rows[i]["bar"]
		if i < perto.size():
			var m: Dictionary = perto[i]
			l.text = ("> " if int(m["uid"]) == sis.alvo_uid else "") \
				+ String(m["nome"])
			l.add_theme_color_override("font_color",
				Color(1, 0.45, 0.4) if int(m["uid"]) == sis.alvo_uid
				else Color.WHITE)
			b.size.x = 80.0 * clampf(float(int(m["hp"]))
				/ float(maxi(1, int(m["hp_max"]))), 0.0, 1.0)
			b.visible = true
			(b.get_meta("bg") as Control).visible = true
			(b.get_meta("moldura") as Control).visible = true
		else:
			l.text = "—" if i == 0 else ""
			b.visible = false
			(b.get_meta("bg") as Control).visible = false
			(b.get_meta("moldura") as Control).visible = false
	# equipamento + inventario: so redesenha slots se mudou (FPS)
	var assinatura := str(sis.equipamento) + "|" + str(sis.mochila) \
		+ "|" + str(int(j["ouro"]))
	if assinatura == inv_assinatura and not force:
		return
	inv_assinatura = assinatura
	for slot_id in equip_slots:
		var item_id := String(sis.equipamento.get(slot_id, ""))
		var slot: Dictionary = equip_slots[slot_id]
		slot["item"] = item_id
		(slot["icon"] as TextureRect).texture = _icon_item(item_id)
		(slot["nome"] as Label).text = _nome_curto(item_id) \
			if item_id != "" else String(slot.get("rotulo", "(vazio)"))
		(slot["qty"] as Label).text = ""
	for i in inv_slots.size():
		var slot2: Dictionary = inv_slots[i]
		if i < sis.mochila.size():
			var item: Dictionary = sis.mochila[i]
			var item_id2 := String(item["id"])
			slot2["item"] = item_id2
			(slot2["icon"] as TextureRect).texture = _icon_item(item_id2)
			(slot2["qty"] as Label).text = "x%d" % int(item["qtd"]) \
				if int(item["qtd"]) > 1 else ""
			(slot2["nome"] as Label).text = _nome_curto(item_id2)
		else:
			slot2["item"] = ""
			(slot2["icon"] as TextureRect).texture = null
			(slot2["qty"] as Label).text = ""
			(slot2["nome"] as Label).text = ""
	lbl_inv.text = "Peso %.1f/%.0f kg · %d/%d slots" % [sis.peso_total(),
		sis.peso_maximo(), sis.slots_usados(), sis.slots_maximos()]

# ---------- gameplay ----------
func _process(delta: float) -> void:
	if not pronto or pausado:
		return  # v16 pause: mundo/IA/clima/animacao parados de verdade
	_checar_hold_item()
	swing_t = maxf(0.0, swing_t - delta)
	acao_cd = maxf(0.0, acao_cd - delta)
	hud_t = maxf(0.0, hud_t - delta)
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): dir.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): dir.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): dir.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): dir.y += 1
	var mag_analog := 1.0
	if joy.length() > 0.01:
		dir = joy
		mag_analog = 0.45 + 0.55 * joy.length()  # empurrar pouco = andar devagar
	var digitando := get_viewport().gui_get_focus_owner() is LineEdit
	if digitando or mapa_aberto or (loja_overlay and loja_overlay.visible) \
			or (menu_overlay and menu_overlay.visible) \
			or (insp_overlay and insp_overlay.visible) \
			or (cont_overlay and cont_overlay.visible) \
			or (online_overlay and online_overlay.visible) \
			or (painel_online_overlay and painel_online_overlay.visible) \
			or (perfil_overlay and perfil_overlay.visible) \
			or (lan_overlay and lan_overlay.visible) \
			or (vocacao_overlay and vocacao_overlay.visible):
		dir = Vector2.ZERO  # janela aberta/digitando: jogador parado
	if dir.length() > 0.01:
		dir = dir.normalized()
		facing = dir
		var vel := (6.4 if Input.is_key_pressed(KEY_SHIFT) else 4.6) * mag_analog
		vel *= 1.0 + sis.bonus_montaria()
		var antes := p_pos
		_mover(dir * vel * delta)
		var andou := antes.distance_to(p_pos)
		sis.registrar_movimento(andou)
		passo_t -= delta
		if andou > 0.001 and passo_t <= 0.0:
			passo_t = 0.34 if sis.montado else 0.42
			_tocar_sfx("galope" if sis.montado else "passo")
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
	_pegar_itens_chao_perto()
	_atualizar_npcs(delta)
	_atualizar_party(delta)
	_atualizar_musica()
	if int(sis.jogador["nivel"]) > nivel_visto:
		nivel_visto = int(sis.jogador["nivel"])
		_tocar_sfx("levelup")
		_log("LEVEL UP! Nivel %d" % nivel_visto)
	# v10.4: animacao por deslocamento real + relogio/clima
	if prova_path == "":
		_atualizar_anim("jogador", p_pos, delta)
	_anim_estado("jogador")["dir"] = facing
	for ni in npcs.size():
		_atualizar_anim("npc_%d" % ni, npcs[ni]["pos"], delta)
	for m in sis.monstros_ativos:
		if int(m["andar"]) == andar and String(m["estado"]) != "morto" \
				and (m["pos"] as Vector2).distance_to(p_pos) < [18.0, 26.0, 34.0, 44.0][int(cfg["qualidade"])]:
			_atualizar_anim("mon_%d" % int(m["uid"]), m["pos"], delta)
			if String(m["estado"]) == "atacando":
				var am := _anim_estado("mon_%d" % int(m["uid"]))
				if float(am["ataque_t"]) <= 0.0:
					am["ataque_t"] = 0.28
	for mo in mortes:
		mo["t"] = float(mo["t"]) - delta
	mortes = mortes.filter(func(mo): return float(mo["t"]) > 0.0)
	_atualizar_clima(delta)
	for ef in efeitos:
		ef["t"] = float(ef["t"]) - delta
	efeitos = efeitos.filter(func(e): return float(e["t"]) > 0.0)
	for num in numeros:
		num["t"] = float(num["t"]) - delta
	numeros = numeros.filter(func(n): return float(n["t"]) > 0.0)
	if online and online.conectado:
		for jr in online.jogadores_remotos:
			_atualizar_anim("remoto_" + str(jr["id"]), jr["pos"], delta)
	if lan and lan.ativo:
		for jr in lan.jogadores_remotos:
			_atualizar_anim("remoto_" + str(jr["id"]), jr["pos"], delta)
	if not alvo_remoto.is_empty() \
			and _remoto_por_id(alvo_remoto.get("id", "")).is_empty():
		alvo_remoto = {}
	if not digitando and Input.is_key_pressed(KEY_SPACE): _attack()
	if not digitando and Input.is_key_pressed(KEY_1): _skill(0)
	if not digitando and Input.is_key_pressed(KEY_2): _skill(1)
	if not digitando and Input.is_key_pressed(KEY_3): _skill(2)
	if not digitando and Input.is_key_pressed(KEY_Q): _potion()
	if not digitando and Input.is_key_pressed(KEY_R): _curar_magia()
	if not digitando and Input.is_key_pressed(KEY_F): _comer()
	if not digitando and Input.is_key_pressed(KEY_E): _talk()
	if Input.is_key_pressed(KEY_EQUAL) or Input.is_key_pressed(KEY_KP_ADD):
		tile_px = clampf(tile_px + delta * 22.0, 30.0, 58.0); grade_tile = Vector2i(-99, -99)
	if Input.is_key_pressed(KEY_MINUS) or Input.is_key_pressed(KEY_KP_SUBTRACT):
		tile_px = clampf(tile_px - delta * 22.0, 30.0, 58.0); grade_tile = Vector2i(-99, -99)
	minimap_t -= delta
	# v15: base do mapa assa em background desde o inicio (~3ms/frame
	# fora do mapa). Com o mapa aberto, orcamento maior; se a base do
	# andar aberto ainda falta, ela vai primeiro e o detalhe espera.
	if mapa_aberto and not mapa_base_tex.has(mapa_andar):
		_bake_base_fatia(14.0)
	else:
		_bake_base_fatia(2.0 if mapa_aberto and mapa_carregando \
			else 6.0 if mapa_aberto else 3.0)
		if mapa_carregando:
			_bake_fatia()  # ~6ms/frame: detalhe sem travar botoes/pan
	if mapa_aberto:
		# v14.1: mapa aberto nao redesenha mundo/minimapa por baixo nem o
		# mapa todo frame (era o "lento/travando dentro do mapa")
		mapa_redraw_t -= delta
		if mapa_redraw_t <= 0.0:
			mapa_redraw_t = 1.0
			_atualizar_cache_mapa()
			mapa_sujo = true
		if mapa_sujo and mapa_grande:
			mapa_sujo = false
			mapa_grande.queue_redraw()
	else:
		if minimap and minimap_t <= 0.0:
			minimap_t = [0.40, 0.25, 0.15, 0.08][int(cfg["qualidade"])]
			_atualizar_minimapa_tex()
			minimap.queue_redraw()
		if tela:
			tela.queue_redraw()
	tremor = maxf(0.0, tremor - delta * 2.2)
	_checar_bau_dungeon()
	_refresh_hud()
	_atualizar_boss_bar()

func _livre(pos: Vector2) -> bool:
	# caixa do jogador (raio 0.30 tile) nos 4 cantos: agua/lava/parede bloqueiam
	for canto in [Vector2(-0.30, -0.30), Vector2(0.30, -0.30),
			Vector2(-0.30, 0.30), Vector2(0.30, 0.30)]:
		var t: Vector2 = pos + canto
		if not mapa.andavel(int(floor(t.x)), int(floor(t.y)), andar):
			return false
		if _moveis_bloqueia(int(floor(t.x)), int(floor(t.y))):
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
	if _checar_portal_especial(tile):
		return
	var destino: Vector3i = mapa.portal_destino(tile.x, tile.y, andar)
	if destino.x < 0:
		portal_armado = true
		return
	if not portal_armado:
		return
	portal_armado = false
	_tocar_sfx("porta")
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
	var cidade: String = mapa.cidade_mais_perto(int(p_pos.x), int(p_pos.y)) \
		if andar == 7 else _cidade_subterranea_perto(
			int(p_pos.x), int(p_pos.y), andar)
	_log("Regiao: %s%s (z%d)" % [regiao,
		" - " + cidade if cidade != "" and regiao != "Cidade" else "", andar])

func _processar_eventos(eventos: Array) -> void:
	for ev in eventos:
		match String(ev.get("tipo", "")):
			"monstro_ferido":
				dano_por_uid[int(ev["uid"])] = int(dano_por_uid.get(
					int(ev["uid"]), 0)) + int(ev["dano"])
				_anim_estado("mon_%d" % int(ev["uid"]))["dano_t"] = 0.30
				var m: Dictionary = sis.monstro_por_uid(int(ev["uid"]))
				if not m.is_empty() and int(m["andar"]) == andar:
					numeros.append({"pos": m["pos"], "t": 0.9,
						"texto": "%d" % int(ev["dano"]),
						"cor": Color(1, 0.9, 0.4)})
			"monstro_morreu":
				var mm: Dictionary = sis.monstro_por_uid(int(ev.get("uid", -1)))
				if not mm.is_empty():
					mortes.append({"pos": mm["pos"], "t": 0.7,
						"tex": _sprite_do_monstro(mm),
						"escala": clampf(float(mm["escala"]), 0.55, 2.8),
						"tint": Color.WHITE if SPRITE_EXATO.has(String(mm["id"]))
							else (mm["cor"] as Color).lerp(Color.WHITE, 0.45)})
				_tocar_sfx("morte_monstro")
				_log("Derrotou %s! +%d XP. Loot no corpo — chegue perto." % [
					String(ev["nome"]), int(ev["xp"])])
				_party_xp_online(ev)
				dano_por_uid.erase(int(ev.get("uid", -1)))
				_save()
			"jogador_ferido":
				_tocar_sfx("dano")
				if int(ev["dano"]) >= 40:
					tremor = maxf(tremor, 0.45)
				_anim_estado("jogador")["dano_t"] = 0.30
				numeros.append({"pos": p_pos, "t": 0.9,
					"texto": "-%d" % int(ev["dano"]),
					"cor": Color(1, 0.35, 0.3)})
			"monstro_magia":
				efeitos.append({"pos": p_pos, "t": 0.45, "raio": 1.4,
					"cor": Color(0.75, 0.4, 1.0)})
			"ajuda_chamada":
				_log("A criatura chamou ajuda!")
			"critico":
				dano_por_uid[int(ev.get("uid", -1))] = int(dano_por_uid.get(
					int(ev.get("uid", -1)), 0)) + int(ev.get("dano", 0))
				_tocar_sfx("critico")
				var mc: Dictionary = sis.monstro_por_uid(int(ev.get("uid", -1)))
				if not mc.is_empty():
					numeros.append({"pos": mc["pos"], "t": 1.1,
						"texto": "CRIT %d!" % int(ev["dano"]),
						"cor": Color(1, 0.55, 0.15), "tam": 26})
			"boss_aggro":
				_tocar_sfx("rugido_boss"); tremor = 0.7
				_log("BOSS: %s acordou! Fase 1." % String(ev["nome"]))
			"boss_fase":
				_tocar_sfx("rugido_boss"); tremor = 1.0
				_log("%s entrou na FASE %d%s!" % [String(ev["nome"]),
					int(ev["fase"]),
					" — invocou lacaios!" if int(ev["fase"]) == 2 else " — furia total!"])
				efeitos.append({"pos": ev["pos"], "t": 0.45, "raio": 3.2,
					"cor": Color(1, 0.35, 0.15)})
			"boss_morreu":
				_tocar_sfx("vitoria"); tremor = 0.5
				_log("BOSS DERROTADO: %s! Trofeu no corpo." % String(ev["nome"]))
			"dungeon_onda":
				_tocar_sfx("sino_arena")
				_log("%s — onda %d/%d. Mate todos!" % [String(ev["nome"]),
					int(ev["onda"]), int(ev["total_ondas"])])
			"dungeon_boss":
				_tocar_sfx("rugido_boss"); tremor = 0.8
				_log("%s — o BOSS chegou!" % String(ev["nome"]))
			"dungeon_bau":
				_tocar_sfx("bau")
				_log("%s limpa! Bau no centro da arena — encoste pra abrir." % String(ev["nome"]))
			"pvp_vitoria":
				_tocar_sfx("vitoria")
				_log("VITORIA no duelo contra %s! +%d pontos (%s), +%d ouro, Medalha da Arena." % [
					String(ev["nome"]), int(ev["pontos"]), String(ev["titulo"]),
					int(ev["ouro"])])
				_save()
			"pvp_derrota":
				_tocar_sfx("derrota")
				_log("Derrota pra %s. Sem penalidade: renasceu na Capital (%s)." % [
					String(ev["nome"]), String(ev["titulo"])])
				_teleportar(Vector2(MapaScript.SPAWN.x + 0.5,
					MapaScript.SPAWN.z + 0.5), 7)
				_save()
			"pvp_pocao":
				_tocar_sfx("pocao")
				_log("%s tomou pocao!" % String(ev["nome"]))
			"desmontou":
				_log("Desmontou%s." % (" (montaria cansada)" if String(ev.get("motivo", "")) == "cansada" else " (dano)"))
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


func _atualizar_npcs(delta: float) -> void:
	# aldeoes passeiam pela praca; NPC de quest/trade fica no posto
	for n in npcs:
		if not bool(n.get("anda", false)):
			continue
		var nz := int(n.get("andar", 7))
		var pos: Vector2 = n["pos"]
		var alvo: Vector2 = n["alvo"]
		if pos.distance_to(alvo) < 0.4:
			n["pausa"] = float(n["pausa"]) - delta
			if float(n["pausa"]) <= 0.0:
				n["pausa"] = rng.randf_range(1.0, 4.0)
				var ang := rng.randf_range(0.0, TAU)
				var raio := rng.randf_range(3.0, 16.0)
				var cand: Vector2 = (n["casa_pos"] as Vector2) \
					+ Vector2(cos(ang), sin(ang)) * raio
				if mapa.andavel(int(cand.x), int(cand.y), nz):
					n["alvo"] = cand
		else:
			var passo := (alvo - pos).normalized() * 1.6 * delta
			var novo := pos + passo
			if mapa.andavel(int(novo.x), int(novo.y), nz):
				n["pos"] = novo
			else:
				n["alvo"] = pos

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
				_tocar_sfx("loot")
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
	if lan and lan.ativo and not alvo_remoto.is_empty():
		var jl := _remoto_por_id(alvo_remoto.get("id", ""))
		if not jl.is_empty() and int(jl["z"]) == andar:
			if lan.mundo_modo != "pvp":
				_log("Mundo LAN PvE: sem ataque a jogador.")
				alvo_remoto = {}
				return
			if (jl["pos"] as Vector2).distance_to(p_pos) <= 2.4:
				if acao_cd > 0.0:
					return
				acao_cd = 0.9
				facing = ((jl["pos"] as Vector2) - p_pos).normalized()
				swing_t = 0.22
				_tocar_sfx("ataque")
				_anim_estado("jogador")["ataque_t"] = 0.28
				var rol: Dictionary = sis.rolar_dano_jogador()
				lan.atacar_pvp(str(jl["id"]), int(rol["dano"]))
				_log("PvP LAN: golpe em %s." % String(jl["nick"]))
				return
			_log("Alvo PvP longe: chegue perto de %s." % String(jl["nick"]))
			return
	if online and online.conectado and not alvo_remoto.is_empty():
		var jr := _remoto_por_id(alvo_remoto.get("id", ""))
		if not jr.is_empty() and int(jr["z"]) == andar:
			if online.mundo != "pvp":
				_log("Mundo PvE: sem ataque a jogador.")
				alvo_remoto = {}
				return
			if (jr["pos"] as Vector2).distance_to(p_pos) <= 2.4:
				if acao_cd > 0.0:
					return
				acao_cd = 0.9
				facing = ((jr["pos"] as Vector2) - p_pos).normalized()
				swing_t = 0.22
				_tocar_sfx("ataque")
				_anim_estado("jogador")["ataque_t"] = 0.28
				# dano PvP autoritativo no servidor (/api/pvp/atacar)
				var nick_alvo := String(jr["nick"])
				online.atacar_pvp(str(jr["id"]), func(r: Dictionary) -> void:
					if bool(r.get("ok", false)):
						var d: Dictionary = r.get("dados", {})
						_log("PvP: %d de dano em %s (HP %d)%s" % [int(d.get("dano", 0)), nick_alvo, int(d.get("alvo_hp", 0)), " — venceu!" if bool(d.get("morreu", false)) else ""])
					else:
						_log("PvP: " + String(r.get("erro", "ataque recusado"))))
				return
			_log("Alvo PvP longe: chegue perto de %s." % String(jr["nick"]))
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
	_tocar_sfx("ataque")
	_anim_estado("jogador")["ataque_t"] = 0.28
	var r: Dictionary = sis.atacar_alvo()
	_processar_eventos(r.get("eventos", []))
	if not bool(r.get("ok", false)) and String(r.get("motivo", "")) == "longe":
		_log("Alvo: %s — chegue perto pra bater." % String(m["nome"]))

func _skill(i: int) -> void:
	if acao_cd > 0.0:
		return
	acao_cd = 0.35
	var lista_magias: Array = sis.magias_da_vocacao()
	var magia_id: String = String(lista_magias[mini(i, lista_magias.size() - 1)]) \
		if not lista_magias.is_empty() else MAGIAS_BOTAO[i]
	if i == 2:  # botao Curar: magia de cura da vocacao
		for mid in lista_magias:
			if String(SistemasScript.magia_def(String(mid)).get("tipo", "")) == "cura":
				magia_id = String(mid)
				break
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
		_tocar_sfx("magia")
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

func _mostrar_cura(qtd: int) -> void:
	if qtd <= 0:
		return
	numeros.append({"pos": p_pos, "t": 0.9, "texto": "+%d" % qtd,
		"cor": Color(0.35, 1.0, 0.45)})
	efeitos.append({"pos": p_pos, "t": 0.45, "raio": 1.5,
		"cor": Color(0.35, 1.0, 0.45)})
	_refresh_hud(true)

func _usar_consumivel(item_id: String) -> void:
	if acao_cd > 0.0:
		return
	acao_cd = 0.35
	var hp_antes := int(sis.jogador["hp"])
	var r: Dictionary = sis.usar_item(item_id)
	if bool(r.get("ok", false)):
		var cura := int(sis.jogador["hp"]) - hp_antes
		_mostrar_cura(cura)
		_tocar_sfx("pocao")
		_log("%s usada (+%d HP). Restam %d." % [
			SistemasScript.nome_item(item_id), cura,
			sis.mochila_contar(item_id)])
		_save()
	elif String(r.get("motivo", "")) == "sem_item":
		_log("Sem %s. Comerciante da Capital vende." % \
			SistemasScript.nome_item(item_id))
	elif String(r.get("motivo", "")) == "hp_cheio":
		_log("Vida cheia, nao precisa curar.")
	elif String(r.get("motivo", "")) == "mp_cheio":
		_log("Mana cheia.")

func _potion() -> void:
	_usar_consumivel("pocao_vida")

func _comer() -> void:
	if sis.mochila_contar("pao") > 0:
		_usar_consumivel("pao")
	else:
		_usar_consumivel("carne_assada")

func _curar_magia() -> void:
	# Toque Restaurador (cura 120, 20 mana, nivel 5) com feedback verde
	var hp_antes := int(sis.jogador["hp"])
	_skill(2)
	var cura := int(sis.jogador["hp"]) - hp_antes
	if cura > 0:
		_mostrar_cura(cura)

# ---------- v17: segurar inspeciona / arrastar dropa ----------
func _build_inspecao() -> void:
	var camada := CanvasLayer.new(); camada.layer = 50; add_child(camada)
	insp_overlay = Control.new()
	insp_overlay.name = "InspecaoItem"
	insp_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	insp_overlay.visible = false
	camada.add_child(insp_overlay)
	var fundo := ColorRect.new()
	fundo.color = Color(0.02, 0.02, 0.05, 0.45)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fundo.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			_fechar_inspecao())
	insp_overlay.add_child(fundo)
	var painel := Panel.new()
	painel.add_theme_stylebox_override("panel",
		_estilo(Color(0.12, 0.09, 0.06, 0.98), Color(0.85, 0.65, 0.30), 10, 3))
	insp_overlay.add_child(painel)
	_anchor(painel, 0.5, 0.5, 0.5, 0.5, -290, -240, 290, 240)
	insp_icon = TextureRect.new()
	insp_icon.position = Vector2(24, 24); insp_icon.size = Vector2(96, 96)
	insp_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	insp_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	insp_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	insp_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	painel.add_child(insp_icon)
	insp_titulo = _label(painel, "", Vector2(136, 30), 26, Color(1, 0.88, 0.55))
	insp_titulo.size = Vector2(390, 76)
	insp_titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	insp_texto = _label(painel, "", Vector2(28, 140), 18,
		Color(0.96, 0.93, 0.85))
	insp_texto.size = Vector2(524, 268)
	insp_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	insp_rodape = _label(painel, "", Vector2(28, 420), 15,
		Color(0.85, 0.80, 0.65))
	insp_rodape.size = Vector2(524, 44)
	insp_rodape.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var btn_x := Button.new()
	btn_x.name = "BtnFecharInspecao"; btn_x.text = "X"
	btn_x.position = Vector2(516, 14); btn_x.size = Vector2(50, 50)
	btn_x.focus_mode = Control.FOCUS_NONE
	btn_x.add_theme_font_size_override("font_size", 24)
	btn_x.add_theme_stylebox_override("normal",
		_estilo(Color(0.22, 0.15, 0.08, 0.98), Color(0.85, 0.65, 0.30), 8))
	btn_x.pressed.connect(func() -> void: _fechar_inspecao())
	painel.add_child(btn_x)
	# fantasma do arrastar (segue o dedo, camada no topo)
	var camada_drag := CanvasLayer.new(); camada_drag.layer = 60
	add_child(camada_drag)
	drag_ghost = Panel.new()
	drag_ghost.name = "DragItemGhost"
	drag_ghost.size = Vector2(72, 72)
	drag_ghost.visible = false
	drag_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drag_ghost.add_theme_stylebox_override("panel",
		_estilo(Color(0.16, 0.12, 0.08, 0.88), Color(1.0, 0.85, 0.4), 8, 3))
	camada_drag.add_child(drag_ghost)
	drag_ghost_icon = TextureRect.new()
	drag_ghost_icon.position = Vector2(6, 2); drag_ghost_icon.size = Vector2(60, 48)
	drag_ghost_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	drag_ghost_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	drag_ghost_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	drag_ghost_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drag_ghost.add_child(drag_ghost_icon)
	drag_ghost_lbl = _label(drag_ghost, "", Vector2(-34, 52), 14,
		Color(1, 0.92, 0.65))
	drag_ghost_lbl.size = Vector2(140, 20)
	drag_ghost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	drag_ghost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _abrir_inspecao(item_id: String, contexto: String, extra := "") -> void:
	if item_id == "" or not insp_overlay:
		return
	insp_icon.texture = _icon_item(item_id)
	insp_titulo.text = SistemasScript.nome_item(item_id)
	var texto := SistemasScript.descricao_item(item_id)
	if extra != "":
		texto += "\n" + extra
	insp_texto.text = texto
	insp_rodape.text = {
		"inventario": "Toque usa/equipa · segure e arraste p/ o chao p/ dropar a pilha · X fecha",
		"equip": "Equipado · segure e arraste p/ o chao p/ dropar · X fecha",
		"loja": "Item do NPC: segurar so inspeciona, nao compra · X fecha",
		"chao": "Item no chao: encoste (depois de afastar) ou toque nele p/ pegar · X fecha",
	}.get(contexto, "X fecha")
	insp_overlay.visible = true

func _fechar_inspecao() -> void:
	if insp_overlay:
		insp_overlay.visible = false

func _item_do_hold(origem: String, chave: Variant) -> Dictionary:
	# {item_id, qtd} atuais da superficie tocada ("" = vazio)
	if origem == "inventario":
		var idx := int(chave)
		if idx < 0 or idx >= inv_slots.size():
			return {}
		var id := String(inv_slots[idx].get("item", ""))
		if id == "":
			return {}
		var qtd := 1
		if idx < sis.mochila.size() \
				and String(sis.mochila[idx].get("id", "")) == id:
			qtd = int(sis.mochila[idx].get("qtd", 1))
		return {"item_id": id, "qtd": qtd}
	if origem == "equip":
		var id2 := String(equip_slots.get(String(chave), {}).get("item", ""))
		return {"item_id": id2, "qtd": 1} if id2 != "" else {}
	if origem == "loja":
		return {"item_id": String(chave), "qtd": 1}
	return {}

func _item_gui_input(ev: InputEvent, origem: String, chave: Variant) -> void:
	# toque rapido: inventario usa/equipa, equip/loja inspeciona.
	# segurar 350ms: inspeciona a descricao. segurar+arrastar (fora da
	# loja): fantasma segue o dedo e soltar no chao dropa.
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		if mb.pressed:
			var atual := _item_do_hold(origem, chave)
			if atual.is_empty():
				hold_item = {}
				return
			hold_item = {"origem": origem, "chave": chave,
				"item_id": String(atual["item_id"]),
				"qtd": int(atual["qtd"]),
				"inicio_ms": Time.get_ticks_msec(),
				"pos_ini": mb.global_position, "estado": "aguardando"}
		else:
			if hold_item.is_empty():
				return
			var estado := String(hold_item.get("estado", ""))
			var h := hold_item
			hold_item = {}
			if estado == "arrastando":
				_soltar_drag_item(h, mb.global_position)
			elif estado == "inspecionando":
				pass  # descricao fica aberta ate X / toque fora
			elif origem == "inventario":
				_usar_slot_inventario(int(h["chave"]))
			elif origem == "equip" and String(h["chave"]) == "mochila":
				_abrir_container_equip()
			else:
				_inspecionar_hold(h)
	elif ev is InputEventMouseMotion and not hold_item.is_empty():
		var mm := ev as InputEventMouseMotion
		if String(hold_item["origem"]) == "loja":
			# arrastar na loja = rolar a lista, cancela a inspecao
			if mm.global_position.distance_to(hold_item["pos_ini"]) > 12.0:
				hold_item = {}
			return
		if String(hold_item["estado"]) != "arrastando" \
				and mm.global_position.distance_to(hold_item["pos_ini"]) \
					> DRAG_ITEM_PX:
			hold_item["estado"] = "arrastando"
			_fechar_inspecao()
			_mostrar_ghost(hold_item, mm.global_position)
		elif String(hold_item["estado"]) == "arrastando":
			_mover_ghost(mm.global_position)

func _inspecionar_hold(h: Dictionary) -> void:
	var item_id := String(h["item_id"])
	var extra := ""
	if String(h["origem"]) == "loja" and loja_npc != "":
		extra = "Neste NPC: compra por %d ouro" % \
			sis.preco_compra_npc(loja_npc, item_id)
		var venda: int = sis.preco_venda_npc(loja_npc, item_id)
		extra += " · ele paga %d pelo seu" % venda if venda > 0 \
			else " · ele nao compra esse tipo"
		extra += " · voce tem %d" % sis.mochila_contar(item_id)
	elif String(h["origem"]) == "inventario" and int(h["qtd"]) > 1:
		extra = "Na mochila: x%d (arrastar dropa a pilha toda)" % int(h["qtd"])
	_abrir_inspecao(item_id, String(h["origem"]), extra)

func _checar_hold_item() -> void:
	if hold_item.is_empty() or String(hold_item["estado"]) != "aguardando":
		return
	if Time.get_ticks_msec() - int(hold_item["inicio_ms"]) >= HOLD_ITEM_MS:
		hold_item["estado"] = "inspecionando"
		_inspecionar_hold(hold_item)

func _mostrar_ghost(h: Dictionary, pos: Vector2) -> void:
	if not drag_ghost:
		return
	drag_ghost_icon.texture = _icon_item(String(h["item_id"]))
	drag_ghost.visible = true
	_mover_ghost(pos)

func _mover_ghost(pos: Vector2) -> void:
	if not drag_ghost or not drag_ghost.visible:
		return
	drag_ghost.position = pos - Vector2(36, 36)
	drag_ghost_lbl.text = "Soltar aqui cancela" if _sobre_hud(pos) \
		else "Soltar: dropar no chao"

func _tile_drop(pos_tela: Vector2) -> Vector2i:
	# tile sob o dedo, limitado a 3 tiles do jogador e andavel
	var vp := get_viewport().get_visible_rect().size
	var alvo := cam + (pos_tela - vp * 0.5) / tile_px
	var delta := alvo - p_pos
	if delta.length() > 3.0:
		alvo = p_pos + delta.normalized() * 3.0
	var base := Vector2i(int(floor(alvo.x)), int(floor(alvo.y)))
	for raio in [0, 1, 2]:
		for dy in range(-raio, raio + 1):
			for dx in range(-raio, raio + 1):
				var t := base + Vector2i(dx, dy)
				if mapa.andavel(t.x, t.y, andar):
					return t
	return Vector2i(int(floor(p_pos.x)), int(floor(p_pos.y)))

func _soltar_drag_item(h: Dictionary, pos: Vector2) -> void:
	if drag_ghost:
		drag_ghost.visible = false
	if _sobre_hud(pos):
		_log("Drop cancelado (soltou sobre o painel).")
		return
	var tile := _tile_drop(pos)
	var origem_drop := "mochila" if String(h["origem"]) == "inventario" \
		else ("mochila_eq" if String(h["chave"]) == "mochila" \
			else String(h["chave"]))  # slot equipado
	var r: Dictionary = sis.dropar_item(String(h["item_id"]),
		int(h["qtd"]), Vector2(tile) + Vector2(0.5, 0.5), andar, origem_drop)
	if bool(r.get("ok", false)):
		_tocar_sfx("loot")
		_log("Dropou %s x%d no chao. Afaste e encoste p/ pegar de volta, ou toque nele." % [
			SistemasScript.nome_item(String(h["item_id"])), int(r["qtd"])])
		inv_assinatura = ""
		_refresh_hud(true)
		_save()
		if tela:
			tela.queue_redraw()
	else:
		_log("Nao deu pra dropar (%s)." % String(r.get("motivo", "?")))

func _pegar_itens_chao_perto() -> void:
	var i: int = sis.itens_chao.size() - 1
	while i >= 0:
		var it: Dictionary = sis.itens_chao[i]
		if int(it["andar"]) == andar and bool(it.get("armado", false)) \
				and (it["pos"] as Vector2).distance_to(p_pos) < 0.95:
			_pegar_item_chao_idx(i)
		i -= 1

func _pegar_item_chao_idx(idx: int) -> bool:
	var r: Dictionary = sis.pegar_item_chao(idx)
	if bool(r.get("ok", false)):
		_tocar_sfx("loot")
		_log("Pegou %s x%d do chao." % [
			SistemasScript.nome_item(String(r["id"])), int(r["entrou"])])
		inv_assinatura = ""
		_refresh_hud(true)
		_save()
		return true
	if acao_cd <= 0.0:
		acao_cd = 2.0
		_log("Mochila cheia/pesada: item ficou no chao.")
	return false

func _tocar_item_chao(tile_toque: Vector2) -> bool:
	# toque num item dropado perto do jogador pega ele na hora
	for i in sis.itens_chao.size():
		var it: Dictionary = sis.itens_chao[i]
		if int(it["andar"]) == andar \
				and (it["pos"] as Vector2).distance_to(tile_toque) < 0.9 \
				and (it["pos"] as Vector2).distance_to(p_pos) <= 2.8:
			it["armado"] = true
			return _pegar_item_chao_idx(i)
	return false


# ---------- v17.1: janela da mochila/sacola ----------
func _build_container() -> void:
	var camada := CanvasLayer.new(); camada.layer = 51; add_child(camada)
	cont_overlay = Control.new()
	cont_overlay.name = "JanelaMochila"
	cont_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	cont_overlay.visible = false
	camada.add_child(cont_overlay)
	var fundo := ColorRect.new()
	fundo.color = Color(0.02, 0.02, 0.05, 0.5)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fundo.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			_fechar_container())
	cont_overlay.add_child(fundo)
	var painel := Panel.new()
	painel.add_theme_stylebox_override("panel",
		_estilo(Color(0.12, 0.09, 0.06, 0.98), Color(0.85, 0.65, 0.30), 10, 3))
	cont_overlay.add_child(painel)
	_anchor(painel, 0.5, 0.5, 0.5, 0.5, -380, -300, 380, 300)
	cont_titulo = _label(painel, "Mochila", Vector2(24, 14), 26,
		Color(1, 0.88, 0.55))
	cont_info = _label(painel, "", Vector2(24, 50), 15,
		Color(0.9, 0.85, 0.7))
	cont_info.size = Vector2(700, 22)
	_label(painel, "Dentro (toque p/ tirar):", Vector2(24, 78), 16,
		Color(0.95, 0.85, 0.6))
	cont_slots.clear()
	for i in 24:
		var sl := _slot(painel,
			Vector2(24 + (i % 8) * 90, 104 + (i / 8) * 76), 68)
		cont_slots.append(sl)
		var idx := i
		(sl["btn"] as Button).name = "SlotMochila_%d" % idx
		(sl["btn"] as Button).pressed.connect(
			func() -> void: _container_retirar(idx))
	_label(painel, "Guardar da mochila (toque p/ guardar):",
		Vector2(24, 340), 16, Color(0.95, 0.85, 0.6))
	cont_inv_slots.clear()
	for i in 16:
		var sl2 := _slot(painel,
			Vector2(24 + (i % 8) * 90, 366 + (i / 8) * 62), 54)
		cont_inv_slots.append(sl2)
		var idx2 := i
		(sl2["btn"] as Button).name = "SlotGuardar_%d" % idx2
		(sl2["btn"] as Button).pressed.connect(
			func() -> void: _container_guardar(idx2))
	cont_btn_equipar = _botao_container(painel, "Equipar",
		Vector2(24, 510), func() -> void: _container_equipar())
	_botao_container(painel, "Dropar no chao", Vector2(264, 510),
		func() -> void: _container_dropar())
	_botao_container(painel, "Fechar", Vector2(504, 510),
		func() -> void: _fechar_container())

func _botao_container(pai: Control, texto: String, pos: Vector2,
		acao: Callable) -> Button:
	var b := Button.new()
	b.name = "BtnMochila_" + texto.replace(" ", "_")
	b.text = texto
	b.position = pos; b.size = Vector2(220, 62)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_stylebox_override("normal",
		_estilo(Color(0.25, 0.17, 0.09, 0.98), Color(0.85, 0.65, 0.30), 8))
	b.add_theme_stylebox_override("pressed",
		_estilo(Color(0.45, 0.32, 0.14, 0.98), Color(1, 0.85, 0.4), 8))
	b.pressed.connect(acao)
	pai.add_child(b)
	return b

func _abrir_container_inventario(idx: int) -> void:
	if idx < 0 or idx >= sis.mochila.size():
		return
	var item_id := String(sis.mochila[idx].get("id", ""))
	if String(SistemasScript.item_def(item_id).get("tipo", "")) != "container":
		return
	if not sis.mochila[idx].has("conteudo"):
		sis.mochila[idx]["conteudo"] = []
	cont_ref = {"origem": "inventario", "idx": idx, "item_id": item_id}
	_refresh_container()
	cont_overlay.visible = true

func _abrir_container_equip() -> void:
	var item_id := String(sis.equipamento.get("mochila", ""))
	if item_id == "":
		_log("Nenhuma mochila equipada. Toque numa mochila do inventario p/ abrir/equipar.")
		return
	cont_ref = {"origem": "equip", "idx": -1, "item_id": item_id}
	_refresh_container()
	cont_overlay.visible = true

func _fechar_container() -> void:
	if cont_overlay:
		cont_overlay.visible = false
	cont_ref = {}

# {item_id, conteudo, idx} atuais ou {} se a mochila sumiu
func _container_atual() -> Dictionary:
	if cont_ref.is_empty():
		return {}
	if String(cont_ref.get("origem", "")) == "equip":
		var eq := String(sis.equipamento.get("mochila", ""))
		if eq == "":
			return {}
		return {"item_id": eq, "conteudo": sis.equipamento_conteudo,
			"idx": -1}
	var idx := int(cont_ref.get("idx", -1))
	var item_id := String(cont_ref.get("item_id", ""))
	if idx < 0 or idx >= sis.mochila.size() \
			or String(sis.mochila[idx].get("id", "")) != item_id \
			or not sis.mochila[idx].has("conteudo"):
		idx = sis.indice_container(item_id)
		if idx < 0:
			return {}
		cont_ref["idx"] = idx
	return {"item_id": item_id, "conteudo": sis.mochila[idx]["conteudo"],
		"idx": idx}

func _refresh_container() -> void:
	var atual := _container_atual()
	if atual.is_empty():
		_fechar_container()
		return
	var item_id := String(atual["item_id"])
	var conteudo: Array = atual["conteudo"]
	var limites: Array = SistemasScript.CONTAINERS.get(item_id, [24, 90.0])
	cont_titulo.text = SistemasScript.nome_item(item_id) + \
		(" (equipada)" if String(cont_ref["origem"]) == "equip" else "")
	cont_info.text = "%d/%d slots dentro · toque dentro tira · toque embaixo guarda" % [
		conteudo.size(), int(limites[0])]
	for i in cont_slots.size():
		var sl: Dictionary = cont_slots[i]
		sl["painel"].visible = i < int(limites[0])
		if i < conteudo.size():
			var id := String(conteudo[i].get("id", ""))
			sl["item"] = id
			(sl["icon"] as TextureRect).texture = _icon_item(id)
			(sl["qty"] as Label).text = "x%d" % int(conteudo[i].get("qtd", 1)) \
				if int(conteudo[i].get("qtd", 1)) > 1 else ""
			(sl["nome"] as Label).text = _nome_curto(id)
		else:
			sl["item"] = ""
			(sl["icon"] as TextureRect).texture = null
			(sl["qty"] as Label).text = ""
			(sl["nome"] as Label).text = ""
	var mostrar: Array = []
	for i in sis.mochila.size():
		if i == int(atual["idx"]):
			continue
		if String(SistemasScript.item_def(
				String(sis.mochila[i].get("id", ""))).get("tipo", "")) \
				== "container":
			continue
		mostrar.append(i)
	for i in cont_inv_slots.size():
		var sl2: Dictionary = cont_inv_slots[i]
		if i < mostrar.size():
			var item: Dictionary = sis.mochila[mostrar[i]]
			var id2 := String(item.get("id", ""))
			sl2["item"] = id2
			sl2["inv_idx"] = mostrar[i]
			(sl2["icon"] as TextureRect).texture = _icon_item(id2)
			(sl2["qty"] as Label).text = "x%d" % int(item.get("qtd", 1)) \
				if int(item.get("qtd", 1)) > 1 else ""
			(sl2["nome"] as Label).text = _nome_curto(id2)
		else:
			sl2["item"] = ""
			sl2["inv_idx"] = -1
			(sl2["icon"] as TextureRect).texture = null
			(sl2["qty"] as Label).text = ""
			(sl2["nome"] as Label).text = ""
	cont_btn_equipar.text = "Desequipar" \
		if String(cont_ref["origem"]) == "equip" else "Equipar"

func _container_mudou() -> void:
	inv_assinatura = ""
	_refresh_hud(true)
	_refresh_container()
	_save()

func _container_retirar(idx: int) -> void:
	var atual := _container_atual()
	if atual.is_empty() or idx >= (atual["conteudo"] as Array).size():
		return
	var item: Dictionary = atual["conteudo"][idx]
	var id := String(item.get("id", ""))
	if sis.retirar_de_conteudo(atual["conteudo"], id, int(item.get("qtd", 1))):
		_log("Tirou %s da mochila." % SistemasScript.nome_item(id))
	else:
		_log("Nao coube tirar %s (grade/peso cheio)." \
			% SistemasScript.nome_item(id))
	_container_mudou()

func _container_guardar(idx: int) -> void:
	var atual := _container_atual()
	if atual.is_empty() or idx >= cont_inv_slots.size():
		return
	var inv_idx := int(cont_inv_slots[idx].get("inv_idx", -1))
	if inv_idx < 0 or inv_idx >= sis.mochila.size():
		return
	var item: Dictionary = sis.mochila[inv_idx]
	var id := String(item.get("id", ""))
	var qtd := int(item.get("qtd", 1))
	if sis.guardar_em_conteudo(atual["conteudo"],
			String(atual["item_id"]), id, qtd, int(atual["idx"])) \
			or sis.guardar_em_conteudo(atual["conteudo"],
				String(atual["item_id"]), id, 1, int(atual["idx"])):
		_log("Guardou %s na mochila." % SistemasScript.nome_item(id))
	else:
		_log("Nao coube guardar %s (slots/peso da mochila)." \
			% SistemasScript.nome_item(id))
	_container_mudou()

func _container_equipar() -> void:
	var atual := _container_atual()
	if atual.is_empty():
		return
	if String(cont_ref["origem"]) == "equip":
		if sis.desequipar_mochila():
			_log("Desequipou %s." % SistemasScript.nome_item(
				String(atual["item_id"])))
			cont_ref = {"origem": "inventario",
				"idx": sis.indice_container(String(atual["item_id"])),
				"item_id": String(atual["item_id"])}
	else:
		if sis.equipar(String(atual["item_id"])):
			_log("Equipou %s. Agora %d slots / %.0f kg." % [
				SistemasScript.nome_item(String(atual["item_id"])),
				sis.slots_maximos(), sis.peso_maximo()])
			cont_ref = {"origem": "equip", "idx": -1,
				"item_id": String(atual["item_id"])}
		else:
			_log("Nao deu pra equipar %s." % SistemasScript.nome_item(
				String(atual["item_id"])))
	_container_mudou()

func _container_dropar() -> void:
	var atual := _container_atual()
	if atual.is_empty():
		return
	var origem_drop := "mochila_eq" \
		if String(cont_ref["origem"]) == "equip" else "mochila"
	var tile := Vector2(floor(p_pos.x), floor(p_pos.y)) + Vector2(0.5, 0.5)
	var r: Dictionary = sis.dropar_item(String(atual["item_id"]), 1,
		tile, andar, origem_drop)
	if bool(r.get("ok", false)):
		_tocar_sfx("loot")
		_log("Dropou %s no chao (com tudo dentro). Toque nela p/ pegar." \
			% SistemasScript.nome_item(String(atual["item_id"])))
		_fechar_container()
		inv_assinatura = ""
		_refresh_hud(true)
		_save()
		if tela:
			tela.queue_redraw()
	else:
		_log("Nao deu pra dropar (%s)." % String(r.get("motivo", "?")))

func _usar_slot_inventario(idx: int) -> void:
	if idx < 0 or idx >= inv_slots.size():
		return
	var item_id := String(inv_slots[idx].get("item", ""))
	if item_id == "":
		return
	var def: Dictionary = SistemasScript.item_def(item_id)
	var tipo := String(def.get("tipo", ""))
	if tipo == "container":
		_abrir_container_inventario(idx)  # toque abre a mochila/sacola
	elif tipo in ["consumivel", "comida"]:
		_usar_consumivel(item_id)
	elif tipo.begins_with("arma") or tipo in ["armadura", "escudo",
			"container", "capacete", "calca", "bota", "anel",
			"livro_magia"]:  # livro de magia equipa no slot escudo
		# equipavel (incl. gerado cat_*): equipa no slot do tipo
		if sis.equipar(item_id):
			_log("Equipou %s." % SistemasScript.nome_item(item_id))
			inv_assinatura = ""
			_refresh_hud(true)
			_save()
		else:
			_log("Nao deu pra equipar %s." % SistemasScript.nome_item(item_id))
	elif tipo in ["bebida", "ferramenta", "chave",
			"decoracao", "addon", "imbuement", "livro"] \
			or item_id.begins_with("cat_"):
		# usavel gerado: sistemas resolve e devolve a mensagem
		var r: Dictionary = sis.usar_item(item_id)
		var msg := String(r.get("msg", r.get("mensagem",
			r.get("motivo", ""))))
		if msg != "":
			_log(msg)
		elif bool(r.get("ok", false)):
			_log("Usou %s." % SistemasScript.nome_item(item_id))
		else:
			_log("%s nao usavel aqui." % SistemasScript.nome_item(item_id))
		inv_assinatura = ""
		_refresh_hud(true)
		_save()
	else:
		_log("%s (venda no comerciante)." % SistemasScript.nome_item(item_id))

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
					# quest em andamento nao trava a loja do NPC
					if not sis.catalogo_npc(npc_id).is_empty():
						_abrir_loja(npc_id)
				_save()
				return
			if sis.estado_quest(qid) == "disponivel":
				var aceita: Dictionary = sis.aceitar_quest(qid)
				if bool(aceita.get("ok", false)):
					_log("Quest aceita: %s — %s" % [String(q["titulo"]),
						String(q["descricao"])])
					if not sis.catalogo_npc(npc_id).is_empty():
						_abrir_loja(npc_id)
				else:
					_log("%s: %s (nivel %d)." % [String(def["nome"]),
						String(q["titulo"]), int(q["nivel_min"])])
					if not sis.catalogo_npc(npc_id).is_empty():
						_abrir_loja(npc_id)
				_save()
				return
		# v11: janela de trade/loja completa (comprar/vender qtd/preco/peso)
		if not sis.catalogo_npc(npc_id).is_empty():
			_abrir_loja(npc_id)
			return
		_log("%s: %s" % [String(def["nome"]), String(def["fala"])])
		return

func _hud_escala() -> float:
	return clampf(float(cfg["hud_escala"]), 0.8, 1.2)

func _joy_raio() -> float:  # hud coords
	return 60.0 * clampf(float(cfg["joy_tamanho"]), 0.8, 1.4)

func _joy_centro_hud() -> Vector2:
	var vp := get_viewport().get_visible_rect().size
	return Vector2(joy_centro_atual.x,
		vp.y / _hud_escala() + joy_centro_atual.y)

func _joy_centro_global() -> Vector2:
	return _joy_centro_hud() * _hud_escala()

func _sobre_hud(pos: Vector2) -> bool:
	# toque em painel/botao do HUD nao vira joystick nem alvo/falar
	# (o ScreenTouch chega no _unhandled_input mesmo com o botao
	# recebendo o mouse emulado — era o analogico "bugando").
	for c in [hud_dir, hud_ms, hud_bt, hud_chat, hud_acoes,
			btn_menu_hud, btn_pause_hud]:
		if c and c.visible and c.get_global_rect().has_point(pos):
			return true
	return false

func _janela_aberta() -> bool:
	return pausado or mapa_aberto \
			or (insp_overlay and insp_overlay.visible) \
			or (cont_overlay and cont_overlay.visible) \
		or (loja_overlay and loja_overlay.visible) \
		or (online_overlay and online_overlay.visible) \
		or (painel_online_overlay and painel_online_overlay.visible) \
		or (perfil_overlay and perfil_overlay.visible) \
		or (lan_overlay and lan_overlay.visible) \
		or (menu_overlay and menu_overlay.visible) \
		or (vocacao_overlay and vocacao_overlay.visible)

func _joy_soltar() -> void:
	joy_id = -1
	joy = Vector2.ZERO
	joy_centro_atual = JOY_CENTRO
	_aplicar_joy()
	_mover_knob(Vector2.ZERO)

func _joy_atualizar(pos: Vector2) -> void:
	# vetor do CENTRO da base (nao de onde o dedo caiu): direcao e
	# forca batem com o que o knob mostra. Zona morta 12%.
	var vetor := (pos - joy_origin) / (_joy_raio() * 1.15 * _hud_escala())
	var len := vetor.length()
	if len <= 0.12:
		joy = Vector2.ZERO
	else:
		joy = vetor.normalized() * clampf((len - 0.12) / 0.88, 0.0, 1.0)
	_mover_knob(vetor.limit_length(1.0))

func _unhandled_input(event: InputEvent) -> void:
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return  # digitando no chat/login: tecla e do campo
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_P or (event.keycode == KEY_ESCAPE
				and not mapa_aberto):
			if pausado:
				_fechar_pause()
			else:
				_abrir_pause()
			return
		if event.keycode == KEY_M and not pausado:
			if mapa_aberto:
				_fechar_mapa_grande()
			else:
				_abrir_mapa_grande()
			return
		if event.keycode == KEY_ESCAPE and mapa_aberto:
			_fechar_mapa_grande()
			return
	if _janela_aberta():
		if joy_id != -1:
			_joy_soltar()
		return  # janela aberta: toque nao mexe no mundo/analogico
	var vp := get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			var ph := t.position / _hud_escala()  # hud coords
			var dist_base := ph.distance_to(_joy_centro_hud())
			if joy_id == -1 and bool(cfg["joy_fixo"]) \
					and dist_base <= _joy_raio() * 1.5:
				joy_id = t.index
				joy_origin = _joy_centro_global()
				_joy_atualizar(t.position)
			elif joy_id == -1 and not bool(cfg["joy_fixo"]) \
					and ph.x < 300.0 and ph.y > vp.y / _hud_escala() - 300.0 \
					and not _sobre_hud(t.position):
				# flutuante: base nasce onde o dedo caiu (canto inf. esq.)
				joy_id = t.index
				joy_centro_atual = Vector2(clampf(ph.x, 70.0, 260.0),
					clampf(ph.y - vp.y / _hud_escala(), -260.0, -70.0))
				joy_origin = _joy_centro_global()
				_aplicar_joy()
				_joy_atualizar(t.position)
			elif _sobre_hud(t.position):
				pass  # painel direito/botoes/chat: o controle recebe
			else:
				var tile_toque := cam + (t.position - vp * 0.5) / tile_px
				var remoto_toque := _remoto_no_toque(tile_toque)
				if not remoto_toque.is_empty():
					alvo_remoto = remoto_toque
					_abrir_perfil(remoto_toque)
					return
				var pegou_chao := _tocar_item_chao(tile_toque)
				var alvo_toque := {}
				var bd := 1.6
				for m in sis.monstros_ativos:
					if String(m["estado"]) == "morto" \
							or int(m["andar"]) != andar:
						continue
					var d: float = (m["pos"] as Vector2).distance_to(tile_toque)
					if d < bd:
						bd = d; alvo_toque = m
				if pegou_chao:
					pass
				elif not alvo_toque.is_empty():
					sis.definir_alvo(int(alvo_toque["uid"]))
					_log("Alvo: %s (HP %d/%d)" % [String(alvo_toque["nome"]),
						int(alvo_toque["hp"]), int(alvo_toque["hp_max"])])
				else:
					_talk()
		elif t.index == joy_id:
			_joy_soltar()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == joy_id:
			_joy_atualizar(d.position)

func _mover_knob(v: Vector2) -> void:
	if not joy_knob:
		return
	var kr := 28.0 * clampf(float(cfg["joy_tamanho"]), 0.8, 1.4)
	var c := joy_centro_atual + v * (_joy_raio() - kr)
	joy_knob.offset_left = c.x - kr
	joy_knob.offset_right = c.x + kr
	joy_knob.offset_top = c.y - kr
	joy_knob.offset_bottom = c.y + kr

func _aplicar_joy() -> void:
	if joy_base:
		var r := _joy_raio()
		joy_base.offset_left = joy_centro_atual.x - r
		joy_base.offset_right = joy_centro_atual.x + r
		joy_base.offset_top = joy_centro_atual.y - r
		joy_base.offset_bottom = joy_centro_atual.y + r
		joy_base.modulate = Color(1, 1, 1, float(cfg["joy_opacidade"]))
	if joy_knob:
		joy_knob.modulate = Color(1, 1, 1, float(cfg["joy_opacidade"]))
	_mover_knob(joy)

# ---------- save ----------
# Formato novo: {"sis": sis.serializar(), "x", "y", "andar"} — ouro/XP/HP/
# mochila/quests/skills vivem no sistemas. Save antigo (level/gold/...)
# migra uma vez no _load_save.
func _save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"sis": sis.serializar(),
			"x": p_pos.x, "y": p_pos.y, "andar": andar,
			"marcadores": marcadores, "config": cfg}))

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
	if data.get("marcadores") is Array:
		marcadores = data["marcadores"]
	if data.get("config") is Dictionary:
		for chave in cfg:
			if (data["config"] as Dictionary).has(chave):
				cfg[chave] = data["config"][chave]
	andar = clampi(int(data.get("andar", 7)), 0, 15)
	var sx := float(data.get("x", p_pos.x))
	var sy := float(data.get("y", p_pos.y))
	if mapa.andavel(int(sx), int(sy), andar):
		p_pos = Vector2(sx, sy)
	else:
		andar = 7
		p_pos = Vector2(MapaScript.SPAWN.x + 0.5, MapaScript.SPAWN.z + 0.5)


# ---------- v11: audio, vocacao, loja, casa/guild/party ----------
func _frame_jogador() -> Texture2D:
	if frames_jogador.is_empty():
		return sprite_jogador
	var a := _anim_estado("jogador")
	if float(a.get("ataque_t", 0.0)) > 0.12 and frames_jogador.has("attack"):
		return frames_jogador["attack"]
	if not bool(a.get("andando", false)):
		return frames_jogador.get("idle", sprite_jogador)
	var dirn := "down"
	if absf(facing.x) > absf(facing.y):
		dirn = "right" if facing.x > 0.0 else "left"
	elif facing.y < 0.0:
		dirn = "up"
	var fr := int(float(a.get("fase", 0.0)) / (PI * 0.5)) % 4
	return frames_jogador.get("%s_%d" % [dirn, fr], sprite_jogador)

func _iniciar_audio() -> void:
	for nome in ["ataque", "dano", "loot", "pocao", "porta", "levelup", "magia", "moeda",
			"passo", "galope", "relincho", "rugido_boss", "critico",
			"morte_monstro", "bau", "escada", "vitoria", "derrota",
			"sino_arena", "portal"]:
		var caminho := "res://assets_audio/%s.wav" % nome
		if ResourceLoader.exists(caminho):
			var pl := AudioStreamPlayer.new()
			pl.stream = load(caminho)
			pl.volume_db = -6.0
			add_child(pl)
			audio_sfx[nome] = pl
	musica_player = AudioStreamPlayer.new()
	musica_player.volume_db = -16.0
	add_child(musica_player)

func _tocar_sfx(nome: String) -> void:
	if bool(cfg["som"]) and audio_sfx.has(nome):
		(audio_sfx[nome] as AudioStreamPlayer).play()

func _atualizar_musica() -> void:
	if not musica_player or not bool(cfg["musica"]):
		if musica_player and musica_player.playing:
			musica_player.stop()
		return
	var nome := "musica_subsolo"
	# v18 musica contextual: boss > dungeon > arena > bioma
	var boss_perto := false
	for m in sis.monstros_ativos:
		if bool(m.get("boss", false)) and bool(m.get("aggro", false)) \
				and String(m["estado"]) != "morto" and int(m["andar"]) == andar \
				and (m["pos"] as Vector2).distance_to(p_pos) < 18.0:
			boss_perto = true
			break
	if boss_perto:
		nome = "musica_boss"
	elif not sis.dungeon_atual.is_empty():
		nome = "musica_dungeon"
	elif not sis.pvp_atual.is_empty():
		nome = "musica_arena"
	elif andar == 7:
		var regiao := _regiao_de(maxi(cur_bioma, 0))
		nome = "musica_cidade"
		if "Neve" in regiao: nome = "musica_neve"
		elif "Deserto" in regiao or "Oasis" in regiao: nome = "musica_deserto"
		elif "Pantano" in regiao: nome = "musica_pantano"
		elif "Vulcao" in regiao or "Lava" in regiao: nome = "musica_vulcao"
		elif "Floresta" in regiao: nome = "musica_floresta"
	if nome == musica_atual and musica_player.playing:
		return
	var caminho := "res://assets_audio/%s.wav" % nome
	if ResourceLoader.exists(caminho):
		var stream: AudioStreamWAV = load(caminho)
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = int(stream.get_length() * stream.mix_rate)
		musica_player.stream = stream
		musica_player.play()
		musica_atual = nome

func _atualizar_party(delta: float) -> void:
	party_cd = maxf(0.0, party_cd - delta)
	var idx := 0
	for comp_id in sis.party:
		var id := String(comp_id)
		var pos: Vector2 = party_pos.get(id, p_pos + Vector2(-1.5 - idx, 1.0))
		var alvo_pos := p_pos + Vector2(-1.6 - float(idx) * 1.2, 1.1)
		if pos.distance_to(alvo_pos) > 0.6:
			pos = pos.lerp(alvo_pos, 1.0 - exp(-delta * 3.5))
		party_pos[id] = pos
		_atualizar_anim("party_" + id, pos, delta)
		idx += 1
	# companheiros batem no alvo do jogador
	if party_cd <= 0.0 and not sis.party.is_empty() and sis.alvo_uid >= 0:
		var m: Dictionary = sis.monstro_por_uid(sis.alvo_uid)
		if not m.is_empty() and String(m["estado"]) != "morto" \
				and (m["pos"] as Vector2).distance_to(p_pos) < 8.0:
			party_cd = 2.0
			var eventos: Array = []
			sis._aplicar_dano_monstro(m, sis.dano_party(), "fisico", eventos)
			_processar_eventos(eventos)
			_log("Party bateu junto (-%d)." % sis.dano_party())

func _overlay_base(layer: CanvasLayer) -> Control:
	var ov := Control.new()
	ov.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.visible = false
	layer.add_child(ov)
	var fundo := ColorRect.new()
	fundo.color = Color(0.02, 0.02, 0.05, 0.82)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	ov.add_child(fundo)
	return ov

func _painel_overlay(ov: Control, larg: float, alt: float) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel",
		_estilo(Color(0.12, 0.09, 0.06, 0.98), Color(0.85, 0.65, 0.30), 10, 3))
	ov.add_child(p)
	_anchor(p, 0.5, 0.5, 0.5, 0.5, -larg / 2, -alt / 2, larg / 2, alt / 2)
	return p

func _botao_overlay(parent: Control, texto: String, pos: Vector2,
		tam: Vector2, cb: Callable) -> Button:
	var b := Button.new(); b.text = texto
	b.focus_mode = Control.FOCUS_NONE
	b.position = pos; b.size = tam
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_stylebox_override("normal",
		_estilo(Color(0.22, 0.15, 0.08, 0.98), Color(0.85, 0.65, 0.30), 8))
	b.add_theme_stylebox_override("pressed",
		_estilo(Color(0.42, 0.28, 0.12, 0.98), Color(1.0, 0.85, 0.5), 8))
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _build_overlays_v11(layer: CanvasLayer) -> void:
	# --- loja/trade ---
	loja_overlay = _overlay_base(layer)
	var lp := _painel_overlay(loja_overlay, 760, 560)
	loja_titulo = _label(lp, "Loja", Vector2(20, 12), 24, Color(1, 0.88, 0.55))
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(16, 56); scroll.size = Vector2(728, 420)
	lp.add_child(scroll)
	loja_lista = VBoxContainer.new()
	loja_lista.add_theme_constant_override("separation", 6)
	loja_lista.custom_minimum_size = Vector2(712, 0)
	scroll.add_child(loja_lista)
	_botao_overlay(lp, "Qtd: 1", Vector2(20, 492), Vector2(110, 48),
		func() -> void:
			loja_qtd = 1 if loja_qtd >= 10 else (5 if loja_qtd == 1 else 10)
			_atualizar_loja())
	_botao_overlay(lp, "Vender todo loot", Vector2(146, 492), Vector2(220, 48),
		func() -> void:
			var ganho: int = sis.vender_loot(loja_npc)
			_tocar_sfx("moeda")
			_log("Vendeu loot (+%d ouro)." % ganho)
			_save(); _atualizar_loja(); _refresh_hud(true))
	_botao_overlay(lp, "Fechar", Vector2(610, 492), Vector2(130, 48),
		func() -> void: loja_overlay.visible = false)
	# --- vocacao ---
	vocacao_overlay = _overlay_base(layer)
	var vp2 := _painel_overlay(vocacao_overlay, 860, 470)
	_label(vp2, "ESCOLHA SUA VOCACAO", Vector2(20, 14), 28, Color(1, 0.88, 0.55))
	_label(vp2, "Define vida, mana, arma inicial e suas magias proprias.",
		Vector2(20, 52), 17, Color(0.92, 0.90, 0.82))
	var vocs := ["cavaleiro", "arqueiro", "mago", "druida"]
	for i in vocs.size():
		var vid: String = vocs[i]
		var def: Dictionary = SistemasScript.vocacao_def(vid)
		var nomes_magias: Array = []
		for mid in def["magias"]:
			nomes_magias.append(String(SistemasScript.magia_def(String(mid))["nome"]))
		var texto := "%s\n\nVida x%.2f\nMana x%.2f\n\nMagias:\n%s" % [
			String(def["nome"]),
			float(def["mult_hp"]), float(def["mult_mp"]),
			"\n".join(nomes_magias)]
		var b := _botao_overlay(vp2, texto, Vector2(20 + i * 208, 100),
			Vector2(196, 300), func() -> void: _escolher_vocacao(vid))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.clip_text = true
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_font_size_override("font_size", 16)
	# --- menu casa/guild/party ---
	menu_overlay = _overlay_base(layer)
	var mp := _painel_overlay(menu_overlay, 820, 580)
	_label(mp, "CASA · GUILD · PARTY · MONTARIA · ARENA", Vector2(20, 12), 24,
		Color(1, 0.88, 0.55))
	menu_texto = _label(mp, "", Vector2(20, 52), 16)
	menu_texto.size = Vector2(780, 238)
	menu_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var botoes := [
		["Comprar casa (5000)", func() -> void: _menu_acao(sis.comprar_casa(), "Casa comprada! Entre numa casa da Capital.")],
		["Descansar em casa", func() -> void: _menu_acao(sis.descansar_casa(), "Descansou: vida e mana cheias.")],
		["Comprar movel: cama", func() -> void: _menu_acao(sis.comprar_movel("cama"), "Cama colocada na casa.")],
		["Comprar movel: lareira", func() -> void: _menu_acao(sis.comprar_movel("lareira"), "Lareira colocada na casa.")],
		["Guardar loot no bau", func() -> void: _guardar_loot_bau()],
		["Fundar guild (1000)", func() -> void: _menu_acao(sis.fundar_guild(), "Guild fundada: Guilda da Miragem!")],
		["Contribuir guild 500", func() -> void: _menu_acao(sis.contribuir_guild(500), "Contribuicao feita pra guild.")],
		["Recrutar Ivo", func() -> void: _menu_acao(sis.recrutar_companheiro("ivo"), "Ivo entrou na party!")],
		["Recrutar Lia", func() -> void: _menu_acao(sis.recrutar_companheiro("lia"), "Lia entrou na party!")],
		["Recrutar Sibila", func() -> void: _menu_acao(sis.recrutar_companheiro("sibila"), "Sibila entrou na party!")],
		["Recrutar Zefa", func() -> void: _menu_acao(sis.recrutar_companheiro("zefa"), "Zefa entrou na party!")],
		["Comprar montaria", func() -> void: _comprar_proxima_montaria()],
		["Montar / Desmontar", func() -> void: _alternar_montaria()],
		["Arena PvP (duelo)", func() -> void: _entrar_arena()],
		["Dungeon do andar", func() -> void: _entrar_dungeon_menu()],
		["Fechar", func() -> void: menu_overlay.visible = false],
	]
	for i in botoes.size():
		_botao_overlay(mp, String(botoes[i][0]),
			Vector2(20 + (i % 4) * 198, 300 + (i / 4) * 64),
			Vector2(188, 54), botoes[i][1])

func _escolher_vocacao(vid: String) -> void:
	var r: Dictionary = sis.escolher_vocacao(vid)
	if bool(r.get("ok", false)):
		vocacao_overlay.visible = false
		_tocar_sfx("levelup")
		_log("Vocacao escolhida: %s!" % String(r["nome"]))
		_save(); _refresh_hud(true)

func _abrir_vocacao() -> void:
	if vocacao_overlay:
		vocacao_overlay.visible = true

func _abrir_loja(npc_id: String) -> void:
	loja_npc = npc_id
	loja_qtd = 1
	loja_overlay.visible = true
	_atualizar_loja()

func _atualizar_loja() -> void:
	if not loja_lista:
		return
	for filho in loja_lista.get_children():
		filho.queue_free()
	var def: Dictionary = SistemasScript.npc_def(loja_npc)
	loja_titulo.text = "%s — %s · %d ouro · peso %.1f/%.0f kg · segure um item p/ inspecionar" % [
		String(def.get("nome", "Loja")), String(def.get("profissao", "")),
		int(sis.jogador["ouro"]), sis.peso_total(), sis.peso_maximo()]
	for item in sis.catalogo_npc(loja_npc):
		var linha := HBoxContainer.new()
		linha.add_theme_constant_override("separation", 8)
		loja_lista.add_child(linha)
		var item_id := String(item["id"])
		# v17: area do item (icone+nome) — segurar inspeciona a descricao
		# sem comprar; arrastar rola a lista e cancela a inspecao.
		var area := Panel.new()
		area.name = "ItemLoja_" + item_id
		area.custom_minimum_size = Vector2(412, 52)
		area.mouse_filter = Control.MOUSE_FILTER_STOP
		area.add_theme_stylebox_override("panel",
			_estilo(Color(0.16, 0.12, 0.08, 0.95), Color(0.55, 0.42, 0.24), 6))
		area.gui_input.connect(func(ev: InputEvent) -> void:
			_item_gui_input(ev, "loja", item_id))
		linha.add_child(area)
		var ic := TextureRect.new()
		ic.texture = _icon_item(item_id)
		ic.position = Vector2(4, 4); ic.size = Vector2(44, 44)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		area.add_child(ic)
		var rotulo := Label.new()
		rotulo.text = "%s\n%d ouro · %.1f kg · voce tem %d" % [
			String(item["nome"]), int(item["preco"]), float(item["peso"]),
			int(item["tenho"])]
		rotulo.position = Vector2(56, 2); rotulo.size = Vector2(350, 48)
		rotulo.add_theme_font_size_override("font_size", 16)
		rotulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		area.add_child(rotulo)
		var bc := Button.new(); bc.text = "Comprar x%d" % loja_qtd
		bc.custom_minimum_size = Vector2(140, 48)
		bc.pressed.connect(func() -> void:
			var r: Dictionary = sis.comprar(loja_npc, item_id, loja_qtd)
			if bool(r.get("ok", false)):
				_tocar_sfx("moeda")
				_log("Comprou %s x%d (-%d ouro)." % [
					SistemasScript.nome_item(item_id), loja_qtd, int(r["total"])])
			else:
				_log("Nao deu pra comprar (%s)." % String(r.get("motivo", "?")))
			_save(); _atualizar_loja(); _refresh_hud(true))
		linha.add_child(bc)
		var bv := Button.new(); bv.text = "Vender x%d" % loja_qtd
		bv.custom_minimum_size = Vector2(140, 48)
		bv.disabled = int(item["preco_venda"]) <= 0 or int(item["tenho"]) <= 0
		bv.pressed.connect(func() -> void:
			var r2: Dictionary = sis.vender(loja_npc, item_id,
				mini(loja_qtd, sis.mochila_contar(item_id)))
			if bool(r2.get("ok", false)):
				_tocar_sfx("moeda")
				_log("Vendeu %s (+%d ouro)." % [
					SistemasScript.nome_item(item_id), int(r2["total"])])
			_save(); _atualizar_loja(); _refresh_hud(true))
		linha.add_child(bv)

func _abrir_menu() -> void:
	menu_overlay.visible = true
	_atualizar_menu()

func _atualizar_menu() -> void:
	if not menu_texto:
		return
	var casa_txt := "Casa: ainda nao tem (5000 ouro). Compre e entre numa casa da Capital pra decorar/descansar/guardar no bau."
	if bool(sis.casa.get("propria", false)):
		casa_txt = "Casa: SUA na Capital · moveis: %s · bau com %d tipo(s) de item" % [
			", ".join(sis.casa["moveis"]) if not (sis.casa["moveis"] as Array).is_empty() else "nenhum",
			(sis.casa["bau"] as Array).size()]
	var guild_txt := "Guild: nenhuma. Fundar custa 1000 ouro."
	if String(sis.guild.get("nome", "")) != "":
		guild_txt = "Guild: %s nivel %d · contribuicao %d ouro" % [
			String(sis.guild["nome"]), int(sis.guild["nivel"]),
			int(sis.guild["contribuicao"])]
	var party_txt := "Party: so voce. Recrute companheiros NPC (offline, seguem e batem junto)."
	if not sis.party.is_empty():
		var nomes: Array = []
		for cid in sis.party:
			nomes.append(String(SistemasScript.COMPANHEIROS[String(cid)][0]))
		party_txt = "Party: " + ", ".join(nomes) + " · dano junto %d" % sis.dano_party()
	var voc_txt := "Vocacao: nao escolhida"
	if sis.vocacao != "":
		voc_txt = "Vocacao: %s" % String(SistemasScript.vocacao_def(sis.vocacao)["nome"])
	var mont_txt := "Montaria: nenhuma (Cavalo 800 ouro no botao abaixo)."
	if sis.montaria_ativa != "":
		mont_txt = "Montaria: %s (+%d%% velocidade, stamina %d%%)%s · tem: %s" % [
			String(SistemasScript.montaria_def(sis.montaria_ativa)["nome"]),
			int(round(sis.bonus_montaria() * 100.0)) if sis.montado else int(round(float(SistemasScript.montaria_def(sis.montaria_ativa)["bonus"]) * 100.0)),
			int(sis.montaria_stamina), " MONTADO" if sis.montado else "",
			", ".join(sis.montarias_possuidas)]
	var pvp_txt := "Arena PvP (offline): %s · %d pontos · %dV/%dD · sequencia %d · proximo rival: %s" % [
		sis.titulo_pvp(), int(sis.pvp["pontos"]), int(sis.pvp["vitorias"]),
		int(sis.pvp["derrotas"]), int(sis.pvp["sequencia"]),
		String(sis.rival_pvp_atual()["nome"])]
	var dg_txt := "Dungeons feitas: %d/8 · Bosses derrotados: %d/10 (portal roxo ao lado da cidade subterranea de cada andar)" % [
		sis.dungeons_feitas.size(), sis.bosses_derrotados.size()]
	menu_texto.text = "%s\n%s\n%s\n%s\n%s\n%s\n%s\nOuro: %d" % [
		voc_txt, casa_txt, guild_txt, party_txt, mont_txt, pvp_txt, dg_txt,
		int(sis.jogador["ouro"])]

func _menu_acao(r: Dictionary, sucesso: String) -> void:
	if bool(r.get("ok", false)):
		_tocar_sfx("moeda")
		_log(sucesso)
	else:
		_log("Nao deu (%s)." % String(r.get("motivo", "?")))
	_save(); _atualizar_menu(); _refresh_hud(true)

func _guardar_loot_bau() -> void:
	var guardados := 0
	var ids: Array = []
	for slot in sis.mochila:
		var id := String(slot.get("id", ""))
		if String(SistemasScript.item_def(id).get("tipo", "")) == "loot" \
				and not ids.has(id):
			ids.append(id)
	for id in ids:
		var q: int = sis.mochila_contar(String(id))
		if q > 0 and sis.bau_guardar(String(id), q):
			guardados += q
	_log("Guardou %d itens de loot no bau da casa." % guardados)
	_save(); _atualizar_menu(); _refresh_hud(true)


# ---------- v16: pause / config qualidade / HUD ----------
func _build_pause() -> void:
	# camada propria no topo (50, acima do mapa 40): botoes alcancaveis
	var camada := CanvasLayer.new(); camada.layer = 50; add_child(camada)
	pause_overlay = Control.new()
	pause_overlay.name = "PauseOverlay"
	pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_overlay.visible = false
	camada.add_child(pause_overlay)
	var fundo := ColorRect.new()
	fundo.color = Color(0.02, 0.02, 0.05, 0.82)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_overlay.add_child(fundo)
	var pp := _painel_overlay(pause_overlay, 920, 640)
	_label(pp, "❚❚ PAUSADO — Configuracoes", Vector2(24, 14), 28,
		Color(1, 0.88, 0.55))
	_label(pp, "Qualidade, HUD e analogico. Salva automatico.",
		Vector2(24, 50), 15, Color(0.92, 0.90, 0.82))
	# coluna esquerda: qualidade + HUD + analogico
	_label(pp, "Qualidade grafica", Vector2(24, 86), 18, Color(1, 0.88, 0.55))
	var quals := ["Baixa", "Media", "Alta", "Ultra"]
	for i in quals.size():
		var qi := i
		var b := _botao_overlay(pp, quals[i],
			Vector2(24 + i * 104, 114), Vector2(96, 48),
			func() -> void: _cfg_set("qualidade", qi))
		b.name = "BtnQualidade_" + quals[i]
	cfg_labels["qualidade"] = _label(pp, "", Vector2(24, 166), 14,
		Color(0.85, 0.92, 1))
	var linhas := [
		["hud_escala", "Tamanho da HUD", 0.1],
		["hud_opacidade", "Opacidade da HUD", 0.15],
		["joy_tamanho", "Tamanho do analogico", 0.2],
		["joy_opacidade", "Opacidade do analogico", 0.15],
		["vol_som", "Volume dos efeitos", 0.1],
		["vol_musica", "Volume da musica", 0.1],
	]
	for li in linhas.size():
		var chave := String(linhas[li][0])
		var passo := float(linhas[li][2])
		var y := 196.0 + li * 50.0
		_label(pp, String(linhas[li][1]), Vector2(24, y + 8), 16)
		var bm := _botao_overlay(pp, "−", Vector2(300, y), Vector2(48, 48),
			func() -> void: _cfg_passo(chave, -passo))
		bm.name = "BtnMenos_" + chave
		cfg_labels[chave] = _label(pp, "", Vector2(352, y + 10), 16,
			Color(1, 0.95, 0.75))
		var bp := _botao_overlay(pp, "+", Vector2(412, y), Vector2(48, 48),
			func() -> void: _cfg_passo(chave, passo))
		bp.name = "BtnMais_" + chave
	var bf := _botao_overlay(pp, "", Vector2(24, 500), Vector2(436, 48),
		func() -> void: _cfg_set("joy_fixo", not bool(cfg["joy_fixo"])))
	bf.name = "BtnJoyFixo"
	cfg_labels["joy_fixo"] = bf
	# coluna direita: mostrar/esconder partes da HUD + audio
	_label(pp, "Mostrar na HUD", Vector2(492, 86), 18, Color(1, 0.88, 0.55))
	var toggles := [
		["mostrar_missoes", "Missoes"], ["mostrar_battle", "Battle List"],
		["mostrar_chat", "Chat"], ["mostrar_acoes", "Botoes de acao"],
		["mostrar_painel", "Painel direito (minimapa/inventario)"],
		["som", "Efeitos sonoros"], ["musica", "Musica"],
	]
	for ti in toggles.size():
		var chave2 := String(toggles[ti][0])
		var rotulo := String(toggles[ti][1])
		var bt2 := _botao_overlay(pp, "",
			Vector2(492, 114 + ti * 56), Vector2(404, 48),
			func() -> void: _cfg_set(chave2, not bool(cfg[chave2])))
		bt2.name = "BtnToggle_" + chave2
		bt2.set_meta("rotulo", rotulo)
		cfg_labels[chave2] = bt2
	# rodape
	var bc := _botao_overlay(pp, "▶ Continuar jogando",
		Vector2(24, 564), Vector2(436, 56),
		func() -> void: _fechar_pause())
	bc.name = "BtnContinuar"
	bc.add_theme_font_size_override("font_size", 20)
	var bs := _botao_overlay(pp, "Salvar agora",
		Vector2(492, 564), Vector2(404, 56),
		func() -> void:
			_save()
			_log("Jogo salvo."))
	bs.name = "BtnSalvarPause"

func _abrir_pause() -> void:
	if pausado or not pause_overlay:
		return
	pausado = true
	if joy_id != -1:
		_joy_soltar()
	if musica_player:
		musica_player.stream_paused = true
	_atualizar_pause_labels()
	pause_overlay.visible = true
	_save()

func _fechar_pause() -> void:
	pausado = false
	if pause_overlay:
		pause_overlay.visible = false
	if musica_player:
		musica_player.stream_paused = false
	_save()

func _cfg_passo(chave: String, passo: float) -> void:
	var limites := {"hud_escala": [0.8, 1.2], "hud_opacidade": [0.4, 1.0],
		"joy_tamanho": [0.8, 1.4], "joy_opacidade": [0.3, 1.0],
		"vol_som": [0.0, 1.0], "vol_musica": [0.0, 1.0]}
	var lim: Array = limites[chave]
	_cfg_set(chave, snappedf(clampf(float(cfg.get(chave, 1.0)) + passo,
		float(lim[0]), float(lim[1])), 0.01))

func _cfg_set(chave: String, valor: Variant) -> void:
	cfg[chave] = valor
	_aplicar_config()
	_atualizar_pause_labels()
	_save()

func _aplicar_config() -> void:
	if not cfg.has("vol_som"): cfg["vol_som"] = 1.0
	if not cfg.has("vol_musica"): cfg["vol_musica"] = 1.0
	var q := clampi(int(cfg["qualidade"]), 0, 3)
	cfg["qualidade"] = q
	Engine.max_fps = [30, 60, 60, 120][q]
	grade_tile = Vector2i(-99, -99)  # decor recalcula na nova qualidade
	_aplicar_hud()
	_aplicar_joy()
	if musica_player:
		musica_player.volume_db = lerpf(-30.0, -12.0, clampf(float(cfg.get("vol_musica", 1.0)), 0.0, 1.0)) if bool(cfg["musica"]) and float(cfg.get("vol_musica", 1.0)) > 0.01 else -80.0
		if not bool(cfg["musica"]) and musica_player.playing:
			musica_player.stop()
	for nome in audio_sfx:
		(audio_sfx[nome] as AudioStreamPlayer).volume_db = \
			lerpf(-24.0, -5.0, clampf(float(cfg.get("vol_som", 1.0)), 0.0, 1.0)) if bool(cfg["som"]) and float(cfg.get("vol_som", 1.0)) > 0.01 else -80.0
	if tela:
		tela.queue_redraw()

func _aplicar_hud() -> void:
	if not hud_root:
		return
	var s := _hud_escala()
	var vp := get_viewport().get_visible_rect().size
	hud_root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hud_root.position = Vector2.ZERO
	hud_root.size = vp / s
	hud_root.scale = Vector2(s, s)
	hud_root.modulate = Color(1, 1, 1,
		clampf(float(cfg["hud_opacidade"]), 0.4, 1.0))
	if hud_ms: hud_ms.visible = bool(cfg["mostrar_missoes"])
	if hud_bt: hud_bt.visible = bool(cfg["mostrar_battle"])
	if hud_chat: hud_chat.visible = bool(cfg["mostrar_chat"])
	if hud_acoes: hud_acoes.visible = bool(cfg["mostrar_acoes"])
	if hud_dir: hud_dir.visible = bool(cfg["mostrar_painel"])

func _atualizar_pause_labels() -> void:
	if cfg_labels.has("qualidade"):
		(cfg_labels["qualidade"] as Label).text = [
			"Baixa: 30 FPS, menos decor/particulas, sem brilho",
			"Media: 60 FPS, decor/particulas reduzidos",
			"Alta: 60 FPS, tudo ligado",
			"Ultra: ate 120 FPS, mais particulas/animacao"][int(cfg["qualidade"])]
	for chave in ["hud_escala", "hud_opacidade", "joy_tamanho",
			"joy_opacidade", "vol_som", "vol_musica"]:
		if cfg_labels.has(chave):
			(cfg_labels[chave] as Label).text = "%d%%" % int(round(
				float(cfg.get(chave, 1.0)) * 100.0))
	if cfg_labels.has("joy_fixo"):
		(cfg_labels["joy_fixo"] as Button).text = \
			"Analogico: Fixo no canto (toque p/ flutuante)" \
			if bool(cfg["joy_fixo"]) else \
			"Analogico: Flutuante, nasce no dedo (toque p/ fixo)"
	for chave in ["mostrar_missoes", "mostrar_battle", "mostrar_chat",
			"mostrar_acoes", "mostrar_painel", "som", "musica"]:
		if cfg_labels.has(chave):
			var b := cfg_labels[chave] as Button
			b.text = "%s: %s" % [String(b.get_meta("rotulo")),
				"Ligado" if bool(cfg[chave]) else "Desligado"]


# ---------- v18: montaria / dungeon / PvP / boss bar / portais ----------
func _teleportar(pos: Vector2, z: int) -> void:
	andar = z
	p_pos = pos
	cam = p_pos
	tremor_offset = Vector2.ZERO
	ultimo_tile = Vector2i(int(floor(p_pos.x)), int(floor(p_pos.y)))
	portal_armado = false
	chunk_centro = Vector3i(-99, -99, -99)
	grade_tile = Vector2i(-99, -99)
	cur_bioma = -1; cur_regiao = ""
	sis.definir_posicao_jogador(p_pos, andar)
	_atualizar_chunks(true)
	_atualizar_bioma(true)

func _alternar_montaria() -> void:
	var r: Dictionary = sis.alternar_montaria()
	if bool(r.get("ok", false)):
		_tocar_sfx("relincho")
		_log("%s %s (+%d%% velocidade)." % [
			"Montou" if bool(r["montado"]) else "Desmontou",
			String(r["nome"]),
			int(round(float(SistemasScript.montaria_def(sis.montaria_ativa)["bonus"]) * 100.0))])
	else:
		_log(String(r.get("msg", "Sem montaria. Compre no Menu.")))
	_save(); _refresh_hud(true)
	if menu_overlay and menu_overlay.visible:
		_atualizar_menu()

func _comprar_proxima_montaria() -> void:
	for id in SistemasScript.MONTARIAS.keys():
		if not sis.montarias_possuidas.has(String(id)):
			var r: Dictionary = sis.comprar_montaria(String(id))
			if bool(r.get("ok", false)):
				_tocar_sfx("relincho")
				_log("Montaria comprada: %s! Toque Montar/Desmontar." % String(r["nome"]))
			elif String(r.get("motivo", "")) == "nivel_baixo":
				_log("%s exige nivel %d." % [
					String(SistemasScript.montaria_def(String(id))["nome"]),
					int(r["nivel_min"])])
			else:
				_log("%s custa %d ouro (voce: %d)." % [
					String(SistemasScript.montaria_def(String(id))["nome"]),
					int(r.get("preco", 0)), int(sis.jogador["ouro"])])
			_save(); _atualizar_menu(); _refresh_hud(true)
			return
	# ja tem todas: cicla a ativa
	var idx: int = sis.montarias_possuidas.find(sis.montaria_ativa)
	var prox := String(sis.montarias_possuidas[(idx + 1) % sis.montarias_possuidas.size()])
	sis.selecionar_montaria(prox)
	_log("Montaria ativa: %s." % String(SistemasScript.montaria_def(prox)["nome"]))
	_save(); _atualizar_menu()

func _entrar_dungeon_menu() -> void:
	if andar < 8:
		_log("Dungeon: desca ate uma cidade subterranea (z8-z15) e pise no portal roxo ao lado dela, ou use este botao ja no subsolo.")
		return
	_iniciar_dungeon_andar(andar)

func _iniciar_dungeon_andar(z: int) -> void:
	var id: String = sis.dungeon_do_andar(z)
	if id == "":
		return
	var centro := Vector2(MapaScript.DUNGEON_CENTRO) + Vector2(0.5, 0.5)
	var r: Dictionary = sis.iniciar_dungeon(id, centro)
	if not bool(r.get("ok", false)):
		_log("Dungeon nao comecou (%s)." % String(r.get("motivo", "?")))
		return
	if menu_overlay:
		menu_overlay.visible = false
	_tocar_sfx("portal")
	_teleportar(centro + Vector2(0, MapaScript.DUNGEON_MEIA - 7), z)
	_log("DUNGEON: %s (nivel recomendado %d). Ondas, boss e bau. Portal sul = sair." % [
		String(r["nome"]), int(r["nivel_rec"])])
	_processar_eventos(r.get("eventos", []))
	_save()

func _sair_dungeon() -> void:
	var z := andar
	sis.sair_dungeon()
	var entrada: Vector2i = MapaScript.dungeon_entrada(z)
	_tocar_sfx("portal")
	_teleportar(Vector2(entrada) + Vector2(-2.5, 0.5), z)
	_log("Saiu da dungeon.")
	_save()

func _entrar_arena() -> void:
	if menu_overlay:
		menu_overlay.visible = false
	var centro := Vector2(MapaScript.ARENA_CENTRO) + Vector2(0.5, 0.5)
	_teleportar(centro + Vector2(-5, 0), 7)
	_comecar_duelo(centro)

func _comecar_duelo(centro: Vector2) -> void:
	var r: Dictionary = sis.iniciar_pvp(centro, 7)
	if not bool(r.get("ok", false)):
		_log("Duelo nao comecou (%s)." % String(r.get("motivo", "?")))
		return
	_tocar_sfx("sino_arena")
	sis.definir_alvo(int(r["uid"]))
	_log("ARENA PvP: %s, %s Lv.%d. Voce e %s (%d pontos). Portal sul = desistir." % [
		String(r["nome"]), String(r["vocacao"]), int(r["nivel"]),
		String(r["titulo"]), int(sis.pvp["pontos"])])
	_save()

func _sair_arena() -> void:
	sis.sair_pvp()
	_tocar_sfx("portal")
	_teleportar(Vector2(MapaScript.ARENA_PORTAL) + Vector2(-2.5, 0.5), 7)
	_log("Saiu da arena.")
	_save()

func _checar_portal_especial(tile: Vector2i) -> bool:
	# dungeon: entrada (cidade subterranea) / saida (arena sul)
	if andar >= 8 and tile == MapaScript.dungeon_entrada(andar):
		_iniciar_dungeon_andar(andar)
		return true
	if andar >= 8 and tile == MapaScript.dungeon_saida() \
			and not sis.dungeon_atual.is_empty():
		_sair_dungeon()
		return true
	if andar == 7 and tile == MapaScript.ARENA_PORTAL:
		_entrar_arena()
		return true
	if andar == 7 and tile == MapaScript.arena_saida():
		_sair_arena()
		return true
	return false

func _checar_bau_dungeon() -> void:
	if sis.dungeon_atual.is_empty() \
			or String(sis.dungeon_atual.get("fase", "")) != "bau":
		return
	var centro: Vector2 = sis.dungeon_atual.get("centro", Vector2.ZERO)
	if andar == int(sis.dungeon_atual.get("andar", -1)) \
			and p_pos.distance_to(centro) < 1.6:
		var r: Dictionary = sis.abrir_bau_dungeon()
		if bool(r.get("ok", false)):
			_tocar_sfx("bau")
			_log("BAU DA DUNGEON: +%d ouro, +%d XP%s. Portal sul pra sair." % [
				int(r["ouro"]), int(r["xp"]),
				(", item: " + SistemasScript.nome_item(String(r["item"])))
				if String(r["item"]) != "" else ""])
			_save(); _refresh_hud(true)

func _atualizar_boss_bar() -> void:
	if not boss_bar:
		return
	var alvo: Dictionary = {}
	var m_alvo: Dictionary = sis.monstro_por_uid(sis.alvo_uid)
	if not m_alvo.is_empty() and String(m_alvo["estado"]) != "morto" \
			and (bool(m_alvo.get("boss", false)) or bool(m_alvo.get("pvp", false))):
		alvo = m_alvo
	else:
		for m in sis.monstros_ativos:
			if (bool(m.get("boss", false)) or bool(m.get("pvp", false))) \
					and bool(m.get("aggro", false)) \
					and String(m["estado"]) != "morto" \
					and int(m["andar"]) == andar \
					and (m["pos"] as Vector2).distance_to(p_pos) < 20.0:
				alvo = m
				break
	if alvo.is_empty():
		boss_bar.visible = false
	else:
		boss_bar.visible = true
		var fase_txt := ""
		if bool(alvo.get("boss", false)):
			fase_txt = " · FASE %d/3" % int(alvo.get("fase_boss", 1))
		boss_bar_lbl.text = "%s%s · %d/%d" % [String(alvo["nome"]), fase_txt,
			int(alvo["hp"]), int(alvo["hp_max"])]
		boss_bar_fill.size.x = 436.0 * clampf(
			float(int(alvo["hp"])) / float(maxi(1, int(alvo["hp_max"]))), 0.0, 1.0)
	if lbl_objetivo:
		var txt := ""
		if not sis.dungeon_atual.is_empty():
			var d := SistemasScript.dungeon_def(String(sis.dungeon_atual["id"]))
			if String(sis.dungeon_atual.get("fase", "")) == "bau":
				txt = "%s: abra o bau no centro!" % String(d["nome"])
			elif String(sis.dungeon_atual.get("fase", "")) == "fim":
				txt = "%s completa! Portal sul pra sair." % String(d["nome"])
			else:
				txt = "%s · onda %d/%d · vivos %d" % [String(d["nome"]),
					int(sis.dungeon_atual.get("onda", 0)) + 1,
					(d["ondas"] as Array).size() + 1,
					int(sis.dungeon_atual.get("vivos", 0))]
		elif not sis.pvp_atual.is_empty():
			txt = "Duelo contra %s · %s · %d pontos" % [
				String(sis.pvp_atual.get("nome", "")), sis.titulo_pvp(),
				int(sis.pvp["pontos"])]
		elif sis.montado:
			txt = "%s · stamina %d%%" % [
				String(SistemasScript.montaria_def(sis.montaria_ativa)["nome"]),
				int(sis.montaria_stamina)]
		lbl_objetivo.text = txt
	if btn_montaria_hud:
		btn_montaria_hud.text = "Desmontar" if sis.montado else \
			("Montar: " + String(SistemasScript.montaria_def(sis.montaria_ativa)["nome"]).split(" ")[0]
			if sis.montaria_ativa != "" else "Montaria (Menu)")

func _desenhar_portal(c: Control, tile: Vector2i, cor: Color, rotulo: String) -> void:
	var centro := _tela_pos(Vector2(tile) + Vector2(0.5, 0.5))
	if centro.x < -80 or centro.y < -80 or centro.x > c.size.x + 80 \
			or centro.y > c.size.y + 80:
		return
	var pulso := 0.8 + sin(Time.get_ticks_msec() / 260.0) * 0.2
	c.draw_circle(centro + Vector2(0, 6), tile_px * 0.62, Color(cor, 0.28 * pulso))
	c.draw_arc(centro + Vector2(0, 6), tile_px * 0.55, 0, TAU, 32,
		Color(cor, 0.95), 4.0)
	c.draw_arc(centro + Vector2(0, 6), tile_px * 0.36, 0, TAU, 28,
		Color(1, 1, 1, 0.75), 2.5)
	c.draw_string_outline(fonte, centro + Vector2(-70, -tile_px * 0.72),
		rotulo, HORIZONTAL_ALIGNMENT_CENTER, 140.0, 14, 4, Color.BLACK)
	c.draw_string(fonte, centro + Vector2(-70, -tile_px * 0.72), rotulo,
		HORIZONTAL_ALIGNMENT_CENTER, 140.0, 14, Color(1, 0.95, 0.80))

func _desenhar_portais_v18(c: Control) -> void:
	if andar >= 8:
		var id: String = sis.dungeon_do_andar(andar)
		var nome := String(SistemasScript.dungeon_def(id)["nome"]) if id != "" else "Dungeon"
		_desenhar_portal(c, MapaScript.dungeon_entrada(andar),
			Color(0.65, 0.35, 1.0), "DUNGEON: " + nome)
		if not sis.dungeon_atual.is_empty():
			_desenhar_portal(c, MapaScript.dungeon_saida(),
				Color(0.35, 0.85, 1.0), "SAIR")
			if String(sis.dungeon_atual.get("fase", "")) in ["bau", "fim"]:
				var centro: Vector2 = sis.dungeon_atual.get("centro", Vector2.ZERO)
				var pos := _tela_pos(centro)
				c.draw_circle(pos + Vector2(0, 10), 24, Color(0, 0, 0, 0.35))
				if sprites_decor.has("bau"):
					c.draw_texture_rect(sprites_decor["bau"],
						Rect2(pos - Vector2(28, 28), Vector2(56, 56)), false)
				else:
					c.draw_rect(Rect2(pos - Vector2(22, 16), Vector2(44, 32)),
						Color(0.55, 0.36, 0.16))
				c.draw_string_outline(fonte, pos + Vector2(-50, -34), "BAU",
					HORIZONTAL_ALIGNMENT_CENTER, 100.0, 16, 4, Color.BLACK)
				c.draw_string(fonte, pos + Vector2(-50, -34), "BAU",
					HORIZONTAL_ALIGNMENT_CENTER, 100.0, 16, Color(1, 0.88, 0.45))
	if andar == 7:
		_desenhar_portal(c, MapaScript.ARENA_PORTAL,
			Color(1.0, 0.55, 0.25), "ARENA PvP")
		_desenhar_portal(c, MapaScript.arena_saida(),
			Color(0.35, 0.85, 1.0), "SAIR DA ARENA")

func _desenhar_montaria(c: Control) -> void:
	# montaria procedural pixel-ish sob o jogador: corpo, cabeca, pernas
	# animadas, sela; cor/forma variam por montaria
	var def := SistemasScript.montaria_def(sis.montaria_ativa)
	if def.is_empty():
		return
	var cor: Color = def["cor"]
	var centro := _tela_pos(p_pos)
	var a := _anim_estado("jogador")
	var fase: float = float(a.get("fase", 0.0))
	var andando: bool = bool(a.get("andando", false))
	var dir_x := 1.0 if facing.x >= 0.0 else -1.0
	var w := tile_px * 1.55
	var h := tile_px * 0.78
	var base := centro + Vector2(0, tile_px * 0.34)
	c.draw_circle(base + Vector2(0, 4), w * 0.42, Color(0, 0, 0, 0.32))
	# pernas
	for i in 4:
		var lx := base.x + dir_x * (-w * 0.34 + float(i % 2) * w * 0.62)
		var bal := sin(fase * 2.0 + float(i) * PI) * 5.0 if andando else 0.0
		c.draw_line(Vector2(lx, base.y - h * 0.25),
			Vector2(lx + bal, base.y + h * 0.28), cor.darkened(0.25), 6.0)
	# corpo
	c.draw_rect(Rect2(base - Vector2(w * 0.48, h * 0.62), Vector2(w * 0.96, h * 0.55)), cor)
	c.draw_rect(Rect2(base - Vector2(w * 0.48, h * 0.62), Vector2(w * 0.96, h * 0.16)), cor.lightened(0.18))
	# pescoco + cabeca na direcao
	var cab := base + Vector2(dir_x * w * 0.58, -h * 0.72)
	c.draw_line(base + Vector2(dir_x * w * 0.36, -h * 0.45), cab, cor, 13.0)
	c.draw_rect(Rect2(cab - Vector2(11, 9), Vector2(24, 17)), cor.lightened(0.08))
	c.draw_circle(cab + Vector2(dir_x * 5, -3), 2.6, Color(0.08, 0.06, 0.05))
	# orelha/chifre/asa por tipo
	match sis.montaria_ativa:
		"dragao_filhote":
			var asa := PackedVector2Array([base + Vector2(-4, -h * 0.6),
				base + Vector2(-w * 0.55, -h * 1.35), base + Vector2(w * 0.12, -h * 0.85)])
			c.draw_colored_polygon(asa, Color(cor, 0.75))
			c.draw_line(cab + Vector2(-dir_x * 6, -8), cab + Vector2(-dir_x * 13, -19),
				Color(0.95, 0.90, 0.75), 4.0)
		"veado":
			c.draw_line(cab + Vector2(0, -8), cab + Vector2(-dir_x * 8, -24),
				Color(0.75, 0.62, 0.42), 3.5)
			c.draw_line(cab + Vector2(0, -8), cab + Vector2(dir_x * 8, -24),
				Color(0.75, 0.62, 0.42), 3.5)
		"lobo_montaria", "urso":
			c.draw_circle(cab + Vector2(-6, -10), 5.0, cor.darkened(0.12))
			c.draw_circle(cab + Vector2(6, -10), 5.0, cor.darkened(0.12))
		"lagarto":
			for i in 5:
				var sx := base.x - w * 0.36 + float(i) * w * 0.18
				c.draw_colored_polygon(PackedVector2Array([
					Vector2(sx - 6, base.y - h * 0.62),
					Vector2(sx, base.y - h * 0.95),
					Vector2(sx + 6, base.y - h * 0.62)]), Color(1, 0.55, 0.20))
		_:
			c.draw_line(cab + Vector2(-dir_x * 4, -8), cab + Vector2(-dir_x * 7, -18), cor.darkened(0.3), 4.0)
	# rabo + sela
	c.draw_line(base + Vector2(-dir_x * w * 0.48, -h * 0.5),
		base + Vector2(-dir_x * w * 0.66, -h * 0.05 + sin(fase * 2.0) * 3.0),
		cor.darkened(0.35), 5.0)
	c.draw_rect(Rect2(base - Vector2(15, h * 0.78), Vector2(30, 12)),
		Color(0.45, 0.24, 0.12))
	c.draw_rect(Rect2(base - Vector2(15, h * 0.78), Vector2(30, 4)),
		Color(0.85, 0.65, 0.30))


# ---------- prova (screenshot/dump sob demanda, nao roda no jogo normal) ----------
# godot --path . --rendering-driver opengl3 -- --prova=/tmp/x.png --prova-pos=512,528,7
func _prova_se_pedido() -> void:
	var pos_arg := ""
	var prova_mapa := false
	var prova_fase := -1.0
	var prova_loja := false
	var prova_vocacao := false
	var prova_menu := false
	var prova_pause := false
	var prova_inspecionar := false
	var prova_chao := false
	var prova_mochila := false
	var prova_v18 := false
	var prova_online := false
	var prova_lan := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--prova="):
			prova_path = arg.trim_prefix("--prova=")
		elif arg.begins_with("--prova-pos="):
			pos_arg = arg.trim_prefix("--prova-pos=")
		elif arg == "--prova-mapa":
			prova_mapa = true
		elif arg.begins_with("--prova-hora="):
			hora_jogo = clampf(float(arg.trim_prefix("--prova-hora=")), 0.0, 23.99)
		elif arg.begins_with("--prova-clima="):
			clima_forcado = arg.trim_prefix("--prova-clima=")
		elif arg.begins_with("--prova-fase="):
			prova_fase = float(arg.trim_prefix("--prova-fase="))
		elif arg == "--prova-loja":
			prova_loja = true
		elif arg == "--prova-vocacao":
			prova_vocacao = true
		elif arg == "--prova-menu":
			prova_menu = true
		elif arg == "--prova-pause":
			prova_pause = true
		elif arg == "--prova-inspecionar":
			prova_inspecionar = true
		elif arg == "--prova-chao":
			prova_chao = true
		elif arg == "--prova-mochila":
			prova_mochila = true
		elif arg == "--prova-v18":
			prova_v18 = true
		elif arg == "--prova-online":
			prova_online = true
		elif arg == "--prova-lan":
			prova_lan = true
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
	_atualizar_clima(0.016)
	for i in 40:
		_atualizar_clima(0.05)
	if prova_fase >= 0.0:
		var aj := _anim_estado("jogador")
		aj["andando"] = true; aj["fase"] = prova_fase
		aj["dir"] = Vector2(0, 1); aj["pos_ant"] = p_pos
	_atualizar_minimapa_tex(true)
	if minimap:
		minimap.queue_redraw()
	if prova_mapa:
		_abrir_mapa_grande()
	if prova_loja:
		sis.jogador["ouro"] = 5000
		sis.mochila_adicionar_parcial("pele_lobo", 5)
		_abrir_loja("comerciante_capital")
	if prova_vocacao:
		_abrir_vocacao()
	if prova_pause:
		_abrir_pause()
	if prova_chao:
		sis.mochila_adicionar_parcial("cat_arma_400", 1)
		sis.dropar_item("cat_arma_400", 1, p_pos + Vector2(1.5, 0.5), andar)
		sis.dropar_item("pocao_vida", 2, p_pos + Vector2(-1.5, 0.5), andar)
		_refresh_hud(true)
	if prova_inspecionar:
		sis.mochila_adicionar_parcial("cat_arma_400", 1)
		sis.dropar_item("pele_lobo", 1, p_pos + Vector2(1.5, 0.5), andar)
		_abrir_inspecao("cat_arma_400", "inventario", "Na mochila: x1")
		_refresh_hud(true)
	if prova_mochila:
		sis.mochila = []
		sis.equipamento["mochila"] = ""
		sis.equipamento_conteudo = []
		sis.mochila_adicionar_parcial("mochila_grande", 1)
		sis.mochila_adicionar_parcial("pele_lobo", 4)
		sis.mochila_adicionar_parcial("pocao_vida", 3)
		sis.mochila_adicionar_parcial("cat_arma_400", 1)
		_refresh_hud(true)
		_abrir_container_inventario(0)
		_container_guardar(0)
		_container_guardar(0)
	if prova_v18:
		# montaria + boss com barra + dungeon (arena z8, onda ativa)
		sis.jogador["ouro"] = 50000
		sis.jogador["nivel"] = 30
		sis.comprar_montaria("cavalo")
		sis.montaria_ativa = "cavalo"; sis.montaria_stamina = 100.0
		if not sis.montado: sis.alternar_montaria()
		_iniciar_dungeon_andar(8)
		var uid_boss: int = sis.spawn_monstro("rei_rato", p_pos + Vector2(4, -2), 8)
		var mb: Dictionary = sis.monstro_por_uid(uid_boss)
		mb["aggro"] = true; mb["dano"] = 0
		sis.dungeon_atual["fase"] = "bau"
		for m in sis.monstros_ativos:
			m["dano"] = 0
			if m.get("dungeon", false) and int(m["uid"]) != uid_boss:
				m["estado"] = "morto"; m["aggro"] = false
		sis.jogador["hp_max"] = 9999; sis.jogador["hp"] = 9999
		if not sis.montado: sis.alternar_montaria()
		sis.definir_alvo(uid_boss)
		_atualizar_boss_bar()
		_refresh_hud(true)
	if prova_online:
		_abrir_login_online()
	if prova_lan:
		lan.transporte_teste = true
		(lan_campos["nome"] as LineEdit).text = "Mundo do Felipe"
		_criar_mundo_lan()
		lan.descobertos = [{"id": "H4-7K2QX9", "nome": "Mundo do Amigo",
			"modo": "pvp", "anfitriao": "Amigo", "jogadores": 2,
			"ip": "192.168.0.10", "visto": 0.0}]
		_abrir_lan()
	if prova_menu:
		sis.jogador["ouro"] = 9000
		sis.comprar_casa(); sis.fundar_guild(); sis.recrutar_companheiro("ivo")
		_abrir_menu()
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

# ---------- v19 ONLINE: login/personagens/painel/perfil/chat ----------
func _iniciar_online() -> void:
	online = OnlineScript.new()
	online.name = "Online"
	add_child(online)
	online.configurar(String(cfg.get("servidor_url", "")),
		String(cfg.get("online_token", "")),
		cfg.get("online_personagem", {}) if cfg.get("online_personagem") is Dictionary else {})
	if not online.personagem.is_empty():
		nick_jogador = String(online.personagem.get("nick", nick_jogador))
		tint_jogador = OnlineScript.tint_roupa(
			online.personagem.get("roupa", {}))
	online.provedor_posicao = func() -> Dictionary:
		return {"x": p_pos.x, "y": p_pos.y, "z": andar,
			"hp": int(sis.jogador["hp"]), "mp": int(sis.jogador["mp"]),
			"nivel": int(sis.jogador["nivel"]),
			"xp": int(sis.jogador["xp"]), "ouro": int(sis.jogador["ouro"])}
	online.chat_novo.connect(_on_chat_remoto)
	_iniciar_lan()

func _salvar_online_cfg() -> void:
	cfg["servidor_url"] = online.base_url
	cfg["online_token"] = online.token
	cfg["online_personagem"] = online.personagem
	_save()

func _on_chat_remoto(mensagens: Array) -> void:
	for msg in mensagens:
		if String(msg.get("nick", "")) != nick_jogador:
			_log(OnlineScript.formatar_chat(msg))

func _enviar_chat_local(texto: String) -> void:
	var t := texto.strip_edges()
	if chat_input:
		chat_input.clear()
		chat_input.release_focus()
	if t == "":
		return
	if lan and lan.ativo:
		lan.enviar_chat(t)
	elif online and online.conectado:
		_log("[Global] %s: %s" % [nick_jogador, t])
		online.enviar_chat("global", t, func(r: Dictionary) -> void:
			if not bool(r.get("ok", false)):
				_log("Chat global nao enviou (%s)." % String(r.get("erro", "?"))))
	else:
		_log("Voce (offline): %s" % t)

func _remoto_por_id(id: Variant) -> Dictionary:
	if lan and lan.ativo:
		for jr in lan.jogadores_remotos:
			if str(jr["id"]) == str(id):
				return jr
	if online:
		for jr in online.jogadores_remotos:
			if str(jr["id"]) == str(id):
				return jr
	return {}

func _remotos_todos() -> Array:
	var lista: Array = []
	if lan and lan.ativo:
		lista.append_array(lan.jogadores_remotos)
	if online and online.conectado:
		lista.append_array(online.jogadores_remotos)
	return lista

func _remoto_no_toque(tile_toque: Vector2) -> Dictionary:
	if _remotos_todos().is_empty():
		return {}
	var melhor: Dictionary = {}
	var bd := 1.6
	for jr in _remotos_todos():
		if int(jr["z"]) != andar:
			continue
		var d: float = (jr["pos"] as Vector2).distance_to(tile_toque)
		if d < bd:
			bd = d
			melhor = jr
	if melhor.is_empty():
		return {}
	if (melhor["pos"] as Vector2).distance_to(p_pos) > 10.0:
		_log("%s esta longe: chegue perto pra inspecionar."
			% String(melhor["nick"]))
		return {}
	return melhor

func _party_xp_online(ev: Dictionary) -> void:
	if not online or not online.conectado:
		return
	if online.party_id == "" and online.party_membros.is_empty():
		return
	var participantes: Array = [online.meu_id()]
	for jr in online.jogadores_remotos:
		if int(jr["z"]) == andar and (jr["pos"] as Vector2).distance_to(p_pos) <= 14.0:
			participantes.append(jr["id"])
	var dano := {str(online.meu_id()): int(dano_por_uid.get(
		int(ev.get("uid", -1)), 0))}
	online.party_xp(String(ev.get("nome", "inimigo")), int(ev.get("xp", 0)),
		participantes, dano, func(r: Dictionary) -> void:
			if bool(r.get("ok", false)):
				_log("Party: XP de %s compartilhado com %d participante(s)."
					% [String(ev.get("nome", "")), participantes.size()])
			else:
				_log("Party XP nao registrou (%s)." % String(r.get("erro", "?"))))

func _campo(parent: Control, pos: Vector2, tam: Vector2, placeholder: String,
		segredo := false) -> LineEdit:
	var c := LineEdit.new()
	c.position = pos
	c.size = tam
	c.placeholder_text = placeholder
	c.secret = segredo
	c.max_length = 120
	c.add_theme_font_size_override("font_size", 17)
	c.add_theme_stylebox_override("normal",
		_estilo(Color(0.05, 0.04, 0.03, 0.98), Color(0.72, 0.55, 0.30), 6))
	c.add_theme_stylebox_override("focus",
		_estilo(Color(0.10, 0.08, 0.05, 0.98), Color(1.0, 0.85, 0.5), 6))
	parent.add_child(c)
	return c

func _build_online(layer: CanvasLayer) -> void:
	# --- tela inicial: login / personagens / criar personagem ---
	online_overlay = _overlay_base(layer)
	online_overlay.name = "OnlineOverlay"
	online_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	on_painel_login = _painel_overlay(online_overlay, 660, 600)
	_label(on_painel_login, "H4 MIRAGEM ONLINE", Vector2(24, 16), 30,
		Color(1, 0.88, 0.55))
	_label(on_painel_login, "Entre com sua conta ou jogue offline (v18).",
		Vector2(24, 56), 16, Color(0.92, 0.90, 0.82))
	on_campos["servidor"] = _campo(on_painel_login, Vector2(24, 92),
		Vector2(612, 48), "URL do servidor (ex.: https://meu-servidor) — vazio = offline")
	on_campos["usuario"] = _campo(on_painel_login, Vector2(24, 152),
		Vector2(612, 48), "Usuario")
	on_campos["email"] = _campo(on_painel_login, Vector2(24, 212),
		Vector2(612, 48), "Email (so no registro; no login pode ser usuario ou email)")
	(on_campos["email"] as LineEdit).virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
	on_campos["senha"] = _campo(on_painel_login, Vector2(24, 272),
		Vector2(612, 48), "Senha", true)
	_botao_overlay(on_painel_login, "Entrar", Vector2(24, 336),
		Vector2(296, 54), func() -> void: _acao_autenticar(false))
	_botao_overlay(on_painel_login, "Registrar", Vector2(340, 336),
		Vector2(296, 54), func() -> void: _acao_autenticar(true))
	_botao_overlay(on_painel_login, "Continuar sessao salva", Vector2(24, 402),
		Vector2(296, 54), func() -> void: _continuar_sessao())
	_botao_overlay(on_painel_login, "Status do servidor", Vector2(340, 402),
		Vector2(296, 54), func() -> void: _status_servidor_login())
	_botao_overlay(on_painel_login, "Jogar offline", Vector2(24, 468),
		Vector2(296, 54), func() -> void: _jogar_offline())
	_botao_overlay(on_painel_login, "Mundo LAN (amigo)", Vector2(340, 468),
		Vector2(296, 54), func() -> void: _abrir_lan())
	on_status = _label(on_painel_login, "", Vector2(24, 534), 16,
		Color(1, 0.85, 0.6))
	on_status.size = Vector2(612, 56)
	on_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# personagens da conta
	on_painel_personagens = _painel_overlay(online_overlay, 780, 600)
	_label(on_painel_personagens, "SEUS PERSONAGENS", Vector2(24, 16), 28,
		Color(1, 0.88, 0.55))
	on_pers_status = _label(on_painel_personagens,
		"Toque num personagem pra entrar no mundo.", Vector2(24, 54), 16)
	on_pers_status.size = Vector2(732, 28)
	var scroll_pers := ScrollContainer.new()
	scroll_pers.position = Vector2(20, 90)
	scroll_pers.size = Vector2(740, 396)
	on_painel_personagens.add_child(scroll_pers)
	on_lista_personagens = VBoxContainer.new()
	on_lista_personagens.add_theme_constant_override("separation", 8)
	on_lista_personagens.custom_minimum_size = Vector2(724, 0)
	scroll_pers.add_child(on_lista_personagens)
	_botao_overlay(on_painel_personagens, "Criar personagem", Vector2(24, 502),
		Vector2(232, 54), func() -> void: _mostrar_view_login("criar"))
	_botao_overlay(on_painel_personagens, "Atualizar", Vector2(272, 502),
		Vector2(160, 54), func() -> void: _carregar_personagens())
	_botao_overlay(on_painel_personagens, "Sair da conta", Vector2(448, 502),
		Vector2(180, 54), func() -> void: _sair_conta())
	_botao_overlay(on_painel_personagens, "Offline", Vector2(644, 502),
		Vector2(112, 54), func() -> void: _jogar_offline())
	# criar personagem: nick, mundo, classe, roupa/cor, estilo
	on_painel_criar = _painel_overlay(online_overlay, 860, 640)
	_label(on_painel_criar, "CRIAR PERSONAGEM", Vector2(24, 14), 28,
		Color(1, 0.88, 0.55))
	on_campos["nick"] = _campo(on_painel_criar, Vector2(24, 58),
		Vector2(500, 48), "Nick (3 a 20 caracteres)")
	_label(on_painel_criar, "Mundo:", Vector2(24, 122), 17)
	_botao_overlay(on_painel_criar, "PvE (sem ataque a jogador)",
		Vector2(120, 114), Vector2(340, 48), func() -> void:
			criar_sel["mundo"] = "pve"
			_atualizar_criar_preview())
	_botao_overlay(on_painel_criar, "PvP (pode atacar jogador)",
		Vector2(476, 114), Vector2(340, 48), func() -> void:
			criar_sel["mundo"] = "pvp"
			_atualizar_criar_preview())
	_label(on_painel_criar, "Classe:", Vector2(24, 182), 17)
	var classes := ["cavaleiro", "arqueiro", "mago", "druida"]
	for i in classes.size():
		var classe := String(classes[i])
		var def: Dictionary = SistemasScript.vocacao_def(classe)
		_botao_overlay(on_painel_criar, String(def["nome"]),
			Vector2(120 + i * 178, 174), Vector2(168, 48), func() -> void:
				criar_sel["classe"] = classe
				_atualizar_criar_preview())
	var linhas_cor := [["cor_cabelo", "Cabelo:"], ["cor_roupa", "Roupa:"],
		["cor_calca", "Calca:"]]
	for li in linhas_cor.size():
		var chave := String(linhas_cor[li][0])
		_label(on_painel_criar, String(linhas_cor[li][1]),
			Vector2(24, 240 + li * 56), 17)
		for ci in OnlineScript.PALETA_CORES.size():
			var cor_hex := String(OnlineScript.PALETA_CORES[ci])
			var bc := Button.new()
			bc.focus_mode = Control.FOCUS_NONE
			bc.position = Vector2(120 + ci * 44, 232 + li * 56)
			bc.size = Vector2(38, 38)
			bc.add_theme_stylebox_override("normal", _estilo(
				OnlineScript.cor_de_hex(cor_hex), Color(0.85, 0.75, 0.55), 6))
			bc.add_theme_stylebox_override("pressed", _estilo(
				OnlineScript.cor_de_hex(cor_hex).lightened(0.35),
				Color.WHITE, 6, 3))
			bc.pressed.connect(func() -> void:
				criar_sel[chave] = cor_hex
				_atualizar_criar_preview())
			on_painel_criar.add_child(bc)
	_label(on_painel_criar, "Estilo:", Vector2(24, 416), 17)
	on_campos["btn_estilo"] = _botao_overlay(on_painel_criar, "Estilo: classico",
		Vector2(120, 408), Vector2(300, 48), func() -> void:
			var idx := OnlineScript.ESTILOS_ROUPA.find(String(criar_sel["estilo"]))
			criar_sel["estilo"] = OnlineScript.ESTILOS_ROUPA[
				(idx + 1) % OnlineScript.ESTILOS_ROUPA.size()]
			_atualizar_criar_preview())
	var preview_cor := ColorRect.new()
	preview_cor.position = Vector2(448, 408)
	preview_cor.size = Vector2(64, 48)
	on_painel_criar.add_child(preview_cor)
	on_campos["preview_cor"] = preview_cor
	on_criar_status = _label(on_painel_criar, "", Vector2(24, 470), 16,
		Color(1, 0.9, 0.65))
	on_criar_status.size = Vector2(812, 64)
	on_criar_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_botao_overlay(on_painel_criar, "Criar personagem", Vector2(24, 548),
		Vector2(400, 56), func() -> void: _acao_criar_personagem())
	_botao_overlay(on_painel_criar, "Voltar", Vector2(456, 548),
		Vector2(380, 56), func() -> void: _carregar_personagens())
	_mostrar_view_login("login")
	_atualizar_criar_preview()
	# --- painel Online (amigos/party/troca/casas/...) ---
	painel_online_overlay = _overlay_base(layer)
	painel_online_overlay.name = "PainelOnline"
	painel_online_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var pp := _painel_overlay(painel_online_overlay, 940, 640)
	painel_titulo = _label(pp, "ONLINE", Vector2(20, 10), 24, Color(0.65, 0.92, 1.0))
	var abas := [["amigos", "Amigos"], ["party", "Party"], ["troca", "Troca"],
		["casas", "Casas"], ["guildas", "Guildas"], ["leilao", "Leilao"],
		["correio", "Correio"], ["ranking", "Ranking"], ["eventos", "Eventos"],
		["conquistas", "Conquistas"], ["loja", "Loja"], ["status", "Status"]]
	for i in abas.size():
		var aba := String(abas[i][0])
		_botao_overlay(pp, String(abas[i][1]),
			Vector2(20 + (i % 6) * 152, 48 + (i / 6) * 52),
			Vector2(144, 44), func() -> void: _abrir_painel_online(aba))
	var scroll_painel := ScrollContainer.new()
	scroll_painel.position = Vector2(16, 160)
	scroll_painel.size = Vector2(908, 404)
	pp.add_child(scroll_painel)
	painel_lista = VBoxContainer.new()
	painel_lista.add_theme_constant_override("separation", 8)
	painel_lista.custom_minimum_size = Vector2(892, 0)
	scroll_painel.add_child(painel_lista)
	painel_status = _label(pp, "", Vector2(20, 574), 15, Color(1, 0.88, 0.6))
	painel_status.size = Vector2(700, 52)
	painel_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_botao_overlay(pp, "Fechar", Vector2(760, 572), Vector2(160, 52),
		func() -> void: painel_online_overlay.visible = false)
	# --- perfil de jogador remoto ---
	perfil_overlay = _overlay_base(layer)
	perfil_overlay.name = "PerfilOnline"
	perfil_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var pf := _painel_overlay(perfil_overlay, 580, 560)
	_label(pf, "PERFIL DO JOGADOR", Vector2(20, 14), 24, Color(0.65, 0.92, 1.0))
	perfil_texto = _label(pf, "", Vector2(20, 54), 18)
	perfil_texto.size = Vector2(540, 150)
	perfil_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_botao_overlay(pf, "Adicionar amigo", Vector2(20, 216), Vector2(262, 52),
		func() -> void: _perfil_acao("amigo"))
	_botao_overlay(pf, "Convidar party", Vector2(298, 216), Vector2(262, 52),
		func() -> void: _perfil_acao("party"))
	_botao_overlay(pf, "Propor troca", Vector2(20, 280), Vector2(262, 52),
		func() -> void: _perfil_acao("troca"))
	_botao_overlay(pf, "Atacar (PvP)", Vector2(298, 280), Vector2(262, 52),
		func() -> void: _perfil_acao("atacar"))
	_label(pf, "Reportar por:", Vector2(20, 348), 16)
	var motivos := ["Ofensa", "Trapaca", "Spam"]
	for i in motivos.size():
		var motivo := String(motivos[i])
		_botao_overlay(pf, motivo, Vector2(20 + i * 182, 378),
			Vector2(172, 48), func() -> void: _perfil_reportar(motivo))
	_botao_overlay(pf, "Bloquear", Vector2(20, 442), Vector2(262, 52),
		func() -> void: _perfil_acao("bloquear"))
	_botao_overlay(pf, "Fechar", Vector2(298, 442), Vector2(262, 52),
		func() -> void: perfil_overlay.visible = false)

func _mostrar_view_login(view: String) -> void:
	on_painel_login.visible = view == "login"
	on_painel_personagens.visible = view == "personagens"
	on_painel_criar.visible = view == "criar"

func _atualizar_criar_preview() -> void:
	if on_criar_status:
		on_criar_status.text = "Mundo %s · classe %s · cabelo #%s · roupa #%s · calca #%s · estilo %s. O ID unico e gerado pelo servidor ao criar." % [
			String(criar_sel["mundo"]).to_upper(),
			String(SistemasScript.vocacao_def(String(criar_sel["classe"]))["nome"]),
			String(criar_sel["cor_cabelo"]), String(criar_sel["cor_roupa"]),
			String(criar_sel["cor_calca"]), String(criar_sel["estilo"])]
	if on_campos.has("btn_estilo"):
		(on_campos["btn_estilo"] as Button).text = "Estilo: " + String(criar_sel["estilo"])
	if on_campos.has("preview_cor"):
		(on_campos["preview_cor"] as ColorRect).color = OnlineScript.tint_roupa(criar_sel)

func _abrir_login_online() -> void:
	(on_campos["servidor"] as LineEdit).text = online.base_url
	_mostrar_view_login("login")
	on_status.text = "Sessao salva de %s: toque em Continuar." % nick_jogador \
		if online.token != "" else "Sem servidor configurado, o jogo roda offline igual a v18."
	online_overlay.visible = true

func _jogar_offline() -> void:
	online_overlay.visible = false
	painel_online_overlay.visible = false
	_log("Modo offline: mundo local da v18.")
	if sis.vocacao == "":
		_abrir_vocacao()

func _preparar_servidor_campo() -> String:
	var url := OnlineScript.normalizar_url(
		(on_campos["servidor"] as LineEdit).text)
	if url != online.base_url:
		online.configurar(url)  # servidor novo: token antigo nao vale
	cfg["servidor_url"] = url
	return url

func _acao_autenticar(registrar: bool) -> void:
	var url := _preparar_servidor_campo()
	if url == "":
		on_status.text = "Informe a URL do servidor ou toque em Jogar offline."
		return
	var usuario_ := (on_campos["usuario"] as LineEdit).text
	var email := (on_campos["email"] as LineEdit).text
	var senha := (on_campos["senha"] as LineEdit).text
	var erro := OnlineScript.validar_registro(usuario_, email, senha) if registrar \
		else OnlineScript.validar_login(
			usuario_ if usuario_.strip_edges() != "" else email, senha)
	if erro != "":
		on_status.text = erro
		return
	on_status.text = "Conectando no servidor..."
	var cb := func(r: Dictionary) -> void:
		if bool(r.get("ok", false)) and online.token != "":
			(on_campos["senha"] as LineEdit).text = ""
			_salvar_online_cfg()
			_log("Online: login feito. Escolha seu personagem.")
			_carregar_personagens()
		elif bool(r.get("ok", false)):
			on_status.text = "Servidor respondeu sem token. Tente Entrar."
		else:
			on_status.text = "Nao deu: " + String(r.get("erro", "?"))
	if registrar:
		online.registrar(usuario_, email, senha, cb)
	else:
		online.login(usuario_ if usuario_.strip_edges() != "" else email, senha, cb)

func _continuar_sessao() -> void:
	var url := _preparar_servidor_campo()
	if url == "" or online.token == "":
		on_status.text = "Sem sessao salva: faca login ou jogue offline."
		return
	on_status.text = "Conferindo sessao salva..."
	online.me(func(r: Dictionary) -> void:
		if bool(r.get("ok", false)):
			_carregar_personagens()
		else:
			on_status.text = "Sessao expirou (%s). Faca login de novo." \
				% String(r.get("erro", "?")))

func _status_servidor_login() -> void:
	var url := _preparar_servidor_campo()
	if url == "":
		on_status.text = "Informe a URL do servidor primeiro."
		return
	on_status.text = "Perguntando o status..."
	online.status_servidor(func(r: Dictionary) -> void:
		on_status.text = "Servidor: " + OnlineScript.resumir_item(r.get("dados")) \
			if bool(r.get("ok", false)) else "Sem resposta: " + String(r.get("erro", "?")))

func _sair_conta() -> void:
	online.sair()
	nick_jogador = "H4YZ1N"
	tint_jogador = Color.WHITE
	alvo_remoto = {}
	_salvar_online_cfg()
	_mostrar_view_login("login")
	on_status.text = "Saiu da conta. O save offline continua intacto."

func _carregar_personagens() -> void:
	_mostrar_view_login("personagens")
	for filho in on_lista_personagens.get_children():
		filho.queue_free()
	var carregando := Label.new()
	carregando.text = "Carregando personagens..."
	carregando.add_theme_font_size_override("font_size", 17)
	on_lista_personagens.add_child(carregando)
	online.listar_personagens(func(r: Dictionary) -> void:
		for filho in on_lista_personagens.get_children():
			filho.queue_free()
		if not bool(r.get("ok", false)):
			on_pers_status.text = "Nao carregou: " + String(r.get("erro", "?"))
			return
		var lista := OnlineScript.extrair_lista(r.get("dados"),
			["personagens", "lista"])
		if lista.is_empty():
			var vazio := Label.new()
			vazio.text = "Nenhum personagem ainda. Crie o primeiro!"
			vazio.add_theme_font_size_override("font_size", 17)
			on_lista_personagens.add_child(vazio)
		for item in lista:
			if not (item is Dictionary):
				continue
			var p: Dictionary = item
			var b := Button.new()
			b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size = Vector2(724, 56)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.add_theme_font_size_override("font_size", 18)
			b.add_theme_stylebox_override("normal",
				_estilo(Color(0.16, 0.12, 0.08, 0.98), Color(0.85, 0.65, 0.30), 8))
			b.add_theme_stylebox_override("pressed",
				_estilo(Color(0.38, 0.28, 0.14, 0.98), Color(1.0, 0.85, 0.5), 8))
			b.text = "  %s  ·  ID #%s  ·  mundo %s  ·  %s  ·  nivel %d" % [
				String(p.get("nick", "?")), str(p.get("id", "?")),
				String(p.get("mundo", "?")).to_upper(),
				String(p.get("classe", "?")), int(p.get("nivel", 1))]
			b.pressed.connect(func() -> void: _entrar_personagem(p))
			on_lista_personagens.add_child(b))

func _acao_criar_personagem() -> void:
	var nick := (on_campos["nick"] as LineEdit).text
	var erro := OnlineScript.validar_personagem(nick,
		String(criar_sel["mundo"]), String(criar_sel["classe"]))
	if erro != "":
		on_criar_status.text = erro
		return
	on_criar_status.text = "Criando personagem..."
	online.criar_personagem(nick, String(criar_sel["mundo"]),
		String(criar_sel["classe"]), criar_sel, func(r: Dictionary) -> void:
			if bool(r.get("ok", false)):
				var dados: Variant = r.get("dados")
				var p: Variant = dados.get("personagem", dados) \
					if dados is Dictionary else {}
				var novo_id := str(p.get("id", "?")) if p is Dictionary else "?"
				_carregar_personagens()
				on_pers_status.text = "Personagem criado! ID unico #%s. Toque nele pra entrar." % novo_id
				_log("Online: personagem %s criado (ID #%s)." % [nick, novo_id])
			else:
				on_criar_status.text = "Nao criou: " + String(r.get("erro", "?")))

func _aplicar_personagem_online(p: Dictionary) -> void:
	nick_jogador = String(p.get("nick", nick_jogador))
	tint_jogador = OnlineScript.tint_roupa(p.get("roupa", {}))
	var classe := String(p.get("classe", ""))
	if sis.vocacao == "" and OnlineScript.CLASSES.has(classe):
		sis.escolher_vocacao(classe)
	_refresh_hud(true)

func _entrar_personagem(p: Dictionary) -> void:
	on_pers_status.text = "Entrando no mundo %s..." \
		% String(p.get("mundo", "")).to_upper()
	online.personagem = p.duplicate(true)
	online.mundo = String(p.get("mundo", "pve"))
	online.entrar(p.get("id", ""), func(r: Dictionary) -> void:
		if bool(r.get("ok", false)):
			_aplicar_personagem_online(online.personagem)
			_salvar_online_cfg()
			online_overlay.visible = false
			_log("Online: %s entrou no mundo %s (ID #%s). Chat Global ligado."
				% [nick_jogador, online.mundo.to_upper(), str(online.meu_id())])
			if sis.vocacao == "":
				_abrir_vocacao()
		else:
			on_pers_status.text = "Nao entrou: " + String(r.get("erro", "?")))

# ---------- painel Online ----------
func _abrir_painel_online(aba: String) -> void:
	painel_aba = aba
	painel_online_overlay.visible = true
	_render_painel()

func _p_status(msg: String) -> void:
	if painel_status:
		painel_status.text = msg

func _p_linha(texto: String, cor := Color(0.94, 0.92, 0.85)) -> Label:
	var l := Label.new()
	l.text = texto
	l.custom_minimum_size = Vector2(880, 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 16)
	l.add_theme_color_override("font_color", cor)
	painel_lista.add_child(l)
	return l

func _p_botao(texto: String, cb: Callable, largura := 360.0) -> Button:
	var b := Button.new()
	b.text = texto
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(largura, 48)
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_stylebox_override("normal",
		_estilo(Color(0.20, 0.14, 0.08, 0.98), Color(0.85, 0.65, 0.30), 8))
	b.add_theme_stylebox_override("pressed",
		_estilo(Color(0.42, 0.28, 0.12, 0.98), Color(1.0, 0.85, 0.5), 8))
	b.pressed.connect(cb)
	painel_lista.add_child(b)
	return b

func _p_campo(chave: String, placeholder: String, largura := 520.0) -> LineEdit:
	var c := LineEdit.new()
	c.placeholder_text = placeholder
	c.text = String(painel_valores.get(chave, ""))
	c.custom_minimum_size = Vector2(largura, 48)
	c.max_length = 160
	c.add_theme_font_size_override("font_size", 16)
	c.add_theme_stylebox_override("normal",
		_estilo(Color(0.05, 0.04, 0.03, 0.98), Color(0.72, 0.55, 0.30), 6))
	c.text_changed.connect(func(t: String) -> void: painel_valores[chave] = t)
	painel_campos[chave] = c
	painel_lista.add_child(c)
	return c

func _p_valor(chave: String) -> String:
	if painel_campos.has(chave) and is_instance_valid(painel_campos[chave]):
		return (painel_campos[chave] as LineEdit).text.strip_edges()
	return String(painel_valores.get(chave, "")).strip_edges()

func _p_resultado(r: Dictionary, sucesso: String) -> void:
	if bool(r.get("ok", false)):
		_p_status(sucesso)
		_log("Online: " + sucesso)
		_render_painel()
	else:
		_p_status("Nao deu: " + String(r.get("erro", "?")))

## Busca uma lista no servidor e desenha linhas + botoes por item.
## chamar: func(cb) -> online.<endpoint>(cb); montar: func(item) -> [[texto, cb], ...]
func _comprar_cosmetico(iid: String) -> void:
	online.comprar_cosmetico(iid, func(r: Dictionary) -> void:
		_log("Loja cosmetica: " + ("comprado!" if bool(r.get("ok", false)) else String(r.get("erro", "falhou"))))
		_render_painel())

func _p_buscar(chaves: Array, chamar: Callable, montar: Callable) -> void:
	var carregando := _p_linha("Carregando do servidor...")
	chamar.call(func(r: Dictionary) -> void:
		if not is_instance_valid(carregando):
			return
		carregando.queue_free()
		if not bool(r.get("ok", false)):
			_p_linha("Nao carregou: " + String(r.get("erro", "?")),
				Color(1, 0.65, 0.55))
			return
		var lista := OnlineScript.extrair_lista(r.get("dados"), chaves)
		if lista.is_empty():
			_p_linha("(nada aqui ainda)")
			return
		for item in lista:
			var linha := HBoxContainer.new()
			linha.add_theme_constant_override("separation", 8)
			painel_lista.add_child(linha)
			var l := Label.new()
			l.text = OnlineScript.resumir_item(item)
			l.custom_minimum_size = Vector2(560, 44)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			l.add_theme_font_size_override("font_size", 15)
			linha.add_child(l)
			if item is Dictionary:
				for acao in montar.call(item):
					var b := Button.new()
					b.text = String(acao[0])
					b.focus_mode = Control.FOCUS_NONE
					b.custom_minimum_size = Vector2(150, 46)
					b.add_theme_font_size_override("font_size", 15)
					b.add_theme_stylebox_override("normal", _estilo(
						Color(0.20, 0.14, 0.08, 0.98), Color(0.85, 0.65, 0.30), 8))
					b.pressed.connect(acao[1])
					linha.add_child(b))

func _itens_mochila() -> Array:
	var ids: Array = []
	for slot in sis.mochila:
		var id := String(slot.get("id", ""))
		if id != "" and not ids.has(id):
			ids.append(id)
	return ids

func _item_atual(idx: int) -> String:
	var ids := _itens_mochila()
	if ids.is_empty():
		return ""
	return String(ids[abs(idx) % ids.size()])

func _render_painel() -> void:
	if not painel_lista:
		return
	for filho in painel_lista.get_children():
		filho.queue_free()
	painel_campos.clear()
	var titulos := {"amigos": "AMIGOS", "party": "PARTY", "troca": "TROCA",
		"casas": "CASAS", "guildas": "GUILDAS", "leilao": "LEILAO",
		"correio": "CORREIO", "ranking": "RANKING", "eventos": "EVENTOS",
		"conquistas": "CONQUISTAS", "loja": "LOJA COSMETICA",
		"status": "STATUS / CONTA"}
	painel_titulo.text = "ONLINE · " + String(titulos.get(painel_aba, painel_aba))
	if not online.logado():
		_p_linha("Voce esta offline. Configure o servidor e faca login "
			+ "pra usar amigos, party, troca, casas, guildas, leilao, "
			+ "correio, ranking, eventos, conquistas e loja cosmetica.")
		_p_botao("Abrir login online", func() -> void:
			painel_online_overlay.visible = false
			_abrir_login_online())
		return
	if not online.conectado:
		_p_linha("Logado, mas sem personagem no mundo. Entre com um "
			+ "personagem pra chat global, posicao e jogadores ao redor.",
			Color(1, 0.88, 0.6))
	match painel_aba:
		"amigos":
			_p_campo("amigo", "Nick ou ID do amigo")
			_p_botao("Adicionar amigo", func() -> void:
				online.amigos_adicionar(_p_valor("amigo"),
					func(r: Dictionary) -> void:
						_p_resultado(r, "Pedido de amizade enviado.")))
			_p_buscar(["amigos", "lista"],
				func(cb: Callable) -> void: online.amigos_listar(cb),
				func(item: Dictionary) -> Array:
					var alvo := str(item.get("nick", item.get("id", "")))
					return [["Aceitar", func() -> void:
						online.amigos_aceitar(alvo,
							func(r: Dictionary) -> void:
								_p_resultado(r, "Amizade aceita."))]])
		"party":
			_p_linha("Party online: %s · membros: %s. Matando junto, o XP "
				% [online.party_id if online.party_id != "" else "nenhuma",
					str(online.party_membros.size())]
				+ "e compartilhado com quem bateu no mesmo inimigo.")
			_p_botao("Criar party", func() -> void:
				online.party_criar(func(r: Dictionary) -> void:
					_p_resultado(r, "Party criada.")))
			_p_campo("party_convidar", "Nick ou ID pra convidar")
			_p_botao("Convidar pra party", func() -> void:
				online.party_convidar(_p_valor("party_convidar"),
					func(r: Dictionary) -> void:
						_p_resultado(r, "Convite de party enviado.")))
			_p_campo("party_aceitar", "ID da party / quem convidou")
			_p_botao("Aceitar convite", func() -> void:
				online.party_aceitar(_p_valor("party_aceitar"),
					func(r: Dictionary) -> void:
						_p_resultado(r, "Voce entrou na party.")))
		"troca":
			var item_troca := _item_atual(troca_item_idx)
			_p_campo("troca_destino", "Nick ou ID de quem recebe")
			_p_botao("Item: %s (toque pra trocar)" % (
				SistemasScript.nome_item(item_troca) if item_troca != ""
				else "mochila vazia"), func() -> void:
					troca_item_idx += 1
					_render_painel(), 520.0)
			_p_campo("troca_qtd", "Quantidade (ex.: 1)", 240.0)
			_p_botao("Propor troca", func() -> void:
				if item_troca == "":
					_p_status("Mochila vazia: nada pra trocar.")
					return
				online.troca_propor(_p_valor("troca_destino"), item_troca,
					maxi(1, int(_p_valor("troca_qtd"))),
					func(r: Dictionary) -> void:
						_p_resultado(r, "Troca proposta.")))
			_p_buscar(["trocas", "lista"],
				func(cb: Callable) -> void: online.troca_listar(cb),
				func(item: Dictionary) -> Array:
					var tid: Variant = item.get("id", "")
					return [["Aceitar", func() -> void:
						online.troca_aceitar(tid,
							func(r: Dictionary) -> void:
								_p_resultado(r, "Troca aceita."))]])
		"casas":
			_p_linha("Casas do mundo %s. Comprar, dar lance e abrir/fechar "
				% online.mundo.to_upper()
				+ "a porta direto na lista; vender, transferir, permissoes, "
				+ "kick e banir usam os campos abaixo.")
			_p_campo("casa_valor", "Valor do lance / preco de venda", 360.0)
			_p_campo("casa_id", "ID da sua casa (vender/transferir/kick...)", 360.0)
			_p_campo("casa_alvo", "Nick ou ID (transferir/permissao/kick/banir)")
			var acoes_casa := [["Vender minha casa", "vender"],
				["Transferir casa", "transferir"],
				["Permissao total (porta/itens/bau)", "permissoes"],
				["Kick da casa", "kick"], ["Banir da casa", "banir"]]
			for par in acoes_casa:
				var acao := String(par[1])
				_p_botao(String(par[0]), func() -> void:
					var payload := {"nick_ou_id": _p_valor("casa_alvo"),
						"novo_dono": _p_valor("casa_alvo"),
						"preco": int(_p_valor("casa_valor")),
						"porta": true, "itens": true, "bau": true,
						"total": true}
					online.casa_acao(_p_valor("casa_id"), acao, payload,
						func(r: Dictionary) -> void:
							_p_resultado(r, "Casa: %s feito." % acao)))
			_p_buscar(["casas", "lista"],
				func(cb: Callable) -> void: online.casas_listar(cb),
				func(item: Dictionary) -> Array:
					var cid: Variant = item.get("id", "")
					return [
						["Comprar", func() -> void:
							online.casa_acao(cid, "comprar", {},
								func(r: Dictionary) -> void:
									_p_resultado(r, "Casa comprada."))],
						["Lance", func() -> void:
							online.casa_acao(cid, "lance",
								{"valor": int(_p_valor("casa_valor")),
									"lance": int(_p_valor("casa_valor"))},
								func(r: Dictionary) -> void:
									_p_resultado(r, "Lance enviado."))],
						["Porta", func() -> void:
							online.casa_acao(cid, "porta", {},
								func(r: Dictionary) -> void:
									_p_resultado(r, "Porta alternada."))]])
		"guildas":
			_p_campo("guilda_nome", "Nome da guilda pra fundar")
			_p_botao("Fundar guilda", func() -> void:
				online.guildas_criar(_p_valor("guilda_nome"),
					func(r: Dictionary) -> void:
						_p_resultado(r, "Guilda fundada.")))
			_p_buscar(["guildas", "lista"],
				func(cb: Callable) -> void: online.guildas_listar(cb),
				func(item: Dictionary) -> Array:
					var gid := str(item.get("id", item.get("nome", "")))
					return [["Entrar", func() -> void:
						online.guildas_entrar(gid,
							func(r: Dictionary) -> void:
								_p_resultado(r, "Voce entrou na guilda."))]])
		"leilao":
			var item_leilao := _item_atual(leilao_item_idx)
			_p_botao("Item: %s (toque pra trocar)" % (
				SistemasScript.nome_item(item_leilao) if item_leilao != ""
				else "mochila vazia"), func() -> void:
					leilao_item_idx += 1
					_render_painel(), 520.0)
			_p_campo("leilao_preco", "Preco em ouro (ex.: 500)", 300.0)
			_p_botao("Anunciar no leilao", func() -> void:
				if item_leilao == "":
					_p_status("Mochila vazia: nada pra anunciar.")
					return
				online.leilao_criar(item_leilao, 1,
					maxi(1, int(_p_valor("leilao_preco"))),
					func(r: Dictionary) -> void:
						_p_resultado(r, "Item anunciado no leilao.")))
			_p_buscar(["leilao", "itens", "lista"],
				func(cb: Callable) -> void: online.leilao_listar(cb),
				func(item: Dictionary) -> Array:
					var lid: Variant = item.get("id", "")
					return [["Comprar", func() -> void:
						online.leilao_comprar(lid,
							func(r: Dictionary) -> void:
								_p_resultado(r, "Compra do leilao feita."))]])
		"correio":
			_p_campo("correio_destino", "Destinatario (nick ou ID)")
			_p_campo("correio_assunto", "Assunto")
			_p_campo("correio_texto", "Mensagem", 700.0)
			_p_botao("Enviar correio", func() -> void:
				online.correio_enviar(_p_valor("correio_destino"),
					_p_valor("correio_assunto"), _p_valor("correio_texto"),
					func(r: Dictionary) -> void:
						_p_resultado(r, "Correio enviado.")))
			_p_buscar(["correio", "mensagens", "lista"],
				func(cb: Callable) -> void: online.correio_listar(cb),
				func(_item: Dictionary) -> Array: return [])
		"ranking":
			_p_buscar(["ranking", "jogadores", "lista"],
				func(cb: Callable) -> void: online.ranking(cb),
				func(_item: Dictionary) -> Array: return [])
		"eventos":
			if not online.eventos_remotos.is_empty():
				_p_linha("Eventos ativos no mundo agora:")
				for ev in online.eventos_remotos:
					_p_linha("· " + OnlineScript.resumir_item(ev))
			_p_buscar(["eventos", "lista"],
				func(cb: Callable) -> void: online.eventos(cb),
				func(_item: Dictionary) -> Array: return [])
		"conquistas":
			_p_buscar(["conquistas", "lista"],
				func(cb: Callable) -> void: online.conquistas(cb),
				func(_item: Dictionary) -> Array: return [])
		"loja":
			_p_linha("Loja cosmetica do servidor (roupas/cores/estilos). Toque Comprar (ouro do servidor).")
			_p_buscar(["loja", "itens", "cosmeticos", "lista"],
				func(cb: Callable) -> void: online.loja_cosmetica(cb),
				func(item: Dictionary) -> Array:
					if bool(item.get("comprado", false)):
						return [["Ja tem", func() -> void: pass]]
					var iid := str(item.get("id", ""))
					return [["Comprar", func() -> void: _comprar_cosmetico(iid)]])
		"status":
			_p_linha("Servidor: %s" % online.base_url)
			_p_linha("Personagem: %s (ID #%s) · mundo %s · conectado: %s" % [
				nick_jogador, str(online.meu_id()), online.mundo.to_upper(),
				"sim" if online.conectado else "nao"])
			_p_linha("Jogadores ao redor agora: %d"
				% online.jogadores_remotos.size())
			var carregando := _p_linha("Status do servidor: carregando...")
			online.status_servidor(func(r: Dictionary) -> void:
				if is_instance_valid(carregando):
					carregando.text = "Status do servidor: " + (
						OnlineScript.resumir_item(r.get("dados"))
						if bool(r.get("ok", false))
						else "sem resposta (%s)" % String(r.get("erro", "?"))))
			_p_botao("Trocar de personagem / login", func() -> void:
				painel_online_overlay.visible = false
				_abrir_login_online())
			_p_botao("Sair da conta", func() -> void:
				_sair_conta()
				_render_painel())

# ---------- perfil de jogador remoto ----------
func _abrir_perfil(jr: Dictionary) -> void:
	perfil_atual = jr.duplicate(true)
	_atualizar_perfil_texto()
	perfil_overlay.visible = true
	online.perfil(jr.get("id", ""), func(r: Dictionary) -> void:
		if bool(r.get("ok", false)) and r.get("dados") is Dictionary:
			var d: Dictionary = r["dados"]
			var p: Variant = d.get("perfil", d.get("personagem", d))
			if p is Dictionary:
				for chave in p:
					perfil_atual[chave] = p[chave]
				_atualizar_perfil_texto())

func _atualizar_perfil_texto() -> void:
	var p := perfil_atual
	perfil_texto.text = "%s  ·  ID #%s\nClasse: %s · Nivel: %d\nGuilda: %s\nMundo: %s · posicao %d,%d andar %d" % [
		String(p.get("nick", "?")), str(p.get("id", "?")),
		String(p.get("classe", "?")), int(p.get("nivel", 1)),
		String(p.get("guild", p.get("guilda", ""))) if String(
			p.get("guild", p.get("guilda", ""))) != "" else "nenhuma",
		online.mundo.to_upper() if online else "-",
		int((p.get("pos", Vector2.ZERO) as Vector2).x),
		int((p.get("pos", Vector2.ZERO) as Vector2).y), int(p.get("z", 7))]

func _perfil_acao(acao: String) -> void:
	var id: Variant = perfil_atual.get("id", "")
	var nick := String(perfil_atual.get("nick", "?"))
	match acao:
		"amigo":
			online.amigos_adicionar(str(id), func(r: Dictionary) -> void:
				_log("Online: pedido de amizade pra %s %s." % [nick,
					"enviado" if bool(r.get("ok", false))
					else "falhou (%s)" % String(r.get("erro", "?"))]))
		"party":
			online.party_convidar(str(id), func(r: Dictionary) -> void:
				_log("Online: convite de party pra %s %s." % [nick,
					"enviado" if bool(r.get("ok", false))
					else "falhou (%s)" % String(r.get("erro", "?"))]))
		"troca":
			painel_valores["troca_destino"] = nick
			perfil_overlay.visible = false
			_abrir_painel_online("troca")
		"atacar":
			alvo_remoto = perfil_atual.duplicate(true)
			perfil_overlay.visible = false
			acao_cd = 0.0
			_attack()
		"bloquear":
			online.bloquear(id, func(r: Dictionary) -> void:
				if bool(r.get("ok", false)):
					online.jogadores_remotos = online.jogadores_remotos.filter(
						func(jr: Dictionary) -> bool:
							return str(jr["id"]) != str(id))
					if str(alvo_remoto.get("id", "")) == str(id):
						alvo_remoto = {}
					perfil_overlay.visible = false
					_log("Online: %s bloqueado." % nick)
				else:
					_log("Online: bloquear falhou (%s)."
						% String(r.get("erro", "?"))))

func _perfil_reportar(motivo: String) -> void:
	var nick := String(perfil_atual.get("nick", "?"))
	online.reportar(perfil_atual.get("id", ""), motivo,
		func(r: Dictionary) -> void:
			_log("Online: report de %s (%s) %s." % [nick, motivo,
				"enviado" if bool(r.get("ok", false))
				else "falhou (%s)" % String(r.get("erro", "?"))]))

# ---------- v20 MUNDO LAN: nome/ID, amigo entra pelo Wi-Fi ----------
func _iniciar_lan() -> void:
	lan = LanScript.new()
	lan.name = "Lan"
	add_child(lan)
	lan_modo_sel = String(cfg.get("lan_modo", "pve"))
	lan.provedor_estado = func() -> Dictionary:
		var roupa: Dictionary = {}
		if online and not online.personagem.is_empty():
			roupa = online.personagem.get("roupa", {})
		return {"id": _lan_meu_id(), "nick": nick_jogador,
			"classe": sis.vocacao, "nivel": int(sis.jogador["nivel"]),
			"x": p_pos.x, "y": p_pos.y, "z": andar,
			"hp": int(sis.jogador["hp"]), "hp_max": int(sis.jogador["hp_max"]),
			"roupa": roupa}
	lan.chat_novo.connect(func(mensagens: Array) -> void:
		for msg in mensagens:
			_log("[LAN] %s: %s" % [String(msg.get("nick", "?")),
				String(msg.get("texto", ""))]))
	lan.dano_pvp.connect(func(dano: int, de_nick: String) -> void:
		var eventos: Array = []
		var aplicado: int = sis._ferir_jogador(dano, de_nick, "fisico", eventos)
		_processar_eventos(eventos)
		_log("PvP LAN: %s te acertou (%d de dano)." % [de_nick, aplicado])
		_refresh_hud(true))
	lan.entrou_mundo.connect(func(info: Dictionary) -> void:
		_log("LAN: mundo %s (%s) %s · %d jogador(es).%s" % [
			String(info.get("nome", "?")), String(info.get("id", "?")),
			String(info.get("modo", "")).to_upper(),
			int(info.get("jogadores", 1)),
			" Passe o ID pro amigo entrar." if lan.sou_anfitriao else ""])
		_atualizar_lan_ui())
	lan.erro_lan.connect(func(msg: String) -> void:
		_log("LAN: " + msg)
		if lan_status:
			lan_status.text = msg
		_atualizar_lan_ui())
	lan.estado_mudou.connect(_atualizar_lan_ui)

func _lan_meu_id() -> String:
	# ID estavel deste aparelho/personagem no mundo LAN (save)
	if String(cfg.get("lan_id", "")) == "":
		cfg["lan_id"] = "jogador-" + LanScript.gerar_id_mundo(
			RandomNumberGenerator.new()).trim_prefix("H4-").to_lower()
	return String(cfg["lan_id"])

func _build_lan(layer: CanvasLayer) -> void:
	lan_overlay = _overlay_base(layer)
	lan_overlay.name = "LanOverlay"
	lan_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var p := _painel_overlay(lan_overlay, 920, 660)
	_label(p, "MUNDO LAN — criar ou entrar pelo Wi-Fi", Vector2(24, 14), 27,
		Color(0.65, 1.0, 0.75))
	lan_info = _label(p, "", Vector2(24, 52), 17, Color(0.94, 0.92, 0.82))
	lan_info.size = Vector2(872, 52)
	lan_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# criar mundo: nome + modo -> ID unico gerado
	_label(p, "CRIAR MUNDO (voce vira o anfitriao):", Vector2(24, 108), 17,
		Color(1, 0.88, 0.55))
	lan_campos["nome"] = _campo(p, Vector2(24, 138), Vector2(430, 50),
		"Nome do mundo (ex.: Mundo do Felipe)")
	lan_campos["btn_modo"] = _botao_overlay(p, "Modo: PvE",
		Vector2(466, 138), Vector2(190, 50), func() -> void:
			lan_modo_sel = "pvp" if lan_modo_sel == "pve" else "pve"
			_atualizar_lan_ui())
	_botao_overlay(p, "Criar mundo LAN", Vector2(668, 138),
		Vector2(228, 50), func() -> void: _criar_mundo_lan())
	# entrar: lista descoberta + ID/IP manual
	_label(p, "ENTRAR NO MUNDO DO AMIGO (mesmo Wi-Fi):", Vector2(24, 202), 17,
		Color(1, 0.88, 0.55))
	lan_campos["id"] = _campo(p, Vector2(24, 232), Vector2(260, 50),
		"ID do mundo (H4-XXXXXX)")
	lan_campos["ip"] = _campo(p, Vector2(296, 232), Vector2(300, 50),
		"IP do anfitriao (se nao aparecer na lista)")
	_botao_overlay(p, "Entrar pelo ID/IP", Vector2(608, 232),
		Vector2(288, 50), func() -> void: _entrar_mundo_lan_manual())
	_label(p, "Mundos encontrados na rede (toque pra entrar):",
		Vector2(24, 294), 16, Color(0.85, 0.92, 0.85))
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(20, 324)
	scroll.size = Vector2(880, 196)
	p.add_child(scroll)
	lan_lista = VBoxContainer.new()
	lan_lista.add_theme_constant_override("separation", 8)
	lan_lista.custom_minimum_size = Vector2(864, 0)
	scroll.add_child(lan_lista)
	lan_status = _label(p, "", Vector2(24, 530), 16, Color(1, 0.88, 0.6))
	lan_status.size = Vector2(620, 64)
	lan_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_botao_overlay(p, "Fechar mundo / sair", Vector2(24, 596),
		Vector2(300, 50), func() -> void: _sair_lan())
	_botao_overlay(p, "Jogar (fechar)", Vector2(596, 596),
		Vector2(300, 50), func() -> void:
			lan_overlay.visible = false
			online_overlay.visible = false
			if sis.vocacao == "":
				_abrir_vocacao())

func _abrir_lan() -> void:
	(lan_campos["nome"] as LineEdit).text = String(cfg.get("lan_mundo_nome", ""))
	lan.procurar_mundos()
	lan_overlay.visible = true
	_atualizar_lan_ui()

func _atualizar_lan_ui() -> void:
	if not lan_overlay or not lan_info:
		return
	if lan_campos.has("btn_modo"):
		(lan_campos["btn_modo"] as Button).text = \
			"Modo: " + lan_modo_sel.to_upper()
	if lan.ativo:
		lan_info.text = "Mundo: %s  ·  ID: %s  ·  %s  ·  %d jogador(es)%s%s" % [
			lan.mundo_nome, lan.mundo_id, lan.mundo_modo.to_upper(),
			lan.total_jogadores(),
			"\nVoce e o anfitriao. Amigo entra pelo mesmo Wi-Fi com o ID %s%s." % [
				lan.mundo_id,
				" (IP " + lan.anfitriao_ip + ")" if lan.anfitriao_ip != "" else ""]
				if lan.sou_anfitriao else
			"\nAnfitriao: %s (%s). Chat e jogadores sincronizados." % [
				lan.anfitriao_nick, lan.anfitriao_ip],
			""]
	elif not lan._conectando.is_empty():
		lan_info.text = "Conectando no mundo %s (%s)..." % [
			String(lan._conectando.get("mundo_id", "")),
			String(lan._conectando.get("ip", ""))]
	else:
		var ips := LanScript.ips_locais()
		lan_info.text = "Sem mundo LAN ativo. Crie um (nome + modo, o ID e gerado) ou entre no do amigo.%s" % (
			"\nSeu IP nesta rede: " + ", ".join(ips) if not ips.is_empty() else "")
	if btn_lan_hud:
		btn_lan_hud.text = "LAN: %s %s (%d)" % [lan.mundo_nome, lan.mundo_id,
			lan.total_jogadores()] if lan.ativo else "Mundo LAN: criar / entrar"
	# lista de mundos descobertos
	if lan_lista and lan_overlay.visible:
		for filho in lan_lista.get_children():
			filho.queue_free()
		if lan.descobertos.is_empty():
			var vazio := Label.new()
			vazio.text = "Procurando mundos no Wi-Fi... (amigo precisa criar o mundo e estar no mesmo Wi-Fi/hotspot)"
			vazio.add_theme_font_size_override("font_size", 16)
			lan_lista.add_child(vazio)
		for m in lan.descobertos:
			var mundo: Dictionary = m
			var b := Button.new()
			b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size = Vector2(864, 56)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.add_theme_font_size_override("font_size", 18)
			b.add_theme_stylebox_override("normal",
				_estilo(Color(0.10, 0.18, 0.12, 0.98), Color(0.45, 1.0, 0.65), 8))
			b.add_theme_stylebox_override("pressed",
				_estilo(Color(0.18, 0.34, 0.22, 0.98), Color(0.7, 1.0, 0.8), 8))
			b.text = "  %s  ·  ID %s  ·  %s  ·  anfitriao %s  ·  %d jogador(es)  ·  %s" % [
				String(mundo["nome"]), String(mundo["id"]),
				String(mundo["modo"]).to_upper(), String(mundo["anfitriao"]),
				int(mundo["jogadores"]), String(mundo["ip"])]
			b.pressed.connect(func() -> void:
				_entrar_mundo_lan(String(mundo["ip"]), String(mundo["id"])))
			lan_lista.add_child(b)

func _criar_mundo_lan() -> void:
	var nome := (lan_campos["nome"] as LineEdit).text
	var r: Dictionary = lan.criar_mundo(nome, lan_modo_sel)
	if bool(r.get("ok", false)):
		cfg["lan_mundo_nome"] = lan.mundo_nome
		cfg["lan_modo"] = lan.mundo_modo
		_lan_meu_id()
		_save()
		lan_status.text = "Mundo criado! ID %s — passe pro amigo entrar pelo mesmo Wi-Fi." % lan.mundo_id
	else:
		lan_status.text = String(r.get("erro", "Nao deu pra criar."))
	_atualizar_lan_ui()

func _entrar_mundo_lan(ip: String, id_mundo: String) -> void:
	lan_status.text = "Entrando no mundo %s..." % id_mundo
	var r: Dictionary = lan.entrar_mundo(ip, id_mundo)
	if not bool(r.get("ok", false)):
		lan_status.text = String(r.get("erro", "Nao deu pra entrar."))
	_atualizar_lan_ui()

func _entrar_mundo_lan_manual() -> void:
	var id_mundo := (lan_campos["id"] as LineEdit).text
	var ip := (lan_campos["ip"] as LineEdit).text.strip_edges()
	if ip == "":
		# so o ID: procura na lista descoberta
		var alvo := LanScript.normalizar_id_mundo(id_mundo)
		for m in lan.descobertos:
			if String(m["id"]) == alvo:
				ip = String(m["ip"])
				break
		if ip == "":
			lan_status.text = "Mundo %s nao apareceu na rede ainda. Espere uns segundos no mesmo Wi-Fi ou digite o IP do anfitriao." % alvo
			return
	_entrar_mundo_lan(ip, id_mundo)

func _sair_lan() -> void:
	lan.sair()
	alvo_remoto = {}
	lan_status.text = "Saiu do mundo LAN. Save offline intacto."
	_log("LAN: saiu do mundo.")
	_atualizar_lan_ui()
