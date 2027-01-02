extends SceneTree
## v10.4: animacao de andar/ataque/dano/morte, climas por bioma/hora,
## minimapa clicavel abrindo mapa completo.
## godot --headless --path . -s tests/test_anim_clima_mapa.gd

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
	for i in 12:
		await process_frame
	check(jogo.pronto, "main pronto")
	# --- animacao de andar: fase avanca com deslocamento, para parado
	jogo._atualizar_anim("jogador", jogo.p_pos, 0.016)
	var fase0: float = jogo._anim_estado("jogador")["fase"]
	for i in 30:
		jogo._atualizar_anim("jogador",
			jogo.p_pos + Vector2(0, 0.08 * float(i + 1)), 0.016)
	var aj: Dictionary = jogo._anim_estado("jogador")
	check(bool(aj["andando"]), "andando detectado")
	check(float(aj["fase"]) > fase0 + 5.0,
		"fase do passo avancou: %f" % float(aj["fase"]))
	check((aj["dir"] as Vector2).y > 0.9, "direcao sul")
	# v13.1: 2.4 tiles = fase 2.4*PI (1 frame a cada 0.5 tile, sem piscar)
	check(absf(float(aj["fase"]) - fase0 - 2.4 * PI) < 0.05,
		"passo sincronizado com distancia: %f" % float(aj["fase"]))
	check(int(float(aj["fase"]) / (PI * 0.5)) % 4 == 0,
		"frame do passo coerente")
	jogo._atualizar_anim("jogador", jogo.p_pos + Vector2(0, 2.4), 0.016)
	check(not bool(jogo._anim_estado("jogador")["andando"]),
		"parado = idle (sem deslizar)")
	# ataque/dano/morte via eventos
	jogo._processar_eventos([{"tipo": "jogador_ferido", "dano": 5}])
	check(float(jogo._anim_estado("jogador")["dano_t"]) > 0.0,
		"flash de dano no jogador")
	var lobo: Dictionary = {}
	for m in jogo.sis.monstros_ativos:
		if String(m["id"]) == "lobo":
			lobo = m
			break
	check(not lobo.is_empty(), "lobo existe")
	jogo._processar_eventos([{"tipo": "monstro_ferido",
		"uid": int(lobo["uid"]), "dano": 9}])
	check(float(jogo._anim_estado("mon_%d" % int(lobo["uid"]))["dano_t"]) > 0.0,
		"flash de dano no monstro")
	var mortes0: int = jogo.mortes.size()
	jogo._processar_eventos([{"tipo": "monstro_morreu",
		"uid": int(lobo["uid"]), "nome": "Lobo", "xp": 35}])
	check(jogo.mortes.size() == mortes0 + 1, "animacao de morte criada")
	# --- climas por bioma/hora
	jogo.andar = 7
	jogo.hora_jogo = 12.0
	check(jogo._clima_do_bioma(5) == "neve" or jogo._clima_do_bioma(5) == "limpo",
		"neve no bioma neve")
	jogo.clima_forcado = ""
	var viu_neve := false
	for h in range(0, 24, 2):
		jogo.hora_jogo = float(h)
		if jogo._clima_do_bioma(5) == "neve":
			viu_neve = true
	check(viu_neve, "neve cai na Cidade da Neve em algum horario")
	jogo.hora_jogo = 3.0
	check(jogo._clima_do_bioma(4) == "neblina", "neblina pantano madrugada")
	check(jogo._eh_noite(), "3h e noite")
	check(jogo._luz_ambiente().a > 0.35, "noite escura")
	jogo.hora_jogo = 12.0
	check(not jogo._eh_noite(), "meio-dia nao e noite")
	check(jogo._luz_ambiente().a < 0.15, "meio-dia claro/sol forte")
	jogo.hora_jogo = 18.5
	var por: Color = jogo._luz_ambiente()
	check(por.r > por.b and por.a > 0.15, "por do sol laranja")
	jogo.hora_jogo = 14.0
	check(jogo._clima_do_bioma(6) == "cinzas", "cinzas no vulcao")
	var viu_areia := false
	var viu_chuva := false
	for h in range(6, 22):
		jogo.hora_jogo = float(h)
		if jogo._clima_do_bioma(3) == "areia":
			viu_areia = true
		if jogo._clima_do_bioma(2) == "chuva":
			viu_chuva = true
	check(viu_areia, "tempestade de areia no deserto de dia")
	check(viu_chuva, "chuva na floresta")
	# particulas geradas pro clima forcado
	jogo.clima_forcado = "neve"
	jogo.cur_bioma = 5
	jogo._atualizar_clima(0.05)
	check(jogo.clima == "neve" and jogo.particulas.size() > 50,
		"particulas de neve: %d" % jogo.particulas.size())
	jogo.clima_forcado = ""
	# relogio anda
	var h0: float = jogo.hora_jogo
	jogo._atualizar_clima(10.0)
	check(jogo.hora_jogo > h0, "relogio do jogo avanca")
	# --- minimapa -> mapa completo
	check(jogo.minimap != null, "minimapa existe no painel direito")
	check(jogo.minimap.mouse_filter == Control.MOUSE_FILTER_STOP,
		"minimapa clicavel")
	jogo._abrir_mapa_grande()
	check(jogo.mapa_aberto and jogo.mapa_overlay.visible, "mapa abriu")
	check(jogo.MAPA_SPANS[jogo.mapa_span] < 1024,
		"abre zoomado no jogador (arrastavel)")
	check(jogo.mapa_centro.distance_to(jogo.p_pos) < 1.0,
		"centro no jogador")
	# v14.1: bake em fatias — espera terminar sem bloquear a abertura
	var espera := 0
	while jogo.mapa_carregando and espera < 900:
		await process_frame
		espera += 1
	check(jogo.mapa_tex != null, "textura do mapa completo assada")
	jogo._zoom_mapa_grande(-1)
	check(jogo.MAPA_SPANS[jogo.mapa_span] < 1024, "zoom aproxima")
	jogo._fechar_mapa_grande()
	check(not jogo.mapa_aberto and not jogo.mapa_overlay.visible, "mapa fechou")
	print("TESTE anim/clima/mapa: ", "OK" if falhas == 0 else "%d FALHAS" % falhas)
	quit(1 if falhas > 0 else 0)
