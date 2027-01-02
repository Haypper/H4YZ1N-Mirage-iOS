extends SceneTree
## Teste transporte Web do LAN (Xbox WebView2): ponte JS window.H4Lan
## simulada headless — _web=true + transporte_teste=true guarda os cmds
## em cmds_web_teste (sem eval) e os eventos da casca sao injetados
## via _web_evento/_web_processar_eventos. Protocolo/estado iguais ao
## nativo. godot --headless --path . -s tests/test_lan_web.gd

var falhas := 0

func check(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		print("FALHOU ", msg)

func _estado(id: String, nick: String, x: float) -> Dictionary:
	return {"id": id, "nick": nick, "classe": "cavaleiro", "nivel": 5,
		"x": x, "y": 512.5, "z": 7, "hp": 180, "hp_max": 200,
		"roupa": {"cor_roupa": "2e6e8a"}}

func _novo_web(LanScript: GDScript, id: String, nick: String, x: float):
	var lan = LanScript.new()
	root.add_child(lan)
	lan._web = true
	lan.transporte_teste = true
	lan.provedor_estado = func() -> Dictionary: return _estado(id, nick, x)
	return lan

## Cmds guardados ja parseados (cada um era o jsonString do cmd()).
func _cmds(lan) -> Array:
	var saida: Array = []
	for texto in lan.cmds_web_teste:
		var d: Variant = JSON.parse_string(String(texto))
		if d is Dictionary:
			saida.append(d)
	return saida

func _tem_cmd(lan, cmd: String) -> bool:
	return _cmds(lan).any(func(c): return String(c.get("cmd", "")) == cmd)

## Ultimo send p/ id, linha ja parseada ({} se nao houve).
func _ultimo_send(lan, id: int) -> Dictionary:
	var achado := {}
	for c in _cmds(lan):
		if String(c.get("cmd", "")) == "send" and int(c.get("id", -1)) == id:
			var d: Variant = JSON.parse_string(String(c.get("linha", "")))
			achado = d if d is Dictionary else {}
	return achado

func _init() -> void:
	var LanScript := load("res://lan.gd")
	check(not LanScript.new()._web, "headless nao e web (iOS/nativo intacto)")

	# ---- anfitriao web: ips -> criar -> listen/announce ----
	var host = _novo_web(LanScript, "host1", "Felipe", 512.5)
	host._web_processar_eventos('[{"ev":"ips","lista":["192.168.0.20"]}]')
	check(host._ips_web == ["192.168.0.20"], "evento ips vira cache")
	var r: Dictionary = host.criar_mundo("Mundo do Felipe", "pvp")
	check(bool(r.get("ok", false)) and host.ativo and host.sou_anfitriao,
		"criar mundo web")
	check(host.anfitriao_ip == "192.168.0.20",
		"anfitriao_ip vem do cache da casca: " + host.anfitriao_ip)
	check(_tem_cmd(host, "listen"), "cmd listen pra casca")
	host._process(0.1)  # _t_beacon zerado: anuncia
	var announce := {}
	for c in _cmds(host):
		if String(c.get("cmd", "")) == "announce":
			announce = JSON.parse_string(String(c.get("json", "")))
	check(String(announce.get("mundo_id", "")) == host.mundo_id
		and String(announce.get("tipo", "")) == "beacon",
		"cmd announce com beacon json do mundo")
	# erro da casca: avisa, nao derruba o mundo
	var erros_host: Array = []
	host.erro_lan.connect(func(m: String) -> void: erros_host.append(m))
	host._web_evento({"ev": "erro", "msg": "porta ocupada"})
	host._web_evento({"ev": "erro", "msg": "porta ocupada"})
	check(host.ativo and host.ultimo_erro == "porta ocupada"
		and erros_host.size() == 1,
		"erro web avisa 1x (anti-spam) e nao derruba mundo")
	# amigo conecta na casca: conn + data entrar -> bemvindo id>=1
	host._web_evento({"ev": "conn", "id": 3})
	check(host._conexoes.has(3) and host._conexoes[3]["peer"] == null,
		"conn registra conexao peer null")
	var entrar := {"tipo": "entrar", "app": "h4miragem",
		"mundo_id": host.mundo_id, "jogador": _estado("amigo1", "Amigo", 513.5)}
	host._web_evento({"ev": "data", "id": 3, "linha": JSON.stringify(entrar)})
	check(host.jogadores_remotos.size() == 1
		and String(host.jogadores_remotos[0]["nick"]) == "Amigo",
		"anfitriao web ve o amigo")
	var bemvindo := _ultimo_send(host, 3)
	check(String(bemvindo.get("tipo", "")) == "bemvindo"
		and String(bemvindo.get("seu_id", "")) == "amigo1",
		"bemvindo enviado via send id=3")
	# estado + chat do amigo via data
	var chats_host: Array = []
	host.chat_novo.connect(func(m: Array) -> void: chats_host.append_array(m))
	host._web_evento({"ev": "data", "id": 3, "linha": JSON.stringify(
		{"tipo": "estado", "jogador": _estado("amigo1", "Amigo", 520.5)})})
	check((host.jogadores_remotos[0]["pos"] as Vector2).x == 520.5,
		"estado do amigo sincroniza no anfitriao web")
	host._web_evento({"ev": "data", "id": 3, "linha": JSON.stringify(
		{"tipo": "chat", "texto": "oi \"web\"\nquebra",
			"jogador": _estado("amigo1", "Amigo", 520.5)})})
	check(chats_host.any(func(m): return String(m.get("texto", "")) == "oi \"web\"\nquebra"),
		"chat com aspas/quebra chega inteiro")
	# snapshot sai via send id=3
	host.cmds_web_teste.clear()
	host._process(0.25)
	check(String(_ultimo_send(host, 3).get("tipo", "")) == "mundo",
		"snapshot mundo via send id=3")
	# sair do anfitriao: mundo_fechou ANTES do close
	host.cmds_web_teste.clear()
	host.sair()
	var cmds_host := _cmds(host)
	var idx_fechou := -1
	var idx_close := -1
	for i in cmds_host.size():
		if String(cmds_host[i].get("cmd", "")) == "send" \
				and String(_ultimo_send(host, 3).get("tipo", "")) == "mundo_fechou":
			idx_fechou = i
		if String(cmds_host[i].get("cmd", "")) == "close":
			idx_close = i
	check(not host.ativo and idx_fechou >= 0 and idx_close > idx_fechou,
		"sair web: mundo_fechou antes do close")
	# pacote atrasado depois de sair nao ressuscita nada
	host._web_evento({"ev": "data", "id": 3, "linha": JSON.stringify(entrar)})
	check(not host.ativo and host.jogadores_remotos.is_empty(),
		"data atrasado pos-sair ignorado")
	host.queue_free()

	# ---- amigo web: discover/beacon -> connect -> conectado ----
	var amigo = _novo_web(LanScript, "amigo1", "Amigo", 513.5)
	amigo.procurar_mundos()
	var discover_on := _cmds(amigo).any(func(c): return String(c.get("cmd", "")) == "discover" and bool(c.get("ligar", false)))
	check(discover_on, "cmd discover ligar=true")
	amigo.procurar_mundos()
	check(_cmds(amigo).filter(func(c): return String(c.get("cmd", "")) == "discover").size() == 1,
		"discover nao duplica")
	var beacon := {"tipo": "beacon", "app": "h4miragem",
		"mundo_id": "H4-7K2QX9", "nome": "Mundo do Amigo", "modo": "pvp",
		"anfitriao": "Felipe", "jogadores": 1, "porta": 24567}
	amigo._web_processar_eventos(JSON.stringify(
		[{"ev": "beacon", "ip": "192.168.0.20", "json": JSON.stringify(beacon)}]))
	check(amigo.descobertos.size() == 1
		and String(amigo.descobertos[0]["ip"]) == "192.168.0.20",
		"beacon da casca vira mundo descoberto")
	amigo._web_processar_eventos("lixo nao json")
	amigo._web_processar_eventos("{}")
	amigo._web_processar_eventos("")
	check(amigo.descobertos.size() == 1, "drain invalido nao quebra")
	# descoberta expira no drain (visto velho)
	amigo.descobertos[0]["visto"] = Time.get_ticks_msec() / 1000.0 - 10.0
	amigo._web_drenar()
	check(amigo.descobertos.is_empty(), "descoberto velho expira no web")
	amigo.parar_procurar()
	var discover_off := _cmds(amigo).any(func(c): return String(c.get("cmd", "")) == "discover" and not bool(c.get("ligar", true)))
	check(discover_off, "cmd discover ligar=false")
	# entrar: connect -> conectado manda entrar id=0 -> bemvindo/mundo
	amigo.cmds_web_teste.clear()
	var r2: Dictionary = amigo.entrar_mundo("192.168.0.20", "H4-7K2QX9")
	var conectou_cmd := _cmds(amigo).any(func(c): return String(c.get("cmd", "")) == "connect" and String(c.get("ip", "")) == "192.168.0.20")
	check(bool(r2.get("ok", false)) and conectou_cmd,
		"cmd connect com ip do anfitriao")
	check(_ultimo_send(amigo, 0).is_empty(),
		"sem send antes do conectado")
	amigo._web_evento({"ev": "conectado"})
	var pedido := _ultimo_send(amigo, 0)
	check(String(pedido.get("tipo", "")) == "entrar"
		and String(pedido.get("mundo_id", "")) == "H4-7K2QX9",
		"conectado manda entrar via send id=0")
	amigo._web_evento({"ev": "data", "id": 0, "linha": JSON.stringify(
		{"tipo": "bemvindo", "seu_id": "amigo1", "mundo": {
			"nome": "Mundo do Amigo", "id": "H4-7K2QX9", "modo": "pvp",
			"anfitriao": "Felipe", "ip": "192.168.0.20"}})})
	check(amigo.ativo and amigo.mundo_nome == "Mundo do Amigo",
		"bemvindo id=0 entra no mundo")
	amigo._web_evento({"ev": "data", "id": 0, "linha": JSON.stringify(
		{"tipo": "mundo", "mundo_id": "H4-7K2QX9",
			"jogadores": [_estado("host1", "Felipe", 512.5),
				_estado("amigo1", "Amigo", 513.5)], "chat": []})})
	check(amigo.jogadores_remotos.size() == 1
		and String(amigo.jogadores_remotos[0]["nick"]) == "Felipe",
		"snapshot id=0 sincroniza anfitriao")
	amigo.cmds_web_teste.clear()
	amigo._process(0.25)
	check(String(_ultimo_send(amigo, 0).get("tipo", "")) == "estado",
		"estado periodico via send id=0")
	amigo.enviar_chat("oi \"web\" \\ fim")
	check(String(_ultimo_send(amigo, 0).get("texto", "")) == "oi \"web\" \\ fim",
		"chat web escapa aspas/barra no cmd")
	# sair do amigo: sair ANTES do close
	amigo.cmds_web_teste.clear()
	amigo.sair()
	var cmds_amigo := _cmds(amigo)
	var idx_sair := -1
	var idx_close2 := -1
	for i in cmds_amigo.size():
		if String(cmds_amigo[i].get("cmd", "")) == "send":
			idx_sair = i
		if String(cmds_amigo[i].get("cmd", "")) == "close":
			idx_close2 = i
	check(not amigo.ativo
		and String(_ultimo_send(amigo, 0).get("tipo", "")) == "sair"
		and idx_sair >= 0 and idx_close2 > idx_sair,
		"sair web amigo: msg sair antes do close")
	# queda: closed id=0 conectado derruba com erro
	var erros_amigo: Array = []
	amigo.erro_lan.connect(func(m: String) -> void: erros_amigo.append(m))
	amigo.entrar_mundo("192.168.0.20", "H4-7K2QX9")
	amigo._web_evento({"ev": "conectado"})
	amigo._web_evento({"ev": "data", "id": 0, "linha": JSON.stringify(
		{"tipo": "bemvindo", "seu_id": "amigo1", "mundo": {
			"nome": "Mundo do Amigo", "id": "H4-7K2QX9", "modo": "pvp",
			"anfitriao": "Felipe", "ip": "192.168.0.20"}})})
	check(amigo.ativo, "reconectou p/ teste de queda")
	amigo._web_evento({"ev": "closed", "id": 0})
	check(not amigo.ativo and erros_amigo.size() == 1,
		"closed id=0 derruba cliente com erro_lan")
	amigo.queue_free()

	# ---- closed id>=1 no anfitriao tira o amigo ----
	var host2 = _novo_web(LanScript, "host1", "Felipe", 512.5)
	host2.criar_mundo("Mundo Dois", "pve")
	host2._web_evento({"ev": "conn", "id": 1})
	host2._web_evento({"ev": "data", "id": 1, "linha": JSON.stringify(
		{"tipo": "entrar", "app": "h4miragem", "mundo_id": host2.mundo_id,
			"jogador": _estado("amigo1", "Amigo", 513.5)})})
	check(host2.jogadores_remotos.size() == 1, "host2 com amigo")
	host2._web_evento({"ev": "closed", "id": 1})
	check(host2.jogadores_remotos.is_empty() and not host2._conexoes.has(1),
		"closed id>=1 tira amigo do anfitriao")
	host2.sair()
	host2.queue_free()

	print("TESTE LAN WEB ", "OK" if falhas == 0 else "FALHOU (%d)" % falhas)
	quit(1 if falhas > 0 else 0)
