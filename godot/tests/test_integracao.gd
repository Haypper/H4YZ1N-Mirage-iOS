extends SceneTree
## Teste de integracao (setor INTEGRACAO+BUILD): sobe o main.tscn de verdade
## e exercita a fiacao visual+sistemas: manifest, NPCs, hunts povoadas,
## quest na Ancia, trade no comerciante, alvo/combate, corpo/loot/mochila.
## godot --headless --path . -s tests/test_integracao.gd

var falhas := 0

func check(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		print("FALHOU ", msg)

func _init() -> void:
	var save_path := ProjectSettings.globalize_path(
		"user://h4miragem_godot_save_1024.json")
	DirAccess.remove_absolute(save_path)
	var jogo = load("res://main.tscn").instantiate()
	root.add_child(jogo)
	for i in 10:
		await process_frame
	check(jogo.pronto, "main pronto")
	# visual ligado pelo manifest
	check(jogo.sprites_monstro.size() == 36,
		"36 sprites de monstro, veio %d" % jogo.sprites_monstro.size())
	check(jogo.sprites_npc.size() == 37,
		"37 sprites de npc pixel-art, veio %d" % jogo.sprites_npc.size())
	check(jogo.icones.size() == 10, "10 icones")
	check(jogo.sprites_decor.size() == 28,
		"28 sprites decor Blender, veio %d" % jogo.sprites_decor.size())
	check(jogo.sprite_jogador != null, "sprite jogador capa azul")
	# sistemas: hunts povoadas + NPCs nas cidades
	check(jogo.sis.monstros_ativos.size() == 305,
		"305 monstros hunts+arredores+bosses, veio %d" % jogo.sis.monstros_ativos.size())
	# quest inicial: lobo perto dos portoes da Capital (nao a 100 tiles)
	var lobos_perto := 0
	for m in jogo.sis.monstros_ativos:
		if String(m["id"]) == "lobo" and int(m["andar"]) == 7 \
				and (m["pos"] as Vector2).distance_to(Vector2(512, 512)) < 85.0:
			lobos_perto += 1
	check(lobos_perto >= 13,
		"alcateias perto da Capital, veio %d lobos" % lobos_perto)
	# chat sem spam: mesma msg nao entra duas vezes
	var antes_chat: int = jogo.chat_log.size()
	jogo._log("teste anti-spam")
	jogo._log("teste anti-spam")
	check(jogo.chat_log.size() <= antes_chat + 1, "chat nao repete a mesma msg")
	check(jogo.npcs.size() >= 90, "NPCs cidades+moradores+aldeoes, veio %d" % jogo.npcs.size())
	var bosses := 0
	for m in jogo.sis.monstros_ativos:
		if bool(m["boss"]):
			bosses += 1
	check(bosses == 10, "10 bosses (1/andar + fundo)")
	# quest na Ancia Luma (Capital): aceitar q_capital
	jogo.p_pos = Vector2(509.5, 509.5)
	jogo.andar = 7
	jogo.acao_cd = 0.0
	jogo._talk()
	check(jogo.sis.estado_quest("q_capital") == "ativa",
		"quest da Capital aceita falando com a Ancia")
	# trade no comerciante: sem loot, compra pocao (ouro do sis.jogador)
	var ouro_antes: int = int(jogo.sis.jogador["ouro"])
	var pocoes_antes: int = jogo.sis.mochila_contar("pocao_vida")
	jogo.p_pos = Vector2(518.5, 507.5)
	jogo.acao_cd = 0.0
	jogo._talk()
	check(jogo.loja_overlay.visible, "falar com comerciante abre janela de loja")
	var compra: Dictionary = jogo.sis.comprar(jogo.loja_npc, "pocao_vida", 1)
	check(bool(compra.get("ok", false)), "compra na loja ok")
	check(int(jogo.sis.jogador["ouro"]) < ouro_antes, "trade debitou ouro")
	check(jogo.sis.mochila_contar("pocao_vida") == pocoes_antes + 1,
		"trade entregou pocao na mochila")
	jogo.loja_overlay.visible = false
	# combate: lobo fraco do lado, alvo + golpe -> corpo com loot -> pegar
	var uid: int = jogo.sis.spawn_monstro("lobo", Vector2(513.5, 528.5), 7)
	jogo.p_pos = Vector2(512.5, 528.5)
	jogo.sis.definir_posicao_jogador(jogo.p_pos, 7)
	var lobo: Dictionary = jogo.sis.monstro_por_uid(uid)
	lobo["hp"] = 1
	jogo._attack()
	check(String(lobo["estado"]) == "morto", "golpe matou o lobo (alvo)")
	check(int(jogo.sis.jogador["kills"]) == 1, "kill contado no sis.jogador")
	check(int(jogo.sis.jogador["xp"]) > 0, "XP creditado no sis.jogador")
	check(jogo.sis.corpos.size() >= 1, "corpo com loot criado")
	if jogo.sis.corpos.size() >= 1:
		jogo.p_pos = jogo.sis.corpos[0]["pos"]
		jogo._pegar_loot_perto()
		check(jogo.sis.corpos.is_empty()
			or not (jogo.sis.corpos[0]["itens"] as Array).is_empty() == false,
			"loot pego do corpo (ou resto por peso)")
	# magia sem nivel: nao quebra, so avisa
	jogo.acao_cd = 0.0
	jogo._skill(0)
	check(int(jogo.sis.jogador["mp"]) == int(jogo.sis.jogador["mp_max"]),
		"magia nivel baixo nao gastou mana")
	# HUD classico v10.2: painel direito com slots/grade/skills/battle
	check(jogo.inv_slots.size() == 15, "inventario em grade 5x3")
	check(jogo.equip_slots.size() == 8, "equipamento em 8 slots (v15)")
	check(jogo.skill_rows.size() == 7, "skills com barra")
	check(jogo.battle_rows.size() == 5, "battle list")
	check(jogo.lbl_btn_pocao != null and jogo.lbl_btn_pao != null,
		"botoes Pocao/Pao visiveis")
	# CURAR: pocao sobe HP e consome; pao cura; magia de cura sobe HP
	jogo.sis.jogador["hp"] = 50
	var poc_antes: int = jogo.sis.mochila_contar("pocao_vida")
	jogo.acao_cd = 0.0
	jogo._potion()
	check(int(jogo.sis.jogador["hp"]) > 50, "pocao curou HP")
	check(jogo.sis.mochila_contar("pocao_vida") == poc_antes - 1,
		"pocao consumida")
	jogo.sis.jogador["hp"] = 50
	jogo.acao_cd = 0.0
	jogo._comer()
	check(int(jogo.sis.jogador["hp"]) > 50, "pao curou HP")
	jogo.sis.jogador["hp"] = 50
	jogo.sis.jogador["nivel"] = 10
	jogo.sis.jogador["mp"] = int(jogo.sis.jogador["mp_max"])
	jogo.acao_cd = 0.0
	jogo._curar_magia()
	check(int(jogo.sis.jogador["hp"]) > 50, "magia de cura curou HP")
	# CASA ENTRAVEL: porta sul aberta, interior andavel, parede bloqueia,
	# moveis bloqueiam, sair pela porta
	check(jogo.mapa.andavel(497, 500, 7), "porta da casa aberta/andavel")
	check(jogo.mapa.andavel(497, 498, 7), "interior da casa andavel")
	check(not jogo.mapa.andavel(494, 498, 7), "parede da casa bloqueia")
	check(jogo._moveis_bloqueia(495, 497), "cama bloqueia")
	jogo.p_pos = Vector2(497.5, 501.5)
	jogo.andar = 7
	jogo._mover(Vector2(0, -1.6))
	check(jogo.p_pos.y < 500.5, "entrou na casa andando pela porta")
	check(not jogo._casa_do_jogador().is_empty(), "jogador dentro da casa")
	jogo._mover(Vector2(0, 2.2))
	check(jogo.p_pos.y > 500.5, "saiu da casa pela porta")
	# save novo formato
	jogo._save()
	var dados: Variant = JSON.parse_string(
		FileAccess.get_file_as_string("user://h4miragem_godot_save_1024.json"))
	check(dados is Dictionary and dados.get("sis") is Dictionary,
		"save com sis.serializar()")
	DirAccess.remove_absolute(save_path)
	print("TESTE INTEGRACAO ", "OK" if falhas == 0 else "FALHOU (%d)" % falhas)
	quit(1 if falhas > 0 else 0)
