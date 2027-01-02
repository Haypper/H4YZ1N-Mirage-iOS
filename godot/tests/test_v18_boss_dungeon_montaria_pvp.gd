extends SceneTree
## v18: som (arquivos), bosses c/ fases, dungeons ondas/bau, montarias, PvP.
## godot --headless --path . -s tests/test_v18_boss_dungeon_montaria_pvp.gd

var falhas := 0

func check(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		print("FALHOU ", msg)

func _init() -> void:
	var save_path := ProjectSettings.globalize_path(
		"user://h4miragem_godot_save_1024.json")
	DirAccess.remove_absolute(save_path)
	# som: arquivos novos existem e carregam
	for nome in ["passo", "galope", "relincho", "rugido_boss", "critico",
			"morte_monstro", "bau", "escada", "vitoria", "derrota",
			"sino_arena", "portal", "musica_boss", "musica_dungeon",
			"musica_arena"]:
		check(ResourceLoader.exists("res://assets_audio/%s.wav" % nome),
			"audio existe: " + nome)
	var jogo = load("res://main.tscn").instantiate()
	root.add_child(jogo)
	for i in 10:
		await process_frame
	check(jogo.pronto, "main pronto")
	var sis = jogo.sis
	# bosses: 2 fundo + 8 novos povoados
	var bosses := 0
	for m in sis.monstros_ativos:
		if bool(m["boss"]):
			bosses += 1
	check(bosses == 10, "10 bosses povoados, veio %d" % bosses)
	check(jogo.audio_sfx.size() >= 18, "18+ sfx carregados, veio %d" % jogo.audio_sfx.size())
	check(jogo.btn_montaria_hud != null, "botao montaria na HUD")
	check(jogo.boss_bar != null, "barra de boss existe")
	# montaria: comprar, montar, velocidade, stamina, racao, save
	sis.jogador["ouro"] = 50000
	sis.jogador["nivel"] = 30
	var vel_sem: float = sis.velocidade_jogador()
	var rc: Dictionary = sis.comprar_montaria("cavalo")
	check(bool(rc.get("ok", false)), "comprou cavalo")
	var rm: Dictionary = sis.alternar_montaria()
	check(bool(rm.get("ok", false)) and sis.montado, "montou")
	check(sis.velocidade_jogador() > vel_sem * 1.3, "montaria acelera")
	sis.registrar_movimento(50.0)
	check(sis.montaria_stamina < 100.0, "galopar gasta stamina")
	sis.mochila_adicionar_parcial("racao_montaria", 1)
	var rr: Dictionary = sis.usar_item("racao_montaria")
	check(bool(rr.get("ok", false)) and sis.montaria_stamina >= 99.0,
		"racao enche stamina")
	jogo._alternar_montaria()
	check(not sis.montado, "desmontou pelo botao/funcao do main")
	# boss fase: dano ate 50% -> fase 2 + lacaios; ate 25% -> fase 3
	jogo.andar = 8
	jogo.p_pos = Vector2(620.5, 620.5)
	sis.definir_posicao_jogador(jogo.p_pos, 8)
	var uid_b: int = sis.spawn_monstro("rei_rato", Vector2(623.5, 620.5), 8)
	var boss: Dictionary = sis.monstro_por_uid(uid_b)
	boss["sem_respawn"] = true
	var eventos: Array = []
	sis._aplicar_dano_monstro(boss, int(float(int(boss["hp_max"])) * 0.55),
		"magia", eventos)
	check(int(boss["fase_boss"]) == 2, "boss fase 2 aos 50%%")
	var tem_fase := false
	for ev in eventos:
		if String(ev.get("tipo", "")) == "boss_fase":
			tem_fase = true
	check(tem_fase, "evento boss_fase emitido")
	eventos.clear()
	sis._aplicar_dano_monstro(boss, int(float(int(boss["hp_max"])) * 0.30),
		"magia", eventos)
	check(int(boss["fase_boss"]) == 3, "boss fase 3 aos 25%%")
	# dungeon: entrar pelo main, ondas -> boss -> bau -> recompensa -> sair
	jogo._iniciar_dungeon_andar(8)
	check(not sis.dungeon_atual.is_empty(), "dungeon comecou")
	check(jogo.andar == 8 and jogo.p_pos.distance_to(
		Vector2(120.5, 120.5)) < 30.0, "teleportou pra arena da dungeon")
	var guard := 0
	while String(sis.dungeon_atual.get("fase", "")) != "bau" and guard < 12:
		guard += 1
		for m in sis.monstros_ativos:
			if String(m.get("dungeon", "")) == String(sis.dungeon_atual["id"]) \
					and String(m["estado"]) != "morto":
				var ev2: Array = []
				sis._aplicar_dano_monstro(m, 999999, "magia", ev2)
				jogo._processar_eventos(ev2)
		sis.atualizar(0.1)
	check(String(sis.dungeon_atual.get("fase", "")) == "bau",
		"dungeon chegou no bau (ondas+boss), fase=%s" % String(sis.dungeon_atual.get("fase", "?")))
	var ouro_antes: int = int(sis.jogador["ouro"])
	jogo.p_pos = sis.dungeon_atual["centro"]
	jogo._checar_bau_dungeon()
	check(int(sis.jogador["ouro"]) > ouro_antes, "bau pagou ouro")
	check(sis.dungeons_feitas.has("dg_cavernas"), "dungeon registrada feita")
	jogo._sair_dungeon()
	check(sis.dungeon_atual.is_empty(), "saiu da dungeon")
	# PvP: entrar arena, rival existe, vitoria paga pontos/medalha
	var pontos_antes: int = int(sis.pvp["pontos"])
	jogo._entrar_arena()
	check(not sis.pvp_atual.is_empty(), "duelo PvP comecou")
	check(jogo.andar == 7, "arena na superficie")
	var rival: Dictionary = sis.monstro_por_uid(int(sis.pvp_atual["uid"]))
	check(bool(rival.get("pvp", false)), "rival flag pvp")
	# rival pocao: machuca e tick cura uma vez
	rival["hp"] = int(float(int(rival["hp_max"])) * 0.2)
	var ev3: Array = sis.atualizar(0.1)
	jogo._processar_eventos(ev3)
	check(int(rival["hp"]) > int(float(int(rival["hp_max"])) * 0.2),
		"rival tomou pocao")
	var ev4: Array = []
	sis._aplicar_dano_monstro(rival, 999999, "magia", ev4)
	jogo._processar_eventos(ev4)
	check(sis.pvp_atual.is_empty(), "duelo terminou")
	check(int(sis.pvp["pontos"]) > pontos_antes, "vitoria PvP deu pontos")
	check(sis.mochila_contar("medalha_arena") >= 1, "medalha da arena no inventario")
	# derrota PvP sem penalidade de morte
	jogo._entrar_arena()
	sis.jogador["hp"] = 1
	var mortes_antes: int = int(sis.jogador["mortes"])
	var ev5: Array = []
	sis._ferir_jogador(999999, "rival", "magia", ev5)
	jogo._processar_eventos(ev5)
	check(int(sis.jogador["mortes"]) == mortes_antes,
		"derrota PvP nao conta morte")
	check(int(sis.jogador["hp"]) > 0, "derrota PvP volta vivo")
	# portais do mapa andaveis
	var mapa = jogo.mapa
	check(mapa.andavel(120, 120, 8), "arena dungeon andavel")
	check(not mapa.andavel(96, 120, 8), "muralha dungeon bloqueia")
	check(mapa.andavel(120, 920, 7), "arena PvP andavel")
	check(mapa.andavel(566, 512, 7), "portal arena andavel")
	var entrada = mapa.dungeon_entrada(8)
	check(mapa.andavel(entrada.x, entrada.y, 8), "portal dungeon andavel")
	# save/load v18
	var dados: Dictionary = sis.serializar()
	check((dados.get("montarias_possuidas", []) as Array).has("cavalo"),
		"save guarda montaria")
	check(int((dados.get("pvp", {}) as Dictionary).get("pontos", 0)) > 0,
		"save guarda pontos PvP")
	print("V18 %s falhas=%d bosses=%d sfx=%d" % [
		"OK" if falhas == 0 else "FALHOU", falhas, bosses, jogo.audio_sfx.size()])
	quit(1 if falhas > 0 else 0)
