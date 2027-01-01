extends Node3D
## H4 Miragem — Godot 4.3 nativo (GDScript, sem HTML/WebView).
## MMORPG original refeito por H4YZ1N (@xzfelipezs). Nao e o Mirage Realms.
## Texturas PBR 4K Poly Haven CC0 em assets/texturas-4k/<set>/ (baixadas no CI,
## ver tools/download_assets.py). Mapa original 2048x2048 x 16 andares
## (mapa2048.gd, chunks 128x128 com streaming 3x3) + sistemas refeitos
## (sistemas2048.gd: loot/mochila/trade/quests/skills). 100% offline.

const Mapa2048Script := preload("res://mapa2048.gd")
const Sistemas2048Script := preload("res://sistemas2048.gd")
const WORLD := Vector2(2048.0, 2048.0)
const CAPITAL := Vector2(1024.0, 1024.0)
const SAVE_PATH := "user://h4miragem_godot_save.json"
# slug -> nome da regiao (ordem do assets_manifest.json)
const REGIONS := [
	["cobblestone_square", "Cidade Central"], ["medieval_blocks_06", "Bairro das Casas"],
	["castle_brick_01", "Castelo"], ["forest_ground_04", "Floresta Antiga"],
	["forest_floor", "Floresta Profunda"], ["mossy_cobblestone", "Pantano Verde"],
	["stone_tiles", "Templo"], ["rocky_trail", "Montanhas"], ["stony_dirt_path", "Estradas"],
	["dirt_floor", "Vilas"], ["gravel_floor_04", "Pedreira"], ["dry_ground_rocks", "Deserto Dourado"],
	["red_laterite_soil_stones", "Terras Vermelhas"], ["cracked_red_ground", "Vulcao da Miragem"],
	["rock_wall_05", "Caverna"], ["stone_wall", "Muralhas"], ["medieval_wood", "Interiores"],
	["wood_planks_dirt", "Porto da Nevoa"], ["burned_ground_01", "Ruinas"],
	["coral_ground_02", "Praia"], ["coast_land_rocks_01", "Costa"], ["mossy_sandstone", "Masmorra"],
	["sandstone_cracks", "Deserto Profundo"], ["red_slate_roof_tiles_01", "Telhados"],
]
const ENEMY_TYPES := [
	["Slime", Color(0.35, 0.9, 0.4), 40, 6, 12], ["Esqueleto", Color(0.9, 0.9, 0.85), 70, 10, 22],
	["Orc", Color(0.3, 0.55, 0.25), 110, 14, 34], ["Aranha", Color(0.25, 0.15, 0.35), 60, 12, 26],
	["Lobo", Color(0.55, 0.55, 0.6), 80, 13, 30], ["Fantasma", Color(0.75, 0.85, 1.0), 90, 16, 44],
	["Escorpiao", Color(0.85, 0.6, 0.2), 95, 15, 40], ["Dragao da Miragem", Color(0.85, 0.2, 0.15), 900, 30, 500],
]

var player: Node3D
var sword: MeshInstance3D
var camera: Camera3D
var ground_mat := StandardMaterial3D.new()
var tex_cache := {}
var cur_region := -1
var houses: Array[Vector3] = []
var enemies: Array = []
var npcs: Array = []
var rng := RandomNumberGenerator.new()

var mapa: RefCounted
var sis: RefCounted
var andar := 7
var props: Node3D
var streaming_root: Node3D
var chunk_meshes := {}
var cur_chunk_key := ""
var cur_bioma := -1
var portal_armado := true
var p_pos := Vector3(1024, 0, 1040)
var hp := 168.0; var hp_max := 168.0; var mp := 50.0; var mp_max := 50.0
var level := 2; var xp := 0; var gold := 628; var potions := 4; var kills := 0
var facing := Vector3.FORWARD
var atk_cd := 0.0; var skill_cd := [0.0, 0.0, 0.0]; var hurt_cd := 0.0
var joy := Vector2.ZERO; var joy_id := -1; var joy_origin := Vector2.ZERO
var chat_log: Array[String] = ["H4: H4 Miragem Godot - mapa 2048x2048, 16 andares.",
	"H4: Capital Miragem - fale com a Ancia Luma (E), cace fora da praca."]
var hud: Control
var lbl_hp: Label; var lbl_mp: Label; var lbl_top: Label; var lbl_mission: Label
var lbl_chat: Label; var lbl_inv: Label; var bar_hp: ColorRect; var bar_mp: ColorRect
var minimap: Control
var pronto := false
var loading_layer: CanvasLayer

func _ready() -> void:
	rng.seed = 1337
	mapa = Mapa2048Script.new()
	mapa.carregar()
	sis = Sistemas2048Script.new()
	_load_save()
	_show_loading()
	# 1o frame imediato: sai do splash e mostra tela H4 enquanto monta o mundo
	await get_tree().process_frame
	await get_tree().process_frame
	_build_world()
	_build_hud()
	_atualizar_bioma(true)
	pronto = true
	if loading_layer:
		loading_layer.queue_free()
	_log("Bem-vindo a Capital Miragem, H4YZ1N. Mapa 2048, andar %d." % andar)

func _show_loading() -> void:
	loading_layer = CanvasLayer.new(); loading_layer.layer = 20; add_child(loading_layer)
	var bg := ColorRect.new(); bg.color = Color(0.05, 0.04, 0.09)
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

# ---------- assets ----------
func _tex(slug: String, mapa: String) -> Texture2D:
	var key := slug + "/" + mapa
	if tex_cache.has(key):
		return tex_cache[key]
	var rel := "assets/texturas-4k/%s/%s_%s_4k.pbr" % [slug, slug, mapa]
	var bytes := FileAccess.get_file_as_bytes("res://" + rel)
	if bytes.is_empty():  # IPA: assets soltos dentro do .app (fora do .pck)
		bytes = FileAccess.get_file_as_bytes(OS.get_executable_path().get_base_dir() + "/" + rel)
	var img := Image.new()
	if bytes.is_empty() or img.load_jpg_from_buffer(bytes) != OK:
		return null
	if img == null:
		return null
	img.resize(512, 512, Image.INTERPOLATE_BILINEAR)
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	if tex_cache.size() > 24:
		tex_cache.clear()
	tex_cache[key] = t
	return t

func _mat(slug: String, tint := Color.WHITE, uv := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _tex(slug, "diff")
	m.albedo_color = tint
	m.roughness = 0.92
	m.uv1_scale = Vector3(uv, uv, uv)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func _atualizar_bioma(force := false) -> void:
	if not mapa or not mapa.carregado():
		return
	var b: int = mapa.bioma_em(int(p_pos.x), int(p_pos.z), andar)
	if b == cur_bioma and not force:
		return
	cur_bioma = b
	var cidade: String = mapa.cidade_mais_perto(int(p_pos.x), int(p_pos.z)) if andar == 7 else ""
	_log("Regiao: %s%s (andar %d)" % [Mapa2048Script.BIOMA_NOME[b],
		" - " + cidade if cidade != "" else "", andar])

# ---------- streaming do mapa 2048 (chunks 128, malha 3x3) ----------
func _atualizar_streaming(force := false) -> void:
	if not mapa or not mapa.carregado() or not streaming_root:
		return
	var pcx := clampi(int(p_pos.x) / 128, 0, 15)
	var pcy := clampi(int(p_pos.z) / 128, 0, 15)
	var key := "%d_%d_%d" % [andar, pcx, pcy]
	if key == cur_chunk_key and not force:
		return
	cur_chunk_key = key
	var quer := {}
	for cy in range(pcy - 1, pcy + 2):
		for cx in range(pcx - 1, pcx + 2):
			if cx < 0 or cy < 0 or cx > 15 or cy > 15:
				continue
			var id := "%d_%d_%d" % [andar, cx, cy]
			quer[id] = true
			if not chunk_meshes.has(id):
				chunk_meshes[id] = _construir_chunk(cx, cy, andar)
	for id in chunk_meshes.keys():
		if not quer.has(id):
			(chunk_meshes[id] as Node).queue_free()
			chunk_meshes.erase(id)

func _construir_chunk(cx: int, cy: int, z: int) -> MeshInstance3D:
	const PASSO := 4  # agrega 4x4 tiles por quad (32x32 quads/chunk)
	var verts := PackedVector3Array()
	var cores := PackedColorArray()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	for ty in 32:
		for tx in 32:
			var wx := cx * 128 + tx * PASSO
			var wy := cy * 128 + ty * PASSO
			var b: int = mapa.bioma_em(wx, wy, z)
			if b == 0 and z != 7:
				continue  # vazio fora da superficie
			var h := -0.05 + (0.35 if b == 6 or b == 12 else 0.0)
			var vi := verts.size()
			verts.append(Vector3(wx, h, wy))
			verts.append(Vector3(wx + PASSO, h, wy))
			verts.append(Vector3(wx, h, wy + PASSO))
			verts.append(Vector3(wx + PASSO, h, wy + PASSO))
			var c: Color = Mapa2048Script.BIOMA_COR[b] if b < Mapa2048Script.BIOMA_COR.size() else Color.MAGENTA
			for i in 4:
				cores.append(c)
			uvs.append(Vector2(0, 0)); uvs.append(Vector2(1, 0))
			uvs.append(Vector2(0, 1)); uvs.append(Vector2(1, 1))
			idx.append_array([vi, vi + 2, vi + 1, vi + 1, vi + 2, vi + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = cores
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _tex("forest_floor", "diff")
	mat.roughness = 0.95
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mi.material_override = mat
	streaming_root.add_child(mi)
	return mi

# ---------- mundo ----------
func _box(parent: Node, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = size; bm.material = mat
	mi.mesh = bm; mi.position = pos
	parent.add_child(mi)
	return mi

func _char(parent: Node, pos: Vector3, cor: Color, nome: String, escala := 1.0) -> Node3D:
	var root := Node3D.new(); root.position = pos; root.scale = Vector3.ONE * escala
	parent.add_child(root)
	var corpo := MeshInstance3D.new()
	var cap := CapsuleMesh.new(); cap.radius = 0.32; cap.height = 1.15
	var cm := StandardMaterial3D.new(); cm.albedo_color = cor; cm.roughness = 0.7
	cap.material = cm; corpo.mesh = cap; corpo.position.y = 0.85; root.add_child(corpo)
	var cabeca := MeshInstance3D.new()
	var sph := SphereMesh.new(); sph.radius = 0.27; sph.height = 0.54
	var hm := StandardMaterial3D.new(); hm.albedo_color = Color(0.92, 0.76, 0.62)
	sph.material = hm; cabeca.mesh = sph; cabeca.position.y = 1.62; root.add_child(cabeca)
	var cabelo := MeshInstance3D.new()
	var hs := SphereMesh.new(); hs.radius = 0.29; hs.height = 0.4
	hs.material = _solid(cor.darkened(0.45)); cabelo.mesh = hs
	cabelo.position.y = 1.78; root.add_child(cabelo)
	for lado in [-1.0, 1.0]:
		var braco := MeshInstance3D.new()
		var bc := CapsuleMesh.new(); bc.radius = 0.11; bc.height = 0.72
		bc.material = cm; braco.mesh = bc
		braco.position = Vector3(0.42 * lado, 0.95, 0)
		braco.rotation_degrees.z = 18.0 * lado; root.add_child(braco)
	var sombra := MeshInstance3D.new()
	var disc := CylinderMesh.new(); disc.top_radius = 0.45; disc.bottom_radius = 0.45; disc.height = 0.02
	var sm := StandardMaterial3D.new(); sm.albedo_color = Color(0, 0, 0, 0.35)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	disc.material = sm; sombra.mesh = disc; sombra.position.y = 0.03; root.add_child(sombra)
	if nome != "":
		var lb := Label3D.new(); lb.text = nome; lb.font_size = 64; lb.pixel_size = 0.006
		lb.position.y = 2.15; lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.modulate = Color(0.5, 1.0, 0.5) if nome == "H4YZ1N" else Color(1.0, 0.85, 0.4)
		lb.outline_size = 10
		root.add_child(lb)
	return root

func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.45, 0.65, 0.9)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.8, 0.9); e.ambient_light_energy = 0.5
	e.fog_enabled = true; e.fog_light_color = Color(0.6, 0.72, 0.88)
	e.fog_density = 0.004
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.adjustment_enabled = true
	e.adjustment_brightness = 1.02
	e.adjustment_contrast = 1.08
	e.adjustment_saturation = 1.18
	e.glow_enabled = true
	e.glow_intensity = 0.35
	env.environment = e; add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -35, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)
	camera = Camera3D.new(); camera.fov = 55.0; camera.far = 600.0; add_child(camera)

	streaming_root = Node3D.new(); add_child(streaming_root)
	props = Node3D.new(); add_child(props)  # cidade/NPCs da superficie

	var wall_mat := _mat("medieval_blocks_06", Color(1.05, 0.94, 0.8), 2.0)
	var wood_mat := _mat("medieval_wood", Color(0.9, 0.75, 0.6), 2.0)
	var roof_mat := _mat("red_slate_roof_tiles_01", Color(1.15, 0.62, 0.5), 3.0)
	var stone_mat := _mat("stone_wall", Color.WHITE, 2.0)
	# casas da cidade (anel ao redor da praca, porta p/ praca)
	for i in 46:
		var ang := TAU * float(i) / 46.0
		var raio := 16.0 + float(i % 3) * 7.0
		var hx := CAPITAL.x + cos(ang) * raio * 1.25
		var hz := CAPITAL.y + sin(ang) * raio
		var h := Node3D.new(); h.position = Vector3(hx, 0, hz)
		h.rotation.y = -ang + PI / 2.0; props.add_child(h)
		_box(h, Vector3(0, 1.6, 0), Vector3(4.4, 3.2, 3.6), wall_mat)
		var roof := MeshInstance3D.new()
		var prism := PrismMesh.new(); prism.size = Vector3(5.0, 1.9, 4.2); prism.material = roof_mat
		roof.mesh = prism; roof.position.y = 4.15; h.add_child(roof)
		_box(h, Vector3(0, 1.05, 1.85), Vector3(0.95, 2.1, 0.12), wood_mat)  # porta
		_box(h, Vector3(-1.35, 1.9, 1.85), Vector3(0.8, 0.9, 0.1), _glow_mat())
		_box(h, Vector3(1.35, 1.9, 1.85), Vector3(0.8, 0.9, 0.1), _glow_mat())
		_box(h, Vector3(0, 0.35, 0), Vector3(4.7, 0.7, 3.9), stone_mat)  # base de pedra
		_box(h, Vector3(-2.05, 1.6, 1.82), Vector3(0.28, 3.2, 0.14), wood_mat)  # vigas
		_box(h, Vector3(2.05, 1.6, 1.82), Vector3(0.28, 3.2, 0.14), wood_mat)
		_box(h, Vector3(0, 3.05, 1.82), Vector3(4.4, 0.28, 0.14), wood_mat)
		_box(h, Vector3(1.4, 4.9, -0.6), Vector3(0.55, 1.3, 0.55), stone_mat)  # chamine
		houses.append(Vector3(hx, 0, hz))
	# fonte central + postes + estandartes
	var fonte := MeshInstance3D.new()
	var fc := CylinderMesh.new(); fc.top_radius = 2.4; fc.bottom_radius = 2.7; fc.height = 0.8
	fc.material = stone_mat; fonte.mesh = fc; fonte.position = Vector3(CAPITAL.x, 0.4, CAPITAL.y); props.add_child(fonte)
	var agua := MeshInstance3D.new()
	var ac := CylinderMesh.new(); ac.top_radius = 2.1; ac.bottom_radius = 2.1; ac.height = 0.25
	var am := StandardMaterial3D.new(); am.albedo_color = Color(0.15, 0.5, 1.0, 0.85)
	am.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; am.metallic = 0.4; am.roughness = 0.15
	ac.material = am; agua.mesh = ac; agua.position = Vector3(CAPITAL.x, 0.85, CAPITAL.y); props.add_child(agua)
	var praca := MeshInstance3D.new()
	var pc := CylinderMesh.new(); pc.top_radius = 13.0; pc.bottom_radius = 13.0; pc.height = 0.12
	pc.material = stone_mat; praca.mesh = pc; praca.position = Vector3(CAPITAL.x, 0.06, CAPITAL.y); props.add_child(praca)
	for lado in [-1.0, 1.0]:
		_box(props, Vector3(CAPITAL.x + 22.0 * lado, 0.05, CAPITAL.y), Vector3(20, 0.1, 4.5), stone_mat)
		_box(props, Vector3(CAPITAL.x, 0.05, CAPITAL.y + 20.0 * lado), Vector3(4.5, 0.1, 18), stone_mat)
	for i in 8:
		var ang2 := TAU * float(i) / 8.0 + 0.4
		var bx := CAPITAL.x + cos(ang2) * 6.5; var bz := CAPITAL.y + sin(ang2) * 6.5
		_box(props, Vector3(bx, 0.45, bz), Vector3(1.8, 0.18, 0.55), wood_mat)  # banco
		_box(props, Vector3(bx, 0.35, bz + 0.8), Vector3(1.5, 0.5, 0.5), wood_mat)  # floreira
		for j in 4:
			var flor := MeshInstance3D.new()
			var fs := SphereMesh.new(); fs.radius = 0.17; fs.height = 0.34
			fs.material = _solid([Color(0.95, 0.3, 0.4), Color(1, 0.75, 0.25),
				Color(0.85, 0.4, 0.9), Color(1, 1, 1)][j])
			flor.mesh = fs
			flor.position = Vector3(bx - 0.55 + j * 0.37, 0.72, bz + 0.8); props.add_child(flor)
	for i in 6:
		var ang3 := TAU * float(i) / 6.0
		var ex := CAPITAL.x + cos(ang3) * 11.0; var ez := CAPITAL.y + sin(ang3) * 11.0
		_box(props, Vector3(ex, 2.2, ez), Vector3(0.14, 4.4, 0.14), wood_mat)
		_box(props, Vector3(ex, 3.4, ez), Vector3(1.1, 1.7, 0.08), _solid(Color(0.12, 0.25, 0.75)))
		_box(props, Vector3(ex, 3.4, ez + 0.06), Vector3(0.22, 1.1, 0.04), _glow_mat())
	for i in 10:
		var ang := TAU * float(i) / 10.0
		var px := CAPITAL.x + cos(ang) * 9.0; var pz := CAPITAL.y + sin(ang) * 9.0
		_box(props, Vector3(px, 1.5, pz), Vector3(0.16, 3.0, 0.16), wood_mat)
		_box(props, Vector3(px, 3.15, pz), Vector3(0.42, 0.5, 0.42), _glow_mat())
	# arvores / rochas espalhadas (deterministico)
	var trunk := StandardMaterial3D.new(); trunk.albedo_color = Color(0.35, 0.22, 0.12)
	for i in 260:
		var x := CAPITAL.x + rng.randf_range(-320.0, 320.0)
		var z := CAPITAL.y + rng.randf_range(-320.0, 320.0)
		if Vector2(x - CAPITAL.x, z - CAPITAL.y).length() < 34.0:
			continue
		if mapa.carregado() and not mapa.andavel(int(x), int(z), 7):
			continue
		var t := Node3D.new(); t.position = Vector3(x, 0, z); props.add_child(t)
		_box(t, Vector3(0, 0.9, 0), Vector3(0.35, 1.8, 0.35), trunk)
		for j in 3:
			var copa := MeshInstance3D.new()
			var s := SphereMesh.new(); s.radius = 1.25 - j * 0.28; s.height = s.radius * 2.0
			var gm := StandardMaterial3D.new()
			gm.albedo_color = Color(0.85, 0.45, 0.12) if i % 7 == 0 else Color(0.1 + j * 0.04, 0.42 + j * 0.08, 0.14)
			s.material = gm; copa.mesh = s; copa.position = Vector3(0, 2.3 + j * 0.85, 0)
			t.add_child(copa)
	# NPCs
	var npc_defs := [["Ancia Luma", Color(0.6, 0.4, 0.9), Vector3(1021, 0, 1019)],
		["Banco", Color(0.2, 0.35, 0.9), Vector3(1018, 0, 1017)],
		["Comerciante", Color(0.9, 0.65, 0.25), Vector3(1030, 0, 1017)],
		["Ferreiro", Color(0.5, 0.3, 0.2), Vector3(1032, 0, 1030)],
		["Guarda", Color(0.35, 0.4, 0.5), Vector3(1016, 0, 1030)]]
	for d in npc_defs:
		var n := _char(props, d[2], d[1], d[0])
		npcs.append({"node": n, "nome": d[0], "pos": d[2]})
	# inimigos
	for i in 90:
		var tipo: int = i % 7
		var cidade: Array = Mapa2048Script.CIDADES[i % 7]
		var ang := rng.randf_range(0.0, TAU)
		var dist := rng.randf_range(70.0, 220.0)
		var x := clampf(float(cidade[1]) + cos(ang) * dist, 8.0, 2040.0)
		var z := clampf(float(cidade[2]) + sin(ang) * dist, 8.0, 2040.0)
		if mapa.carregado() and not mapa.andavel(int(x), int(z), 7):
			x = float(cidade[1]) + 60.0; z = float(cidade[2]) + 60.0
		_spawn_enemy(tipo, Vector3(x, 0, z))
	_spawn_enemy(7, Vector3(1580, 0, 1210))  # dragao nas Terras Vulcanicas
	player = _char(self, p_pos, Color(0.15, 0.45, 0.95), "H4YZ1N")
	sword = _box(player, Vector3(0.55, 1.0, 0.25), Vector3(0.09, 1.05, 0.16),
		_solid(Color(0.85, 0.88, 0.95)))
	sword.rotation_degrees = Vector3(35, 0, -25)
	props.visible = andar == 7
	_atualizar_streaming(true)

func _solid(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = 0.6; return m

func _glow_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.8, 0.35)
	m.emission_enabled = true; m.emission = Color(1.0, 0.72, 0.25); m.emission_energy_multiplier = 1.6
	return m

func _spawn_enemy(tipo: int, pos: Vector3) -> void:
	var d: Array = ENEMY_TYPES[tipo]
	var escala := 2.6 if tipo == 7 else 1.0
	var node := _char(self, pos, d[1], String(d[0]), escala)
	enemies.append({"node": node, "tipo": tipo, "hp": float(d[2]), "hp_max": float(d[2]),
		"dmg": float(d[3]), "xp": int(d[4]), "home": pos, "cd": 0.0, "alive": true, "respawn": 0.0})

# ---------- HUD (layout da referencia) ----------
func _panel(parent: Control, rect: Rect2) -> Panel:
	var p := Panel.new(); p.position = rect.position; p.size = rect.size
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.06, 0.04, 0.82)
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
	var layer := CanvasLayer.new(); add_child(layer)
	hud = Control.new(); hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	# topo esquerdo: retrato + nivel + barras (compacto, safe-area)
	var st := _panel(hud, Rect2(0, 0, 10, 10))
	_anchor(st, 0, 0, 0, 0, 14, 10, 314, 88)
	_label(st, "Lv. %d  H4YZ1N" % level, Vector2(72, 6), 19, Color(1, 0.9, 0.6))
	var retrato := ColorRect.new(); retrato.position = Vector2(10, 12)
	retrato.size = Vector2(48, 48); retrato.color = Color(0.15, 0.45, 0.95); st.add_child(retrato)
	_label(st, "H4", Vector2(21, 24), 20, Color.WHITE)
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
	lbl_top = _label(hud, "", Vector2(0, 8), 15, Color(0.8, 1.0, 0.8))
	_anchor(lbl_top, 0.5, 0, 0.5, 0, -170, 8, 170, 30)
	lbl_top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# missoes
	var ms := _panel(hud, Rect2(0, 0, 10, 10))
	_anchor(ms, 0, 0, 0, 0, 14, 96, 264, 224)
	_label(ms, "Missoes", Vector2(12, 8), 17, Color(1, 0.85, 0.5))
	lbl_mission = _label(ms, "", Vector2(12, 34), 14)
	# minimapa + inventario ancorados na direita (nao flutuam no meio)
	var mm := _panel(hud, Rect2(0, 0, 10, 10))
	_anchor(mm, 1, 0, 1, 0, -234, 10, -14, 128)
	_label(mm, "Mapa 2048 · 16 andares", Vector2(28, 4), 15, Color(1, 0.9, 0.6))
	minimap = Control.new(); minimap.position = Vector2(10, 28); minimap.size = Vector2(200, 82)
	minimap.draw.connect(_draw_minimap); mm.add_child(minimap)
	var inv := _panel(hud, Rect2(0, 0, 10, 10))
	_anchor(inv, 1, 0, 1, 0, -234, 136, -14, 284)
	_label(inv, "Inventario", Vector2(70, 6), 16, Color(1, 0.85, 0.5))
	lbl_inv = _label(inv, "", Vector2(14, 34), 15)
	# chat baixo centro, menor
	var ch := _panel(hud, Rect2(0, 0, 10, 10))
	_anchor(ch, 0.5, 1, 0.5, 1, -230, -126, 230, -10)
	_label(ch, "Padrao   Global   Comercio   Guild   Party", Vector2(14, 6), 14, Color(0.9, 0.85, 0.7))
	lbl_chat = _label(ch, "", Vector2(14, 28), 13)
	lbl_chat.size = Vector2(432, 58); lbl_chat.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label(ch, "Digite sua mensagem...", Vector2(14, 86), 13, Color(0.7, 0.7, 0.7))
	# joystick + botoes ancorados nos cantos
	_round(hud, "▲▼◀▶", 0, 1, 40, -172, 160, -52, 120, Color(0.1, 0.1, 0.12, 0.45), 20)
	_round(hud, "⚔", 1, 1, -108, -116, -24, -32, 84, Color(0.35, 0.22, 0.08, 0.85), 44)
	_round(hud, "Fogo", 1, 1, -178, -154, -122, -98, 56, Color(0.75, 0.25, 0.08, 0.85), 15)
	_round(hud, "❄", 1, 1, -106, -182, -50, -126, 56, Color(0.15, 0.4, 0.85, 0.85), 30)
	_round(hud, "✚", 1, 1, -198, -98, -148, -48, 50, Color(0.7, 0.15, 0.2, 0.85), 28)
	_refresh_hud()

func _round(parent: Control, texto: String, ax: float, ay: float,
		ol: float, ot: float, orr: float, ob: float, raio: int, cor: Color, fonte: int) -> void:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = cor
	sb.border_color = Color(0.9, 0.75, 0.45, 0.9); sb.set_border_width_all(2)
	sb.set_corner_radius_all(raio)
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	_anchor(p, ax, ay, ax, ay, ol, ot, orr, ob)
	var l := _label(p, texto, Vector2.ZERO, fonte, Color.WHITE)
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

func _draw_minimap() -> void:
	var w := minimap.size.x; var h := minimap.size.y
	minimap.draw_rect(Rect2(0, 0, w, h), Color(0.08, 0.22, 0.42))
	minimap.draw_circle(Vector2(w / 2.0, h / 2.0), h * 0.46, Color(0.25, 0.55, 0.3))
	for c in Mapa2048Script.CIDADES:
		minimap.draw_circle(Vector2(float(c[1]) / WORLD.x * w, float(c[2]) / WORLD.y * h),
			3.0, Color(1.0, 0.82, 0.3))
	minimap.draw_circle(Vector2(p_pos.x / WORLD.x * w, p_pos.z / WORLD.y * h),
		4.0, Color(1, 0.25, 0.2))

func _log(msg: String) -> void:
	chat_log.append(msg)
	while chat_log.size() > 3:
		chat_log.remove_at(0)
	if lbl_chat:
		lbl_chat.text = "\n".join(chat_log)

func _refresh_hud() -> void:
	if not lbl_hp:
		return
	bar_hp.size.x = 210.0 * clampf(hp / hp_max, 0.0, 1.0)
	bar_mp.size.x = 210.0 * clampf(mp / mp_max, 0.0, 1.0)
	lbl_hp.text = "%d / %d" % [int(hp), int(hp_max)]
	lbl_mp.text = "%d / %d" % [int(mp), int(mp_max)]
	lbl_top.text = "%d FPS · %s · (%d, %d, andar %d)" % [Engine.get_frames_per_second(),
		Mapa2048Script.BIOMA_NOME[maxi(cur_bioma, 0)], int(p_pos.x), int(p_pos.z), andar]
	lbl_mission.text = "%s\n\nCriaturas eliminadas: %d" % [sis.quest_atual(), kills]
	lbl_inv.text = "🧪 Pocao x%d   🪙 %d ouro\n%s" % [potions, gold, sis.resumo_mochila()]
	if minimap:
		minimap.queue_redraw()

# ---------- gameplay ----------
func _process(delta: float) -> void:
	if not pronto:
		return
	atk_cd = maxf(0.0, atk_cd - delta); hurt_cd = maxf(0.0, hurt_cd - delta)
	for i in 3:
		skill_cd[i] = maxf(0.0, skill_cd[i] - delta)
	mp = minf(mp_max, mp + delta * 2.0)
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): dir.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): dir.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): dir.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): dir.y += 1
	if joy.length() > 0.15:
		dir = joy
	if dir.length() > 0.01:
		dir = dir.normalized()
		var vel := Vector3(dir.x, 0, dir.y) * 9.0
		var novo := p_pos + vel * delta
		novo.x = clampf(novo.x, 3.0, WORLD.x - 3.0)
		novo.z = clampf(novo.z, 3.0, WORLD.y - 3.0)
		if mapa.carregado() and not mapa.andavel(int(novo.x), int(novo.z), andar):
			novo = p_pos  # agua/lava/vazio bloqueiam
		if andar == 7:
			for h in houses:
				if Vector2(novo.x - h.x, novo.z - h.z).length() < 3.1:
					novo = p_pos
		p_pos = novo
		_checar_portal()
		facing = Vector3(dir.x, 0, dir.y)
		player.rotation.y = atan2(facing.x, facing.z)
	player.position = p_pos + Vector3(0, absf(sin(Time.get_ticks_msec() / 140.0)) * 0.06, 0)
	camera.position = p_pos + Vector3(0, 18.5, 12.5)
	camera.look_at(p_pos + Vector3(0, 0, -2))
	_atualizar_bioma()
	_atualizar_streaming()
	_update_enemies(delta)
	if Input.is_key_pressed(KEY_SPACE):
		_attack()
	if Input.is_key_pressed(KEY_1): _skill(0)
	if Input.is_key_pressed(KEY_2): _skill(1)
	if Input.is_key_pressed(KEY_3): _skill(2)
	if Input.is_key_pressed(KEY_Q): _potion()
	if Input.is_key_pressed(KEY_E): _talk()
	_refresh_hud()

func _checar_portal() -> void:
	if not mapa.carregado():
		return
	var destino: int = mapa.portal_em(int(p_pos.x), int(p_pos.z), andar)
	if destino < 0:
		portal_armado = true
		return
	if not portal_armado:
		return
	portal_armado = false
	andar = destino
	props.visible = andar == 7
	cur_bioma = -1
	_atualizar_streaming(true)
	_atualizar_bioma(true)
	_log("Voce %s para o andar %d." % ["desceu" if destino > 7 else "subiu", andar])
	_save()

func _update_enemies(delta: float) -> void:
	if andar != 7:
		return  # criaturas da superficie nao perseguem no subsolo/torre
	for e in enemies:
		var node: Node3D = e["node"]
		if not e["alive"]:
			e["respawn"] -= delta
			if e["respawn"] <= 0.0:
				e["alive"] = true; e["hp"] = e["hp_max"]
				node.visible = true; node.position = e["home"]
			continue
		var dist := node.position.distance_to(p_pos)
		e["cd"] = maxf(0.0, float(e["cd"]) - delta)
		if dist < 26.0 and dist > 1.7:
			var d := (p_pos - node.position).normalized()
			node.position += d * delta * (2.2 if int(e["tipo"]) == 7 else 3.4)
			node.rotation.y = atan2(d.x, d.z)
		elif dist <= 1.9 and float(e["cd"]) <= 0.0 and hurt_cd <= 0.0:
			e["cd"] = 1.1; hurt_cd = 0.35
			hp -= float(e["dmg"])
			_log("%s te acertou (-%d HP)" % [String(ENEMY_TYPES[int(e["tipo"])][0]), int(e["dmg"])])
			if hp <= 0.0:
				hp = hp_max; mp = mp_max; p_pos = Mapa2048Script.SPAWN; andar = 7
				props.visible = true; cur_bioma = -1; _atualizar_streaming(true)
				gold = maxi(0, gold - 50)
				_log("Voce caiu e renasceu na Capital Miragem (-50 ouro).")
				_save()

func _nearest_enemy(max_dist: float) -> Dictionary:
	var best := {}; var bd := max_dist
	for e in enemies:
		if not e["alive"]:
			continue
		var d: float = (e["node"] as Node3D).position.distance_to(p_pos)
		if d < bd:
			bd = d; best = e
	return best

func _ganhar_xp(qtd: int) -> void:
	xp += qtd
	while xp >= level * 100:
		xp -= level * 100; level += 1
		hp_max += 18; mp_max += 6; hp = hp_max; mp = mp_max
		_log("Nivel %d! HP/MP restaurados." % level)

func _damage(e: Dictionary, dmg: float) -> void:
	e["hp"] = float(e["hp"]) - dmg
	var node: Node3D = e["node"]
	node.position += facing * 0.5
	if float(e["hp"]) <= 0.0:
		e["alive"] = false; e["respawn"] = 30.0; node.visible = false
		kills += 1
		var nome := String(ENEMY_TYPES[int(e["tipo"])][0])
		_ganhar_xp(int(e["xp"]))
		var loot_txt: Array[String] = []
		for item in sis.rolar_loot(nome, andar):
			var id := String(item[0]); var q := int(item[1])
			if id == "moeda":
				gold += q
			elif id == "pocao_vida":
				potions += q
			else:
				sis.mochila_adicionar(id, q)
			loot_txt.append("%s x%d" % [Sistemas2048Script.nome_item(id), q])
		_log("Derrotou %s! +%d XP%s" % [nome, int(e["xp"]),
			" · Loot: " + ", ".join(loot_txt) if not loot_txt.is_empty() else ""])
		_save()

func _attack() -> void:
	if atk_cd > 0.0:
		return
	atk_cd = 0.45
	var nv: int = sis.ganhar_skill_xp(0, 2)  # Espada
	if nv > 0:
		_log("Skill Espada nivel %d!" % nv)
	var tw := create_tween()
	tw.tween_property(sword, "rotation_degrees:z", -110.0, 0.12)
	tw.tween_property(sword, "rotation_degrees:z", -25.0, 0.18)
	var e := _nearest_enemy(3.4)
	if not e.is_empty():
		_damage(e, 16.0 + level * 3.0 + rng.randf_range(0.0, 8.0))

func _skill(i: int) -> void:
	if skill_cd[i] > 0.0:
		return
	var nv: int = sis.ganhar_skill_xp(5, 3)  # Magia
	if nv > 0:
		_log("Skill Magia nivel %d!" % nv)
	if i == 0 and mp >= 12.0:  # fogo em area
		mp -= 12.0; skill_cd[i] = 2.5
		_log("🔥 Explosao de fogo!")
		for e in enemies:
			if e["alive"] and (e["node"] as Node3D).position.distance_to(p_pos) < 7.0:
				_damage(e, 30.0 + level * 4.0)
	elif i == 1 and mp >= 16.0:  # gelo no alvo
		mp -= 16.0; skill_cd[i] = 3.5
		var e := _nearest_enemy(14.0)
		if not e.is_empty():
			_log("❄ Lanca de gelo!")
			_damage(e, 45.0 + level * 5.0)
	elif i == 2 and mp >= 20.0:  # cura
		mp -= 20.0; skill_cd[i] = 6.0
		hp = minf(hp_max, hp + 55.0)
		_log("✨ Cura +55 HP")

func _potion() -> void:
	if potions > 0 and hp < hp_max:
		potions -= 1; hp = minf(hp_max, hp + 60.0)
		_log("🧪 Pocao usada (+60 HP). Restam %d." % potions)

func _talk() -> void:
	for n in npcs:
		if (n["pos"] as Vector3).distance_to(p_pos) < 4.0:
			match String(n["nome"]):
				"Ancia Luma":
					var feitas: Array = sis.entregar_quests()
					if feitas.is_empty():
						_log("Ancia Luma: quest atual - " + sis.quest_atual().replace("\n", " "))
					for f in feitas:
						gold += int(f[1]); _ganhar_xp(int(f[2]))
						_log("Quest entregue: %s (+%d ouro +%d XP)" % [String(f[0]), int(f[1]), int(f[2])])
				"Comerciante":
					var ganho: int = sis.vender_loot()
					if ganho > 0:
						gold += ganho
						_log("Comerciante comprou seu loot (+%d ouro)." % ganho)
					elif gold >= 30:
						gold -= 30; potions += 1; _log("Comerciante: pocao vendida (-30 ouro).")
					else:
						_log("Comerciante: traga loot ou 30 de ouro pra pocao.")
				"Ferreiro": _log("Ferreiro: Espada nv %d, Magia nv %d. Continue cacando!" % [
					Sistemas2048Script.nivel_por_xp(int(sis.skill_xp[0])),
					Sistemas2048Script.nivel_por_xp(int(sis.skill_xp[5]))])
				"Banco": _log("Banco: saldo %d de ouro · mochila %d/%d slots." % [
					gold, sis.mochila.size(), sis.capacidade])
				_: _log("Guarda: a cidade esta segura. Fora dos muros, cuidado.")
			_save()
			return

func _unhandled_input(event: InputEvent) -> void:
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
				_talk()
		elif t.index == joy_id:
			joy_id = -1; joy = Vector2.ZERO
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == joy_id:
			joy = ((d.position - joy_origin) / 70.0).limit_length(1.0)

# ---------- save ----------
func _save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"level": level, "xp": xp, "gold": gold,
			"potions": potions, "kills": kills, "hp_max": hp_max, "mp_max": mp_max,
			"x": p_pos.x, "z": p_pos.z, "andar": andar,
			"mochila": sis.mochila, "quests_feitas": sis.quests_feitas,
			"skill_xp": sis.skill_xp}))

func _load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if data is Dictionary:
		level = int(data.get("level", level)); xp = int(data.get("xp", 0))
		gold = int(data.get("gold", gold)); potions = int(data.get("potions", potions))
		kills = int(data.get("kills", 0))
		hp_max = float(data.get("hp_max", hp_max)); mp_max = float(data.get("mp_max", mp_max))
		hp = hp_max; mp = mp_max
		andar = clampi(int(data.get("andar", 7)), 0, 15)
		var sx := float(data.get("x", Mapa2048Script.SPAWN.x))
		var sz := float(data.get("z", Mapa2048Script.SPAWN.z))
		if mapa.carregado() and mapa.andavel(int(sx), int(sz), andar):
			p_pos = Vector3(sx, 0, sz)
		else:
			p_pos = Mapa2048Script.SPAWN; andar = 7
		if data.get("mochila") is Array:
			sis.mochila = data["mochila"]
		if data.get("quests_feitas") is Array:
			sis.quests_feitas = data["quests_feitas"]
		if data.get("skill_xp") is Array and (data["skill_xp"] as Array).size() == 7:
			sis.skill_xp = data["skill_xp"]
