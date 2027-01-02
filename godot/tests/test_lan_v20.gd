extends SceneTree
## Teste v20 LAN: criar mundo nome/ID/modo, amigo entra via UDP real
## (127.0.0.1), sincroniza jogador/chat, PvP valida modo/distancia,
## ID errado recusado, descoberta por beacon (pacote simulado) e
## main abre a tela LAN. godot --headless --path . -s tests/test_lan_v20.gd

var falhas := 0

func check(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		print("FALHOU ", msg)

func _estado(id: String, nick: String, x: float) -> Dictionary:
	return {"id": id, "nick": nick, "classe": "cavaleiro", "nivel": 5,
		"x": x, "y": 512.5, "z": 7, "hp": 180, "hp_max": 200,
		"roupa": {"cor_roupa": "2e6e8a"}}

func _init() -> void:
	var LanScript := load("res://lan.gd")
	# ---- puros ----
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var id1: String = LanScript.gerar_id_mundo(rng)
	check(id1.begins_with("H4-") and id1.length() == 9, "ID mundo formato H4-XXXXXX: " + id1)
	check(LanScript.normalizar_id_mundo(" 7k2qx9 ") == "H4-7K2QX9", "normalizar ID sem prefixo")
	check(LanScript.normalizar_id_mundo("h4-7k2qx9") == "H4-7K2QX9", "normalizar ID com prefixo")
	check(LanScript.normalizar_id_mundo("ab") == "", "ID curto invalido")
	check(LanScript.validar_nome_mundo("ab") != "", "nome curto invalido")
	check(LanScript.validar_nome_mundo("Mundo do Felipe") == "", "nome ok")
	check(LanScript.eh_beacon({"tipo": "beacon", "app": "h4miragem",
		"mundo_id": "H4-ABC123"}), "beacon reconhecido")
	check(not LanScript.eh_beacon({"tipo": "beacon", "app": "outro",
		"mundo_id": "H4-ABC123"}), "beacon de outro app ignorado")
	check(LanScript.broadcast_de("192.168.0.10") == "192.168.0.255", "broadcast /24")
	# descoberta: beacon registrado vira mundo na lista com IP
	var buscador = LanScript.new()
	root.add_child(buscador)
	check(buscador._registrar_beacon({"tipo": "beacon", "app": "h4miragem",
		"mundo_id": "H4-7K2QX9", "nome": "Mundo do Amigo", "modo": "pvp",
		"anfitriao": "Amigo", "jogadores": 2}, "192.168.0.10")
		and buscador.descobertos.size() == 1
		and String(buscador.descobertos[0]["ip"]) == "192.168.0.10",
		"beacon vira mundo descoberto")
	buscador.queue_free()

	# ---- dois jogadores, UDP real em localhost ----
	var host = LanScript.new()
	var amigo = LanScript.new()
	root.add_child(host)
	root.add_child(amigo)
	host.provedor_estado = func() -> Dictionary: return _estado("host1", "Felipe", 512.5)
	amigo.provedor_estado = func() -> Dictionary: return _estado("amigo1", "Amigo", 513.5)
	var r: Dictionary = host.criar_mundo("Mundo do Felipe", "pvp")
	check(bool(r.get("ok", false)) and host.ativo and host.sou_anfitriao,
		"criar mundo LAN")
	check(host.mundo_nome == "Mundo do Felipe" and host.mundo_modo == "pvp"
		and host.mundo_id.begins_with("H4-"), "nome/ID/modo do mundo")
	# ID errado recusado (pacote direto no host, resposta nao importa)
	var recusado := {"v": false}
	amigo.erro_lan.connect(func(_m: String) -> void: recusado["v"] = true)
	var r2: Dictionary = amigo.entrar_mundo("127.0.0.1", "H4-ZZZZZZ")
	check(bool(r2.get("ok", false)), "tentativa de entrar disparou")
	for i in 30:
		await process_frame
		host._process(0.05)
		amigo._process(0.05)
	check(not amigo.ativo and bool(recusado["v"]), "ID errado recusado pelo anfitriao")
	# ID certo entra
	amigo.entrar_mundo("127.0.0.1", host.mundo_id)
	for i in 60:
		await process_frame
		host._process(0.05)
		amigo._process(0.05)
		if amigo.ativo and host.jogadores_remotos.size() == 1:
			break
	check(amigo.ativo and amigo.mundo_nome == "Mundo do Felipe"
		and amigo.mundo_id == host.mundo_id and amigo.mundo_modo == "pvp",
		"amigo entrou pelo ID")
	check(host.jogadores_remotos.size() == 1
		and String(host.jogadores_remotos[0]["nick"]) == "Amigo",
		"anfitriao ve o amigo")
	# snapshot sincroniza o anfitriao na tela do amigo
	for i in 30:
		await process_frame
		host._process(0.25)
		amigo._process(0.25)
	check(amigo.jogadores_remotos.size() == 1
		and String(amigo.jogadores_remotos[0]["nick"]) == "Felipe"
		and (amigo.jogadores_remotos[0]["pos"] as Vector2) == Vector2(512.5, 512.5),
		"amigo ve o anfitriao sincronizado")
	# chat amigo -> anfitriao e anfitriao -> amigo
	var chats_host: Array = []
	var chats_amigo: Array = []
	host.chat_novo.connect(func(m: Array) -> void: chats_host.append_array(m))
	amigo.chat_novo.connect(func(m: Array) -> void: chats_amigo.append_array(m))
	amigo.enviar_chat("oi pelo LAN")
	for i in 30:
		await process_frame
		host._process(0.25)
		amigo._process(0.25)
	check(chats_host.any(func(m): return String(m.get("texto", "")) == "oi pelo LAN"),
		"chat do amigo chegou no anfitriao")
	host.enviar_chat("bem vindo")
	for i in 30:
		await process_frame
		host._process(0.25)
		amigo._process(0.25)
	check(chats_amigo.any(func(m): return String(m.get("texto", "")) == "bem vindo"),
		"chat do anfitriao chegou no amigo")
	# PvP: amigo bate no anfitriao (perto, modo pvp) -> dano no host
	var dano_host := {"v": 0, "de": ""}
	host.dano_pvp.connect(func(d: int, de: String) -> void:
		dano_host["v"] = d
		dano_host["de"] = de)
	amigo.atacar_pvp("host1", 37)
	for i in 30:
		await process_frame
		host._process(0.05)
		amigo._process(0.05)
	check(int(dano_host["v"]) == 37 and String(dano_host["de"]) == "Amigo",
		"PvP LAN aplicou dano no alvo")
	# anfitriao bate no amigo
	var dano_amigo := {"v": 0}
	amigo.dano_pvp.connect(func(d: int, _de: String) -> void: dano_amigo["v"] = d)
	host.atacar_pvp("amigo1", 21)
	for i in 30:
		await process_frame
		host._process(0.05)
		amigo._process(0.05)
	check(int(dano_amigo["v"]) == 21, "PvP LAN anfitriao -> amigo")
	# sair limpa
	amigo.sair()
	for i in 30:
		await process_frame
		host._process(0.05)
	check(host.jogadores_remotos.is_empty(), "amigo saiu, anfitriao nao ve mais")
	host.sair()
	check(not host.ativo and host.mundo_id == "", "fechar mundo limpa estado")
	host.queue_free()
	amigo.queue_free()

	# ---- main: tela LAN abre, criar pelo botao (transporte teste) ----
	var jogo = load("res://main.tscn").instantiate()
	root.add_child(jogo)
	for i in 120:
		await process_frame
		if jogo.pronto:
			break
	check(jogo.pronto, "main pronto")
	check(jogo.lan != null and jogo.lan_overlay != null, "LAN integrado no main")
	jogo.lan.transporte_teste = true
	jogo._abrir_lan()
	check(jogo.lan_overlay.visible, "tela LAN abre")
	(jogo.lan_campos["nome"] as LineEdit).text = "Mundo do Felipe"
	jogo.lan_modo_sel = "pvp"
	jogo._criar_mundo_lan()
	check(jogo.lan.ativo and jogo.lan.mundo_id.begins_with("H4-")
		and jogo.lan_info.text.contains(jogo.lan.mundo_id),
		"criar pelo painel mostra nome/ID")
	check(String(jogo.cfg.get("lan_mundo_nome", "")) == "Mundo do Felipe",
		"nome do mundo salvo na cfg")
	jogo.lan.descobertos = [{"id": "H4-7K2QX9", "nome": "Mundo do Amigo",
		"modo": "pve", "anfitriao": "Amigo", "jogadores": 2,
		"ip": "192.168.0.10", "visto": 999999999.0}]
	jogo._atualizar_lan_ui()
	check(jogo.lan_lista.get_child_count() >= 1, "lista de mundos descobertos renderiza")
	jogo._sair_lan()
	check(not jogo.lan.ativo, "sair pelo painel")
	jogo.queue_free()
	print("TESTE LAN V20 ", "OK" if falhas == 0 else "FALHOU (%d)" % falhas)
	quit(1 if falhas > 0 else 0)
