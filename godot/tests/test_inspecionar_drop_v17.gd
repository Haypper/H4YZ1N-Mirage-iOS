extends SceneTree
## v17: segurar inspeciona descricao (mochila/equip/loja NPC),
## segurar+arrastar p/ chao dropa, nao re-pega na hora, afasta+encosta
## pega, toque no item pega, save guarda item no chao.
## godot --headless --path . -s tests/test_inspecionar_drop_v17.gd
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

func motion(pos: Vector2) -> InputEventMouseMotion:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	return ev

func segurar(jogo) -> void:
	# envelhece o hold e dispara o cheque (mesmo caminho do _process)
	jogo.hold_item["inicio_ms"] = Time.get_ticks_msec() - 1000
	jogo._checar_hold_item()

func _init() -> void:
	# ---- descricao: dados reais, todos os tipos de superficie ----
	var d_arma := Sis.descricao_item("cat_arma_400")
	check(d_arma.contains("Ataque:") and d_arma.contains("Peso:")
		and d_arma.contains("Preco base:") and d_arma.contains("dropar"),
		"descricao arma com ataque/peso/preco: " + d_arma.replace("\n", " | "))
	check(Sis.descricao_item("pocao_vida").contains("Cura: 90"),
		"descricao pocao cura")
	check(Sis.descricao_item("pele_lobo").contains("comerciante"),
		"descricao loot venda")
	check(Sis.descricao_item("mochila_grande").contains("slots"),
		"descricao container slots")
	check(Sis.descricao_item("nao_existe") == "Item desconhecido.",
		"descricao invalida")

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
	jogo.sis.mochila_adicionar_parcial("pele_lobo", 3)
	jogo.sis.mochila_adicionar_parcial("pocao_vida", 2)
	jogo.inv_assinatura = ""
	jogo._refresh_hud(true)
	var centro_inv: Vector2 = (jogo.inv_slots[0]["btn"] as Button) \
		.get_global_rect().get_center()
	check(String(jogo.inv_slots[0]["item"]) == "pele_lobo",
		"slot0 pele_lobo")

	# ---- segurar na mochila inspeciona, sem usar/consumir ----
	jogo._item_gui_input(mouse(true, centro_inv), "inventario", 0)
	check(not jogo.hold_item.is_empty(), "press comeca hold")
	segurar(jogo)
	check(jogo.insp_overlay.visible, "segurar abre inspecao")
	check(jogo.insp_titulo.text.contains("Pele de Lobo"),
		"titulo inspecao: " + jogo.insp_titulo.text)
	check(jogo.insp_texto.text.contains("Peso:")
		and jogo.insp_texto.text.contains("x3"),
		"texto inspecao com peso/qtd")
	check(jogo.sis.mochila_contar("pele_lobo") == 3,
		"inspecionar nao consome")
	jogo._item_gui_input(mouse(false, centro_inv), "inventario", 0)
	check(jogo.insp_overlay.visible, "soltar mantem descricao p/ ler")
	jogo._fechar_inspecao()

	# ---- toque rapido continua usando (pocao no slot 1) ----
	jogo.sis.jogador["hp"] = 10
	var centro_inv1: Vector2 = (jogo.inv_slots[1]["btn"] as Button) \
		.get_global_rect().get_center()
	jogo._item_gui_input(mouse(true, centro_inv1), "inventario", 1)
	jogo._item_gui_input(mouse(false, centro_inv1), "inventario", 1)
	check(jogo.sis.mochila_contar("pocao_vida") == 1
		and int(jogo.sis.jogador["hp"]) > 10,
		"toque rapido usa pocao (hp=%d)" % int(jogo.sis.jogador["hp"]))

	# ---- segurar no equipado inspeciona ----
	var centro_eq: Vector2 = (jogo.equip_slots["arma"]["btn"] as Button) \
		.get_global_rect().get_center()
	jogo._item_gui_input(mouse(true, centro_eq), "equip", "arma")
	segurar(jogo)
	check(jogo.insp_overlay.visible
		and jogo.insp_texto.text.contains("Ataque:"),
		"segurar equipado inspeciona arma")
	jogo._item_gui_input(mouse(false, centro_eq), "equip", "arma")
	jogo._fechar_inspecao()

	# ---- segurar + arrastar p/ o chao dropa a pilha ----
	jogo.inv_assinatura = ""
	jogo._refresh_hud(true)
	centro_inv = (jogo.inv_slots[0]["btn"] as Button) \
		.get_global_rect().get_center()
	var vp: Vector2 = jogo.get_viewport().get_visible_rect().size
	var alvo_chao: Vector2 = vp * 0.5 + Vector2(2.0, 0.5) * jogo.tile_px
	jogo._item_gui_input(mouse(true, centro_inv), "inventario", 0)
	jogo._item_gui_input(motion(centro_inv + Vector2(-60, 0)),
		"inventario", 0)
	check(String(jogo.hold_item.get("estado", "")) == "arrastando"
		and jogo.drag_ghost.visible, "arrastar mostra fantasma")
	jogo._item_gui_input(motion(alvo_chao), "inventario", 0)
	check(jogo.drag_ghost_lbl.text.contains("dropar"),
		"fantasma sobre o chao diz dropar")
	jogo._item_gui_input(mouse(false, alvo_chao), "inventario", 0)
	check(jogo.sis.mochila_contar("pele_lobo") == 0,
		"drop tira da mochila")
	check(jogo.sis.itens_chao.size() == 1
		and String(jogo.sis.itens_chao[0]["id"]) == "pele_lobo"
		and int(jogo.sis.itens_chao[0]["qtd"]) == 3,
		"pilha x3 no chao")
	check(not jogo.drag_ghost.visible, "fantasma some ao soltar")
	# nao re-pega parado do lado (armado=false)
	jogo.p_pos = jogo.sis.itens_chao[0]["pos"]
	jogo.sis.definir_posicao_jogador(jogo.p_pos, 7)
	jogo._pegar_itens_chao_perto()
	check(jogo.sis.itens_chao.size() == 1, "nao re-pega na hora")
	# afasta (arma) e encosta: pega
	jogo.p_pos = jogo.sis.itens_chao[0]["pos"] + Vector2(3, 0)
	jogo.sis.definir_posicao_jogador(jogo.p_pos, 7)
	jogo.sis.atualizar(0.016)
	check(bool(jogo.sis.itens_chao[0]["armado"]), "afastar arma o item")
	jogo.p_pos = jogo.sis.itens_chao[0]["pos"]
	jogo.sis.definir_posicao_jogador(jogo.p_pos, 7)
	jogo._pegar_itens_chao_perto()
	check(jogo.sis.itens_chao.is_empty()
		and jogo.sis.mochila_contar("pele_lobo") == 3,
		"encostar depois pega de volta")

	# ---- soltar sobre o painel cancela ----
	jogo.inv_assinatura = ""
	jogo._refresh_hud(true)
	centro_inv = (jogo.inv_slots[0]["btn"] as Button) \
		.get_global_rect().get_center()
	jogo._item_gui_input(mouse(true, centro_inv), "inventario", 0)
	jogo._item_gui_input(motion(centro_inv + Vector2(-60, 0)),
		"inventario", 0)
	jogo._item_gui_input(mouse(false, centro_inv), "inventario", 0)
	check(jogo.sis.mochila_contar("pele_lobo") == 3
		and jogo.sis.itens_chao.is_empty(), "soltar no painel cancela")

	# ---- arrastar equipado dropa e desequipa ----
	jogo.p_pos = Vector2(512.5, 528.5)
	jogo.cam = jogo.p_pos
	var arma_eq := String(jogo.sis.equipamento["arma"])
	check(arma_eq != "", "arma equipada antes")
	centro_eq = (jogo.equip_slots["arma"]["btn"] as Button) \
		.get_global_rect().get_center()
	jogo._item_gui_input(mouse(true, centro_eq), "equip", "arma")
	jogo._item_gui_input(motion(centro_eq + Vector2(-60, 0)), "equip", "arma")
	jogo._item_gui_input(mouse(false, vp * 0.5 + Vector2(-1.5, 0.5)
		* jogo.tile_px), "equip", "arma")
	check(String(jogo.sis.equipamento["arma"]) == ""
		and jogo.sis.itens_chao.size() == 1
		and String(jogo.sis.itens_chao[0]["id"]) == arma_eq,
		"arrastar equipado dropa no chao")
	# toque no item no chao (perto) pega na hora
	var pos_chao: Vector2 = jogo.sis.itens_chao[0]["pos"]
	check(jogo._tocar_item_chao(pos_chao), "toque no item pega")
	check(jogo.sis.itens_chao.is_empty()
		and jogo.sis.mochila_contar(arma_eq) == 1, "arma voltou p/ mochila")

	# ---- loja do NPC: segurar inspeciona sem comprar ----
	jogo.sis.jogador["ouro"] = 5000
	jogo._abrir_loja("comerciante_capital")
	for i in 3:
		await process_frame
	var area: Panel = null
	var pilha: Array = [jogo.loja_lista]
	while not pilha.is_empty():
		var n = pilha.pop_back()
		if n is Panel and String(n.name).begins_with("ItemLoja_"):
			area = n
			break
		for f in n.get_children():
			pilha.append(f)
	check(area != null, "area seguravel na loja existe")
	if area:
		var id_loja := String(area.name).trim_prefix("ItemLoja_")
		var ouro0 := int(jogo.sis.jogador["ouro"])
		var tenho0: int = jogo.sis.mochila_contar(id_loja)
		var centro_area := area.get_global_rect().get_center()
		jogo._item_gui_input(mouse(true, centro_area), "loja", id_loja)
		segurar(jogo)
		check(jogo.insp_overlay.visible
			and jogo.insp_titulo.text == Sis.nome_item(id_loja),
			"segurar na loja inspeciona " + id_loja)
		check(jogo.insp_texto.text.contains("Neste NPC: compra por"),
			"inspecao loja mostra preco do NPC")
		jogo._item_gui_input(mouse(false, centro_area), "loja", id_loja)
		check(int(jogo.sis.jogador["ouro"]) == ouro0
			and jogo.sis.mochila_contar(id_loja) == tenho0,
			"inspecionar na loja nao compra")
		jogo._fechar_inspecao()
		# arrastar na loja cancela (rolagem), nao abre inspecao
		jogo._item_gui_input(mouse(true, centro_area), "loja", id_loja)
		jogo._item_gui_input(motion(centro_area + Vector2(0, -60)),
			"loja", id_loja)
		check(jogo.hold_item.is_empty(), "arrastar na loja cancela hold")
		jogo._item_gui_input(mouse(false, centro_area), "loja", id_loja)
	jogo.loja_overlay.visible = false

	# ---- save guarda item no chao ----
	jogo.sis.dropar_item("pele_lobo", 2, Vector2(514.5, 529.5), 7)
	jogo._save()
	var dados: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string(jogo.SAVE_PATH))
	var sis2 = Sis.new()
	sis2.desserializar(dados["sis"])
	check(sis2.itens_chao.size() == 1
		and String(sis2.itens_chao[0]["id"]) == "pele_lobo"
		and int(sis2.itens_chao[0]["qtd"]) == 2,
		"item no chao persiste no save")

	print("TESTE V17 ", "OK" if falhas == 0 else "FALHOU (%d)" % falhas)
	quit(1 if falhas > 0 else 0)
