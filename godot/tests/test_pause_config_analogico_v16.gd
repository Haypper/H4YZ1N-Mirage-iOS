extends SceneTree
## v16: pause de verdade, config qualidade/HUD, analogico corrigido,
## icone unico por item (amostra; total no test_icones_itens_v16).
## godot --headless --path . -s tests/test_pause_config_analogico_v16.gd
var falhas := 0
func check(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		print("FALHOU ", msg)

func toque(jogo, pos: Vector2, pressed: bool, idx := 0) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = idx
	ev.position = pos
	ev.pressed = pressed
	jogo._unhandled_input(ev)

func arrasto(jogo, pos: Vector2, idx := 0) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = idx
	ev.position = pos
	jogo._unhandled_input(ev)

func _init() -> void:
	var jogo = load("res://main.tscn").instantiate()
	root.add_child(jogo)
	for i in 12:
		await process_frame
	check(jogo.pronto, "main pronto")
	jogo.vocacao_overlay.visible = false
	jogo.loja_overlay.visible = false
	jogo.menu_overlay.visible = false
	# config limpa p/ teste deterministico
	jogo.cfg = {"qualidade": 1, "hud_escala": 1.0, "hud_opacidade": 1.0,
		"mostrar_missoes": true, "mostrar_battle": true,
		"mostrar_chat": true, "mostrar_acoes": true,
		"mostrar_painel": true, "joy_tamanho": 1.0,
		"joy_opacidade": 0.9, "joy_fixo": true, "som": true,
		"musica": true}
	jogo._aplicar_config()

	# ---- icone unico por item (amostra) ----
	var ids := ["cat_arma_000", "cat_arma_001", "cat_arma_100",
		"cat_armadura_000", "cat_armadura_001", "pele_lobo", "presa",
		"teia", "cat_anel_000", "cat_anel_001", "cat_comida_000",
		"cat_comida_001"]
	var hashes := {}
	for id in ids:
		var tex: Texture2D = jogo._icon_item(id)
		check(tex != null, "icone existe " + id)
		if tex:
			hashes[hash(tex.get_image().get_data())] = id
	check(hashes.size() == ids.size(),
		"icones da amostra todos diferentes (%d/%d)" % [hashes.size(), ids.size()])
	check(jogo._icon_item("cat_arma_000") == jogo._icon_item("cat_arma_000"),
		"icone vem do cache (mesma textura)")

	# ---- analogico fixo: direcao/forca a partir do centro da base ----
	var centro: Vector2 = jogo._joy_centro_global()
	toque(jogo, centro + Vector2(50, 0), true)
	check(jogo.joy_id == 0, "toque na base pega o analogico")
	check(jogo.joy.x > 0.4 and absf(jogo.joy.y) < 0.05,
		"empurrar p/ direita = joy.x positivo: %s" % jogo.joy)
	arrasto(jogo, centro + Vector2(0, -60))
	check(jogo.joy.y < -0.5 and absf(jogo.joy.x) < 0.05,
		"arrastar p/ cima = joy.y negativo: %s" % jogo.joy)
	arrasto(jogo, centro + Vector2(8, 0))
	check(jogo.joy == Vector2.ZERO, "zona morta no centro: %s" % jogo.joy)
	arrasto(jogo, centro + Vector2(200, 0))
	check(jogo.joy.length() <= 1.001 and jogo.joy.x > 0.95,
		"forca maxima limitada a 1: %s" % jogo.joy)
	toque(jogo, centro + Vector2(200, 0), false)
	check(jogo.joy_id == -1 and jogo.joy == Vector2.ZERO,
		"soltar zera o analogico")
	# knob centrado na base quando parado
	var knob_centro := Vector2(
		(jogo.joy_knob.offset_left + jogo.joy_knob.offset_right) / 2.0,
		(jogo.joy_knob.offset_top + jogo.joy_knob.offset_bottom) / 2.0)
	check(knob_centro.distance_to(jogo.JOY_CENTRO) < 0.6,
		"knob parado no centro da base: %s" % knob_centro)
	# toque em botao/painel NAO pega analogico (bug antigo)
	toque(jogo, jogo.btn_menu_hud.get_global_rect().get_center(), true, 1)
	check(jogo.joy_id == -1, "toque no Menu nao vira analogico")
	toque(jogo, jogo.btn_menu_hud.get_global_rect().get_center(), false, 1)
	toque(jogo, jogo.hud_dir.get_global_rect().get_center(), true, 2)
	check(jogo.joy_id == -1, "toque no painel direito nao vira analogico")
	toque(jogo, jogo.hud_dir.get_global_rect().get_center(), false, 2)
	toque(jogo, jogo.hud_chat.get_global_rect().get_center(), true, 3)
	check(jogo.joy_id == -1, "toque no chat nao vira analogico")
	toque(jogo, jogo.hud_chat.get_global_rect().get_center(), false, 3)
	# longe da base (fixo) nao pega
	toque(jogo, centro + Vector2(0, -260), true, 4)
	check(jogo.joy_id == -1, "fixo: toque longe da base nao pega")
	toque(jogo, centro + Vector2(0, -260), false, 4)

	# ---- analogico flutuante ----
	jogo._cfg_set("joy_fixo", false)
	var vp: Vector2 = jogo.get_viewport().get_visible_rect().size
	var onde := Vector2(180, vp.y - 180)
	toque(jogo, onde, true, 5)
	check(jogo.joy_id == 5, "flutuante: nasce onde o dedo caiu")
	arrasto(jogo, onde + Vector2(60, 0), 5)
	check(jogo.joy.x > 0.5, "flutuante arrasta p/ direita: %s" % jogo.joy)
	toque(jogo, onde + Vector2(60, 0), false, 5)
	check(jogo.joy_centro_atual == jogo.JOY_CENTRO,
		"flutuante volta p/ canto ao soltar")
	jogo._cfg_set("joy_fixo", true)

	# ---- pause: botao abre, mundo para, continuar fecha ----
	check(jogo.btn_pause_hud != null and jogo.btn_pause_hud.visible,
		"botao Pause visivel na HUD")
	jogo.btn_pause_hud.pressed.emit()
	check(jogo.pausado and jogo.pause_overlay.visible, "pause abre")
	var pos0: Vector2 = jogo.p_pos
	var hora0: float = jogo.hora_jogo
	var hp0: int = int(jogo.sis.jogador["hp"])
	for i in 30:
		await process_frame
	check(jogo.p_pos == pos0 and jogo.hora_jogo == hora0
		and int(jogo.sis.jogador["hp"]) == hp0,
		"pausado: jogador/relogio/HP parados")
	# toque no mundo pausado nao pega analogico
	toque(jogo, jogo._joy_centro_global() + Vector2(50, 0), true, 6)
	check(jogo.joy_id == -1, "pausado: analogico nao pega")
	toque(jogo, jogo._joy_centro_global() + Vector2(50, 0), false, 6)

	# ---- config dentro do pause (botoes de verdade) ----
	var btns := {}
	var pilha: Array = [jogo.pause_overlay]
	while not pilha.is_empty():
		var n = pilha.pop_back()
		if n is Button and String(n.name) != "":
			btns[String(n.name)] = n
		for f in n.get_children():
			pilha.append(f)
	for nome in ["BtnQualidade_Baixa", "BtnQualidade_Ultra",
			"BtnMais_hud_escala", "BtnMenos_hud_opacidade",
			"BtnMais_joy_tamanho", "BtnToggle_mostrar_chat",
			"BtnToggle_musica", "BtnJoyFixo", "BtnContinuar",
			"BtnSalvarPause"]:
		check(btns.has(nome), "botao config " + nome)
	btns["BtnQualidade_Baixa"].pressed.emit()
	check(int(jogo.cfg["qualidade"]) == 0 and Engine.max_fps == 30,
		"qualidade Baixa = 30 FPS")
	btns["BtnQualidade_Ultra"].pressed.emit()
	check(int(jogo.cfg["qualidade"]) == 3 and Engine.max_fps == 120,
		"qualidade Ultra = 120 FPS")
	btns["BtnMais_hud_escala"].pressed.emit()
	check(absf(float(jogo.cfg["hud_escala"]) - 1.1) < 0.001
		and absf(jogo.hud_root.scale.x - 1.1) < 0.001,
		"HUD maior aplica escala")
	btns["BtnMenos_hud_opacidade"].pressed.emit()
	check(jogo.hud_root.modulate.a < 0.99, "HUD opacidade aplica")
	var raio0: float = jogo._joy_raio()
	btns["BtnMais_joy_tamanho"].pressed.emit()
	check(jogo._joy_raio() > raio0, "analogico maior aplica raio")
	btns["BtnToggle_mostrar_chat"].pressed.emit()
	check(not jogo.hud_chat.visible, "esconder chat aplica")
	btns["BtnToggle_mostrar_chat"].pressed.emit()
	check(jogo.hud_chat.visible, "mostrar chat de volta")
	btns["BtnToggle_musica"].pressed.emit()
	check(not bool(jogo.cfg["musica"])
		and jogo.musica_player.volume_db <= -79.0, "musica desligada aplica")
	btns["BtnSalvarPause"].pressed.emit()
	# config persiste no save
	var dados: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string(jogo.SAVE_PATH))
	check(dados.get("config") is Dictionary
		and int(dados["config"]["qualidade"]) == 3
		and bool(dados["config"]["musica"]) == false,
		"config salva no arquivo")
	btns["BtnContinuar"].pressed.emit()
	check(not jogo.pausado and not jogo.pause_overlay.visible,
		"continuar fecha o pause")
	for i in 10:
		await process_frame
	check(jogo.hora_jogo != hora0, "despausado: relogio volta a andar")

	# restaura config padrao p/ nao poluir o save de prova
	jogo.cfg = {"qualidade": 1, "hud_escala": 1.0, "hud_opacidade": 1.0,
		"mostrar_missoes": true, "mostrar_battle": true,
		"mostrar_chat": true, "mostrar_acoes": true,
		"mostrar_painel": true, "joy_tamanho": 1.0,
		"joy_opacidade": 0.9, "joy_fixo": true, "som": true,
		"musica": true}
	jogo._aplicar_config()
	jogo._save()
	print("TESTE V16 ", "OK" if falhas == 0 else "FALHOU (%d)" % falhas)
	quit(1 if falhas > 0 else 0)
