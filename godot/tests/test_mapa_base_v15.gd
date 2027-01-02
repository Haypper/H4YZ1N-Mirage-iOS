extends SceneTree
## v15: camada BASE do mapa grande (nunca preto/deslocado, sem texto de
## espera), cidades subterraneas z8-15 (NPCs/mapa/minimapa/marcador),
## equipamento com 8 slots e icones dos tipos gerados cat_*.
## godot --headless --path . -s tests/test_mapa_base_v15.gd
var falhas := 0

func check(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		print("FALHOU ", msg)

func _bombear_base(jogo, z: int) -> void:
	# assa a base do andar z chamando as fatias direto (orcamento grande
	# so no teste; no jogo e ~3ms/frame fora do mapa, 14ms aberto)
	var voltas := 0
	while not jogo.mapa_base_tex.has(z) and voltas < 200:
		jogo._bake_base_fatia(400.0)
		voltas += 1

func _init() -> void:
	var jogo = load("res://main.tscn").instantiate()
	root.add_child(jogo)
	for i in 10:
		await process_frame
	check(jogo.pronto, "main pronto")
	jogo.andar = 7
	jogo.p_pos = Vector2(512.5, 528.5)
	jogo.marcadores.clear()

	# sem texto de espera no mapa (bug do video v14.1)
	var fonte_main := FileAccess.get_file_as_string("res://main.gd")
	check(not fonte_main.contains("Carregando " + "mapa"),
		"main.gd sem texto de espera do mapa")

	# equipamento: 8 slots, layout sem sobrepor inventario/skills
	check(jogo.equip_slots.size() == 8,
		"equip_slots tem 8, veio %d" % jogo.equip_slots.size())
	for slot_id in ["arma", "escudo", "armadura", "capacete", "calca",
			"bota", "anel", "mochila"]:
		check(jogo.equip_slots.has(slot_id), "slot " + slot_id)
	var equip_fundo := 0.0
	for slot_id in jogo.equip_slots:
		var painel: Control = jogo.equip_slots[slot_id]["painel"]
		check(painel.position.x + painel.size.x <= 316.0,
			"slot %s dentro do painel direito" % slot_id)
		equip_fundo = maxf(equip_fundo, painel.position.y + painel.size.y)
	var inv_topo: float = jogo.inv_slots[0]["painel"].position.y
	check(equip_fundo < inv_topo,
		"equipamento nao sobrepoe inventario (%.0f < %.0f)" % [
			equip_fundo, inv_topo])
	var inv_fundo: float = jogo.inv_slots[14]["painel"].position.y \
		+ jogo.inv_slots[14]["painel"].size.y
	var skills_topo: float = jogo.skill_rows[0]["lbl"].position.y
	check(inv_fundo < skills_topo, "inventario nao sobrepoe skills")
	var skill_fundo: float = jogo.skill_rows[-1]["bar"].position.y \
		+ jogo.skill_rows[-1]["bar"].size.y
	check(skill_fundo <= 720.0,
		"skills cabem em 720 (fundo %.0f)" % skill_fundo)

	# icones dos tipos gerados cat_* (por tipo e/ou prefixo)
	for id in ["cat_capacete_014", "cat_calca_001", "cat_bota_001",
			"cat_anel_001", "cat_escudo_livro_001", "cat_comida_008",
			"cat_bebida_001", "cat_ferramenta_001", "cat_chave_006",
			"cat_decoracao_001", "cat_addon_001", "cat_imbuement_001",
			"cat_livro_papel_001"]:
		check(jogo._icon_item(id) != null, "icone " + id)

	# NPCs das cidades subterraneas em cada andar 8..15
	var cidades_sub: Array = jogo._cidades_subterraneas()
	check(cidades_sub.size() == 8,
		"8 cidades subterraneas, veio %d" % cidades_sub.size())
	for cidade in cidades_sub:
		var cz := int(cidade[3])
		var no_andar := 0
		var tem_guarda := false
		for n in jogo.npcs:
			if int(n["andar"]) == cz:
				no_andar += 1
				if String(n["nome"]) == "Guarda de " + String(cidade[0]):
					tem_guarda = true
		check(no_andar >= 5,
			"NPCs em z%d (%s): %d" % [cz, String(cidade[0]), no_andar])
		check(tem_guarda, "guarda de " + String(cidade[0]))

	# crop da base: destino cobre TODO o retangulo em varios centro/span
	var tamanho := Vector2(1232, 576)
	for span in [140.0, 220.0, 340.0, 520.0, 1024.0]:
		for centro in [Vector2(512, 512), Vector2(70, 44),
				Vector2(954, 980), Vector2(200, 900), Vector2(900, 150)]:
			var rects: Dictionary = jogo._mapa_base_rect(
				centro, span, span * 0.62, tamanho)
			check(rects["destino"] == Rect2(Vector2.ZERO, tamanho),
				"base cobre tudo span=%d centro=%s" % [int(span), centro])
			var origem: Rect2 = rects["origem"]
			check(absf(origem.size.x - span * 0.25) < 0.01
				and absf(origem.get_center().x - centro.x * 0.25) < 0.01
				and absf(origem.get_center().y - centro.y * 0.25) < 0.01,
				"crop alinhado span=%d centro=%s" % [int(span), centro])
	# centro clampado: origem sempre dentro da textura 256x256
	jogo.mapa_span = 1
	jogo.mapa_centro = Vector2(-500, 5000)
	jogo._clamp_mapa_centro()
	var origem_clamp: Rect2 = jogo._mapa_base_rect(jogo.mapa_centro,
		220.0, 220.0 * 0.62, tamanho)["origem"]
	check(origem_clamp.position.x >= 0.0 and origem_clamp.position.y >= 0.0
		and origem_clamp.end.x <= 256.0 and origem_clamp.end.y <= 256.0,
		"origem clampada dentro da base: %s" % origem_clamp)

	# abrir mapa + base z7 assada em fatias (tempo medido)
	jogo._abrir_mapa_grande()
	check(jogo.mapa_aberto and jogo.mapa_andar == 7, "mapa aberto no z7")
	_bombear_base(jogo, 7)
	check(jogo.mapa_base_tex.has(7), "base z7 pronta")
	if jogo.mapa_base_tex.has(7):
		var tex7: Texture2D = jogo.mapa_base_tex[7]
		check(tex7.get_width() == 256 and tex7.get_height() == 256,
			"base z7 256x256")
	print("BASE z7 tempo ativo ms=", jogo.mapa_base_tempo_ms.get(7, -1))
	check(float(jogo.mapa_base_tempo_ms.get(7, 0.0)) > 0.0,
		"tempo de bake z7 medido")
	await process_frame
	await process_frame

	# pan longe: centro clampado, base segue cobrindo (sem bake novo)
	jogo.mapa_grande.size = tamanho
	var gen0: int = jogo.mapa_bake_gen
	jogo._mapa_comecar_arrasto(Vector2(616, 288))
	jogo._mapa_arrastar(Vector2(-3000, -3000))
	check(jogo.mapa_centro.x <= 1024.0 - 110.0
		and jogo.mapa_centro.y <= 1024.0 - 68.2,
		"pan longe clampado SE: %s" % jogo.mapa_centro)
	jogo._mapa_arrastar(Vector2(4000, 4000))
	check(jogo.mapa_centro.x >= 110.0 and jogo.mapa_centro.y >= 68.19,
		"pan longe clampado NO: %s" % jogo.mapa_centro)
	check(jogo.mapa_bake_gen == gen0, "pan sem bake novo")
	jogo._mapa_soltar(Vector2(4000, 4000))
	await process_frame

	# zoom continente: base inteira na largura, centro 512
	jogo._zoom_mapa_grande(10)
	check(jogo.MAPA_SPANS[jogo.mapa_span] == 1024, "zoom continente")
	check(absf(jogo.mapa_centro.x - 512.0) < 0.01, "continente centro x")
	var origem_cont: Rect2 = jogo._mapa_base_rect(jogo.mapa_centro,
		1024.0, 1024.0 * 0.62, tamanho)["origem"]
	check(absf(origem_cont.position.x) < 0.01
		and absf(origem_cont.size.x - 256.0) < 0.01,
		"continente usa a base inteira: %s" % origem_cont)
	jogo._zoom_mapa_grande(-10)
	await process_frame

	# trocar z8..15: base priorizada/assada por andar, marcador com
	# nome da cidade subterranea, desenho sem crash
	for z in range(8, 16):
		jogo._mudar_andar_mapa(1)
		check(jogo.mapa_andar == z, "mapa no andar z%d" % z)
		check(jogo.mapa_base_tex.has(z) or jogo.base_prioritaria == z,
			"base z%d priorizada" % z)
		_bombear_base(jogo, z)
		check(jogo.mapa_base_tex.has(z), "base z%d pronta (cache)" % z)
		print("BASE z%d tempo ativo ms=" % z,
			jogo.mapa_base_tempo_ms.get(z, -1))
		if z == 8:
			var c8: Array = cidades_sub[0]
			jogo._alternar_marcador(Vector2(float(c8[1]), float(c8[2])))
			check(jogo.marcadores.size() == 1
				and String(jogo.marcadores[0]["nome"]) == String(c8[0]),
				"marcador z8 com nome da cidade subterranea: %s" % (
					jogo.marcadores[0]["nome"]
					if jogo.marcadores.size() == 1 else "sem marcador"))
			jogo._alternar_marcador(Vector2(float(c8[1]), float(c8[2])))
			check(jogo.marcadores.is_empty(), "marcador z8 apagado")
		jogo.mapa_grande.queue_redraw()
		await process_frame
	# voltar pro z7: base do cache, instantanea
	jogo._mudar_andar_mapa(-8)
	check(jogo.mapa_andar == 7 and jogo.mapa_base_tex.has(7),
		"volta z7 com base em cache")
	jogo._fechar_mapa_grande()
	check(not jogo.mapa_aberto, "mapa fechado")

	# lbl_minimap mostra a cidade subterranea quando perto
	var c8b: Array = cidades_sub[0]
	jogo.andar = int(c8b[3])
	jogo.p_pos = Vector2(float(c8b[1]) + 0.5, float(c8b[2]) + 0.5)
	jogo._refresh_hud(true)
	check(String(c8b[0]) in jogo.lbl_minimap.text,
		"lbl_minimap subterranea: " + jogo.lbl_minimap.text)
	jogo.andar = 7
	jogo.p_pos = Vector2(512.5, 528.5)
	jogo._refresh_hud(true)

	# tocar equipavel gerado equipa no slot novo (se catalogo ja existe)
	var def_cap: Dictionary = jogo.SistemasScript.item_def(
		"cat_capacete_014")
	if String(def_cap.get("tipo", "")) == "capacete" \
			and jogo.sis.mochila_adicionar("cat_capacete_014", 1):
		var cap_antes := String(jogo.sis.equipamento.get("capacete", ""))
		jogo.inv_slots[0]["item"] = "cat_capacete_014"
		jogo._usar_slot_inventario(0)
		check(String(jogo.sis.equipamento.get("capacete", ""))
			== "cat_capacete_014", "cat_capacete equipa no slot capacete")
		jogo.sis.equipamento["capacete"] = cap_antes
		jogo.sis.mochila_remover("cat_capacete_014", 1)
		jogo._save()

	print("TESTE mapa base v15: ",
		"OK" if falhas == 0 else "%d FALHAS" % falhas)
	quit(1 if falhas > 0 else 0)
