extends SceneTree
## v17.1: mochila abre / equipa / dropa (bug do video: container com
## "conteudo" era pulado por mochila_remover -> nao equipava nem dropava,
## e nao existia janela de abrir). Toque abre, guardar/retirar, equipar
## sacola e mochila grande preservando conteudo, dropar com conteudo,
## pegar de volta, save.
## godot --headless --path . -s tests/test_mochila_v171.gd
const Sis = preload("res://sistemas1024.gd")
var falhas := 0
func check(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		print("FALHOU ", msg)

func mouse(pressionado: bool, pos: Vector2) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressionado
	ev.position = pos
	ev.global_position = pos
	return ev

func _init() -> void:
	# ---- sistemas: equipar/drop/pegar preservando conteudo ----
	var sis = Sis.new()
	sis.mochila = []
	sis.mochila_adicionar_parcial("mochila_grande", 1)
	sis.mochila_adicionar_parcial("pele_lobo", 3)
	var idx := sis.indice_container("mochila_grande")
	check(idx >= 0, "mochila grande na grade com conteudo")
	check(sis.guardar_em_conteudo(sis.mochila[idx]["conteudo"],
		"mochila_grande", "pele_lobo", 3, idx), "guardar pele dentro")
	check(sis.equipar("mochila_grande"), "EQUIPA mochila grande (bug video)")
	check(String(sis.equipamento["mochila"]) == "mochila_grande",
		"slot mochila ocupado")
	check(sis.slots_maximos() == 24 and sis.peso_maximo() > 200.0,
		"slots/peso sobem equipada: %d/%.0f" % [sis.slots_maximos(),
			sis.peso_maximo()])
	check(sis.equipamento_conteudo.size() == 1
		and sis.mochila_contar("pele_lobo") == 3,
		"conteudo preservado ao equipar")
	check(sis.retirar_de_conteudo(sis.equipamento_conteudo, "pele_lobo", 3),
		"retirar de dentro equipada")
	check(sis.guardar_em_conteudo(sis.equipamento_conteudo,
		"mochila_grande", "pele_lobo", 3), "guardar de novo equipada")
	var r: Dictionary = sis.dropar_item("mochila_grande", 1,
		Vector2(512.5, 528.5), 7, "mochila_eq")
	check(bool(r.get("ok", false)), "DROPA mochila equipada (bug video)")
	check(String(sis.equipamento["mochila"]) == ""
		and sis.itens_chao.size() == 1
		and sis.itens_chao[0].has("conteudo")
		and (sis.itens_chao[0]["conteudo"] as Array).size() == 1,
		"mochila no chao com conteudo dentro")
	# save com mochila no chao + conteudo
	var dados: Dictionary = sis.serializar()
	var sis2 = Sis.new()
	check(sis2.desserializar(dados) and sis2.itens_chao.size() == 1
		and sis2.itens_chao[0].has("conteudo"), "save guarda conteudo no chao")
	var rp: Dictionary = sis.pegar_item_chao(0)
	check(bool(rp.get("ok", false)) and sis.indice_container("mochila_grande") >= 0
		and sis.mochila_contar("pele_lobo") == 3,
		"pegar de volta com conteudo")
	# dropar da grade (nao equipada) tambem
	r = sis.dropar_item("mochila_grande", 1, Vector2(513.5, 528.5), 7, "mochila")
	check(bool(r.get("ok", false)) and sis.itens_chao[0].has("conteudo"),
		"dropa da grade com conteudo")
	sis.pegar_item_chao(0)
	# sacola equipa tambem + troca preserva conteudo das duas
	sis.mochila_adicionar_parcial("sacola", 1)
	check(sis.equipar("sacola"), "EQUIPA sacola")
	check(sis.equipar("mochila_grande"), "troca sacola->mochila grande")
	check(sis.indice_container("sacola") >= 0
		and sis.mochila_contar("pele_lobo") == 3,
		"troca nao perde conteudo")
	check(sis.desequipar_mochila()
		and String(sis.equipamento["mochila"]) == ""
		and sis.mochila_contar("pele_lobo") == 3, "desequipa com conteudo")

	# ---- main: toque abre, botoes equipar/dropar, guardar/retirar ----
	var jogo = load("res://main.tscn").instantiate()
	root.add_child(jogo)
	for i in 12:
		await process_frame
	check(jogo.pronto, "main pronto")
	jogo.vocacao_overlay.visible = false
	jogo.loja_overlay.visible = false
	jogo.menu_overlay.visible = false
	jogo.pausado = false
	jogo.pause_overlay.visible = false
	jogo.andar = 7
	jogo.p_pos = Vector2(512.5, 528.5)
	jogo.cam = jogo.p_pos
	jogo.sis.itens_chao = []
	jogo.sis.mochila = []
	jogo.sis.equipamento["mochila"] = ""
	jogo.sis.equipamento_conteudo = []
	jogo.sis.mochila_adicionar_parcial("mochila_grande", 1)
	jogo.sis.mochila_adicionar_parcial("pele_lobo", 2)
	jogo.inv_assinatura = ""
	jogo._refresh_hud(true)
	check(String(jogo.inv_slots[0]["item"]) == "mochila_grande",
		"slot0 mochila grande")
	var centro: Vector2 = (jogo.inv_slots[0]["btn"] as Button) \
		.get_global_rect().get_center()
	jogo._item_gui_input(mouse(true, centro), "inventario", 0)
	jogo._item_gui_input(mouse(false, centro), "inventario", 0)
	check(jogo.cont_overlay.visible, "TOQUE ABRE a mochila (bug video)")
	check(jogo.cont_titulo.text.contains("Mochila Grande"),
		"titulo janela: " + jogo.cont_titulo.text)
	# guardar pele (slot guardar 0) e retirar de dentro (slot dentro 0)
	(jogo.cont_inv_slots[0]["btn"] as Button).pressed.emit()
	check(jogo.sis.mochila_contar("pele_lobo") == 2
		and (jogo._container_atual()["conteudo"] as Array).size() == 1,
		"guardar pela janela")
	(jogo.cont_slots[0]["btn"] as Button).pressed.emit()
	check((jogo._container_atual()["conteudo"] as Array).is_empty(),
		"retirar pela janela")
	(jogo.cont_inv_slots[0]["btn"] as Button).pressed.emit()
	# botao Equipar
	jogo.cont_btn_equipar.pressed.emit()
	check(String(jogo.sis.equipamento["mochila"]) == "mochila_grande"
		and jogo.cont_btn_equipar.text == "Desequipar"
		and jogo.cont_overlay.visible, "botao Equipar equipa e janela segue")
	# botao Dropar no chao
	jogo._container_dropar()
	check(not jogo.cont_overlay.visible
		and String(jogo.sis.equipamento["mochila"]) == ""
		and jogo.sis.itens_chao.size() == 1
		and jogo.sis.itens_chao[0].has("conteudo"),
		"botao Dropar dropa com conteudo")
	# toque no item no chao pega, toque abre de novo, desequipar
	check(jogo._tocar_item_chao(jogo.sis.itens_chao[0]["pos"]),
		"toque na mochila no chao pega")
	jogo.inv_assinatura = ""
	jogo._refresh_hud(true)
	var idx_m := -1
	for i in jogo.inv_slots.size():
		if String(jogo.inv_slots[i]["item"]) == "mochila_grande":
			idx_m = i
	check(idx_m >= 0, "mochila voltou p/ grade")
	jogo._usar_slot_inventario(idx_m)
	check(jogo.cont_overlay.visible, "abre de novo")
	jogo.cont_btn_equipar.pressed.emit()
	check(String(jogo.sis.equipamento["mochila"]) == "mochila_grande",
		"equipa de novo")
	jogo._fechar_container()
	# toque no slot equipado mochila abre
	jogo.inv_assinatura = ""
	jogo._refresh_hud(true)
	var centro_eq: Vector2 = (jogo.equip_slots["mochila"]["btn"] as Button) \
		.get_global_rect().get_center()
	jogo._item_gui_input(mouse(true, centro_eq), "equip", "mochila")
	jogo._item_gui_input(mouse(false, centro_eq), "equip", "mochila")
	check(jogo.cont_overlay.visible
		and jogo.cont_titulo.text.contains("equipada"),
		"toque no slot equipado abre a mochila")
	jogo.cont_btn_equipar.pressed.emit()
	check(String(jogo.sis.equipamento["mochila"]) == ""
		and jogo.sis.mochila_contar("pele_lobo") == 2,
		"desequipa pela janela sem perder conteudo")
	jogo._fechar_container()

	print("MOCHILA v17.1: ", "OK" if falhas == 0 else "%d FALHAS" % falhas)
	quit(1 if falhas > 0 else 0)
