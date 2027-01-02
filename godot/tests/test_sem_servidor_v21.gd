extends SceneTree
## Teste v21 SOMENTE LAN: sem servidor URL/login/painel online.
## godot --headless --path . -s tests/test_sem_servidor_v21.gd

var falhas := 0

func check(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		print("FALHOU ", msg)

func _init() -> void:
	# arquivos/codigo do servidor fora do jogo
	check(not FileAccess.file_exists("res://online.gd"),
		"online.gd removido")
	var main_txt := FileAccess.get_file_as_string("res://main.gd")
	for proibido in ["servidor_url", "URL do servidor", "online.gd",
			"BtnOnline", "online_token", "_abrir_login_online",
			"_abrir_painel_online", "Chat Global"]:
		check(not main_txt.contains(proibido),
			"main.gd sem '%s'" % proibido)
	var LanScript := load("res://lan.gd")
	check(LanScript.tint_roupa({}) == Color.WHITE, "tint sem roupa = branco")
	check(LanScript.cor_de_hex("ff0000") == Color(1, 0, 0), "cor_de_hex")
	check(LanScript.tint_roupa({"cor_roupa": "b03a2e"}) != Color.WHITE,
		"tint com roupa muda a cor")
	# main sobe direto (sem tela de login), LAN e o unico multiplayer
	var save_path := ProjectSettings.globalize_path(
		"user://h4miragem_godot_save_1024.json")
	DirAccess.remove_absolute(save_path)
	var jogo = load("res://main.tscn").instantiate()
	root.add_child(jogo)
	for i in 120:
		await process_frame
		if jogo.pronto:
			break
	check(jogo.pronto, "main pronto direto, sem login")
	check(jogo.lan != null and jogo.lan_overlay != null, "LAN integrado")
	check(not jogo.cfg.has("servidor_url")
		and not jogo.cfg.has("online_token")
		and not jogo.cfg.has("online_personagem"),
		"cfg sem servidor/token/personagem")
	check(jogo.find_child("BtnOnline", true, false) == null,
		"sem botao Online na HUD")
	check(jogo.find_child("BtnLan", true, false) != null,
		"botao Mundo LAN na HUD")
	check(jogo.chat_input.placeholder_text.contains("LAN"),
		"chat e LAN, nao global")
	# perfil LAN abre com dados locais (sem servidor)
	jogo.lan.transporte_teste = true
	(jogo.lan_campos["nome"] as LineEdit).text = "Mundo do Felipe"
	jogo._criar_mundo_lan()
	check(jogo.lan.ativo, "criar mundo LAN pelo painel")
	var remoto: Dictionary = LanScript.normalizar_remoto({
		"id": "amigo1", "nick": "Amigo", "classe": "mago", "nivel": 9,
		"x": jogo.p_pos.x + 1.0, "y": jogo.p_pos.y, "z": jogo.andar,
		"hp": 80, "hp_max": 100, "roupa": {"cor_roupa": "2e6e8a"}})
	jogo.lan.jogadores_remotos = [remoto]
	check(jogo._remoto_por_id("amigo1").get("nick", "") == "Amigo",
		"remoto LAN achado por id")
	jogo._abrir_perfil(remoto)
	check(jogo.perfil_overlay.visible
		and jogo.perfil_texto.text.contains("Amigo")
		and jogo.perfil_texto.text.contains("Mundo LAN"),
		"perfil LAN abre com nick/mundo")
	jogo.perfil_overlay.visible = false
	# chat offline avisa LAN; chat no mundo vai pelo LAN
	jogo._sair_lan()
	jogo._enviar_chat_local("oi")
	check(jogo.chat_log[-1].contains("Mundo LAN"),
		"chat offline aponta pro Mundo LAN")
	jogo.queue_free()
	print("TESTE SEM SERVIDOR V21 ",
		"OK" if falhas == 0 else "FALHOU (%d)" % falhas)
	quit(1 if falhas > 0 else 0)
