extends SceneTree
## v14.1: mapa abre/zoom/z sem travar (bake em thread+cache), botoes
## grandes no topo, toque nao duplica marcador.
## godot --headless --path . -s tests/test_mapa_rapido_v141.gd
var falhas := 0
func check(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		print("FALHOU ", msg)

func _init() -> void:
	var jogo = load("res://main.tscn").instantiate()
	root.add_child(jogo)
	for i in 10:
		await process_frame
	check(jogo.pronto, "main pronto")
	jogo.marcadores.clear()  # save de teste anterior pode ter marcador
	# abrir nao pode bloquear (antes 3,3s+ aqui; no iPhone pior)
	var t0 := Time.get_ticks_msec()
	jogo._abrir_mapa_grande()
	var abrir_ms := Time.get_ticks_msec() - t0
	print("ABRIR ms=", abrir_ms)
	check(abrir_ms < 600, "abrir mapa rapido: %dms" % abrir_ms)
	check(jogo.mapa_aberto and jogo.mapa_overlay.visible, "mapa visivel")
	# botoes existem, grandes, e respondem (pressed de verdade)
	var btns := {}
	for n in jogo.mapa_overlay.get_children():
		if n is Button:
			btns[n.text] = n
	for rotulo in ["X", "+", "-", "z+", "z-"]:
		check(btns.has(rotulo), "botao " + rotulo)
		if btns.has(rotulo):
			check(btns[rotulo].size.x >= 64 and btns[rotulo].size.y >= 50,
				"botao grande " + rotulo)
	var span0: int = jogo.mapa_span
	t0 = Time.get_ticks_msec()
	btns["-"].pressed.emit()
	check(jogo.mapa_span == span0 + 1, "botao - afasta zoom")
	check(Time.get_ticks_msec() - t0 < 600, "zoom nao trava")
	btns["+"].pressed.emit()
	check(jogo.mapa_span == span0, "botao + aproxima zoom")
	t0 = Time.get_ticks_msec()
	btns["z+"].pressed.emit()
	check(jogo.mapa_andar == jogo.andar + 1, "botao z+ sobe andar")
	check(Time.get_ticks_msec() - t0 < 600, "z+ nao trava")
	btns["z-"].pressed.emit()
	check(jogo.mapa_andar == jogo.andar, "botao z- volta andar")
	# zoom ate continente tambem nao trava (antes 30s)
	for i in 4:
		btns["-"].pressed.emit()
	check(jogo.MAPA_SPANS[jogo.mapa_span] == 1024, "zoom continente")
	for i in 4:
		btns["+"].pressed.emit()
	# bake em thread termina e aplica textura
	var espera := 0
	while jogo.mapa_carregando and espera < 900:
		await process_frame
		espera += 1
	print("BAKE frames=", espera, " tex=", jogo.mapa_tex != null)
	check(not jogo.mapa_carregando, "bake terminou")
	check(jogo.mapa_tex != null and jogo.mapa_tex_span > 0, "textura aplicada")
	# reabrir = cache, instantaneo
	btns["X"].pressed.emit()
	check(not jogo.mapa_aberto, "botao X fecha")
	t0 = Time.get_ticks_msec()
	jogo._abrir_mapa_grande()
	print("REABRIR ms=", Time.get_ticks_msec() - t0)
	check(Time.get_ticks_msec() - t0 < 600, "reabrir rapido (cache)")
	# pan nao dispara bake novo
	jogo.mapa_grande.size = Vector2(1000, 620)
	var gen0: int = jogo.mapa_bake_gen
	jogo._mapa_comecar_arrasto(Vector2(500, 310))
	jogo._mapa_arrastar(Vector2(350, 310))
	check(jogo.mapa_bake_gen == gen0, "pan sem bake")
	jogo._mapa_soltar(Vector2(350, 310))
	check(jogo.marcadores.is_empty(), "arrasto nao cria marcador")
	# toque (mouse emulado) cria 1 marcador; ScreenTouch e ignorado
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT; mb.pressed = true
	mb.position = Vector2(500, 310)
	jogo._mapa_input(mb)
	var st := InputEventScreenTouch.new()
	st.pressed = true; st.position = Vector2(500, 310)
	jogo._mapa_input(st)
	mb.pressed = false
	jogo._mapa_input(mb)
	st.pressed = false
	jogo._mapa_input(st)
	check(jogo.marcadores.size() == 1,
		"toque cria exatamente 1 marcador, veio %d" % jogo.marcadores.size())
	jogo._fechar_mapa_grande()
	print("TESTE mapa rapido v14.1: ",
		"OK" if falhas == 0 else "%d FALHAS" % falhas)
	quit(1 if falhas > 0 else 0)
