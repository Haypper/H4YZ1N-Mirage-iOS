extends SceneTree
## v14: 18 cidades c/ NPC+quest, mapa arrastavel, marcador, hunt/respawn.
## godot --headless --path . -s tests/test_cidades_mapa_v14.gd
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
	check(jogo.MapaScript.CIDADES.size() == 18,
		"18 cidades, veio %d" % jogo.MapaScript.CIDADES.size())
	check(jogo.SistemasScript.NPCS.size() == 66,
		"66 NPCs trade/quest (42 superficie + 24 subterraneos), veio %d" % jogo.SistemasScript.NPCS.size())
	check(jogo.SistemasScript.QUESTS.size() == 63,
		"63 quests (47 superficie + 16 subterraneas), veio %d" % jogo.SistemasScript.QUESTS.size())
	for cidade in jogo.MapaScript.CIDADES:
		var nome := String(cidade[0])
		check(jogo.sis.npcs_da_cidade(nome).size() >= 2,
			"cidade com 2+ NPCs: " + nome)
		check(jogo.sis.quests_da_cidade(nome).size() >= 2,
			"cidade com 2+ quests: " + nome)
		check(jogo.mapa.andavel(int(cidade[1]), int(cidade[2]), 7),
			"praca andavel: " + nome)
	# hunts novas povoadas + respawn/vivos
	check(jogo.MapaScript.HUNTS.size() == 23,
		"23 hunts, veio %d" % jogo.MapaScript.HUNTS.size())
	check(jogo.HUNT_SIS.size() == jogo.MapaScript.HUNTS.size(),
		"HUNT_SIS casa com HUNTS")
	for hunt in jogo.MapaScript.HUNTS:
		check(jogo._pontos_respawn(hunt).size() == 9,
			"respawn 9 pontos: " + String(hunt[0]))
		check(jogo._vivos_na_hunt(hunt) > 0,
			"animais vivos na hunt: " + String(hunt[0]))
	# mapa: abre zoomado, arrasta (pan), marcador cria/apaga, andar troca
	jogo._abrir_mapa_grande()
	check(jogo.mapa_aberto, "mapa abriu")
	jogo.mapa_grande.size = Vector2(1000, 620)
	var centro0: Vector2 = jogo.mapa_centro
	jogo._mapa_comecar_arrasto(Vector2(500, 310))
	jogo._mapa_arrastar(Vector2(300, 310))
	check(jogo.mapa_centro.x > centro0.x + 10.0,
		"arrastar move o mapa (pan): %s -> %s" % [centro0, jogo.mapa_centro])
	jogo._mapa_soltar(Vector2(300, 310))
	check(jogo.marcadores.is_empty(), "arrasto nao cria marcador")
	jogo._mapa_comecar_arrasto(Vector2(500, 310))
	jogo._mapa_soltar(Vector2(502, 311))
	check(jogo.marcadores.size() == 1, "toque cria marcador")
	jogo._mapa_comecar_arrasto(Vector2(500, 310))
	jogo._mapa_soltar(Vector2(501, 310))
	check(jogo.marcadores.is_empty(), "toque no marcador apaga")
	jogo._alternar_marcador(Vector2(600, 600))
	check(jogo.marcadores.size() == 1, "marcador criado p/ save")
	jogo._mudar_andar_mapa(1)
	check(jogo.mapa_andar == 8, "mapa troca de andar z8")
	jogo._mudar_andar_mapa(-1)
	check(jogo.mapa_andar == 7, "mapa volta z7")
	jogo._fechar_mapa_grande()
	print("TESTE cidades/mapa v14: ", "OK" if falhas == 0 else "%d FALHAS" % falhas,
		" npcs=", jogo.npcs.size(), " monstros=", jogo.sis.monstros_ativos.size())
	quit(1 if falhas > 0 else 0)
