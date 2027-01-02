extends SceneTree
## Teste v19 ONLINE: unitario do online.gd (payloads, parse, fila,
## tint, estado) + main carrega offline e os fluxos cliente (perfil,
## PvP via canal pvp, chat global, party XP, save) com transporte
## simulado — sem servidor de verdade.
## godot --headless --path . -s tests/test_online_v19.gd

var falhas := 0

func check(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		print("FALHOU ", msg)

func _caminhos(online) -> Array:
	var saida: Array = []
	if not online._atual.is_empty():
		saida.append(String(online._atual["caminho"]))
	for item in online._fila:
		saida.append(String(item["caminho"]))
	return saida

func _payload_de(online, caminho: String) -> Dictionary:
	if not online._atual.is_empty() \
			and String(online._atual["caminho"]) == caminho:
		return online._atual["payload"]
	for item in online._fila:
		if String(item["caminho"]) == caminho:
			return item["payload"]
	return {}

func _init() -> void:
	var OnlineScript := load("res://online.gd")
	# ---- payloads / validacao / parse (puros) ----
	check(OnlineScript.normalizar_url(" https://x.test/ ") == "https://x.test",
		"normalizar_url tira barra final")
	check(OnlineScript.payload_register(" felipe ", "a@b.com", "123456") == {
		"usuario": "felipe", "email": "a@b.com", "senha": "123456"},
		"payload_register")
	check(OnlineScript.payload_login("a@b.com", "s") == {
		"usuario_ou_email": "a@b.com", "senha": "s"}, "payload_login")
	var pp: Dictionary = OnlineScript.payload_personagem("Nick", "pvp",
		"mago", {"cor_roupa": "b03a2e"})
	check(pp["mundo"] == "pvp" and pp["classe"] == "mago"
		and pp["roupa"]["cor_roupa"] == "b03a2e"
		and pp["roupa"].has("cor_cabelo") and pp["roupa"].has("estilo"),
		"payload_personagem com roupa completa")
	check(OnlineScript.payload_personagem("Nick", "xx", "yy", {})["mundo"] == "pve",
		"mundo invalido cai pra pve")
	var pos: Dictionary = OnlineScript.payload_posicao(
		{"x": 1.5, "y": 2.5, "z": 8, "hp": 10, "mp": 5, "nivel": 3,
		"xp": 99, "ouro": 7})
	check(pos == {"x": 1.5, "y": 2.5, "z": 8, "hp": 10, "mp": 5,
		"nivel": 3, "xp": 99, "ouro": 7}, "payload_posicao")
	check(OnlineScript.validar_registro("ab", "sem-arroba", "123") != "",
		"validar_registro pega usuario/email/senha ruins")
	check(OnlineScript.validar_registro("felipe", "a@b.com", "123456") == "",
		"validar_registro ok")
	check(OnlineScript.validar_personagem("Al", "pvp", "mago") != "",
		"nick curto recusado")
	var ok_resp: Dictionary = OnlineScript.parse_resposta(200, '{"token":"abc"}')
	check(ok_resp["ok"] and OnlineScript.extrair_token(ok_resp["dados"]) == "abc",
		"parse_resposta ok + token")
	var erro_resp: Dictionary = OnlineScript.parse_resposta(401,
		'{"erro":"senha errada"}')
	check(not erro_resp["ok"] and erro_resp["erro"] == "senha errada",
		"parse_resposta erro do servidor")
	check(OnlineScript.cor_de_hex("ff0000") == Color(1, 0, 0), "cor_de_hex")
	check(OnlineScript.cor_de_hex("zz") == Color.WHITE, "cor invalida = branco")
	var tint_vermelho: Color = OnlineScript.tint_roupa(
		{"cor_roupa": "b03a2e", "cor_cabelo": "2e2a26", "cor_calca": "3a3a42"})
	var tint_azul: Color = OnlineScript.tint_roupa(
		{"cor_roupa": "2e6e8a", "cor_cabelo": "2e2a26", "cor_calca": "3a3a42"})
	check(tint_vermelho.r > tint_vermelho.b and tint_azul.b > tint_azul.r,
		"tint_roupa segue a cor da roupa")
	check(OnlineScript.tint_roupa({}) == Color.WHITE, "sem roupa = sem tint")
	var mundo_parse: Dictionary = OnlineScript.parse_mundo({
		"online": [
			{"id": 1, "nick": "Eu", "x": 10, "y": 10, "z": 7},
			{"id": 2, "nick": "Outro", "classe": "mago", "nivel": 9,
				"x": 12.5, "y": 11, "z": 7, "guild": "H4",
				"roupa": {"cor_roupa": "b03a2e"}}],
		"chat": [{"id": 5, "nick": "Outro", "canal": "global", "texto": "oi"}],
		"eventos": [{"nome": "Invasao"}]}, 1)
	check(mundo_parse["jogadores"].size() == 1
		and mundo_parse["jogadores"][0]["nick"] == "Outro"
		and mundo_parse["jogadores"][0]["pos"] == Vector2(12.5, 11),
		"parse_mundo exclui o proprio jogador e normaliza pos")
	check(OnlineScript.formatar_chat(mundo_parse["chat"][0]) == "[Global] Outro: oi",
		"formatar_chat")
	check(OnlineScript.resumir_item({"id": 3, "nome": "Casa", "preco": 900})
		.contains("preco: 900"), "resumir_item")

	# ---- fila assincrona (1 por vez, dedupe, ordem, callbacks) ----
	var online = OnlineScript.new()
	root.add_child(online)
	await process_frame
	online.transporte_teste = true
	var sem_servidor := {"chamou": false}
	online.enfileirar("GET", "/api/status", {}, func(_r: Dictionary) -> void:
		sem_servidor["chamou"] = true)
	check(sem_servidor["chamou"], "sem URL = offline, callback de erro na hora")
	online.configurar("https://servidor.test/")
	check(online.base_url == "https://servidor.test", "configurar normaliza URL")
	var ordem: Array = []
	online.login("felipe", "123456", func(_r: Dictionary) -> void:
		ordem.append("login"))
	online.buscar_mundo(func(_r: Dictionary) -> void: ordem.append("mundo"))
	online.buscar_mundo()  # dedupe: ja tem mundo na fila
	online.enviar_posicao({"x": 1, "y": 2, "z": 7})
	online.enviar_posicao({"x": 3, "y": 4, "z": 7})  # dedupe posicao
	check(online.tamanho_fila() == 3,
		"fila com dedupe de polling, veio %d" % online.tamanho_fila())
	online._simular_resposta(200, '{"token":"tok123","usuario":{"usuario":"felipe"}}')
	check(online.token == "tok123" and online.usuario == "felipe",
		"login guarda token/usuario")
	online._simular_resposta(200, JSON.stringify({
		"online": [{"id": 2, "nick": "Outro", "x": 12, "y": 11, "z": 7}],
		"chat": [{"id": 5, "nick": "Outro", "canal": "global", "texto": "oi"}],
		"eventos": []}))
	check(online.jogadores_remotos.size() == 1
		and online.chat_remoto.size() == 1, "mundo popula remotos + chat")
	online._simular_resposta(200, '{"ok":true}')
	check(ordem == ["login", "mundo"], "callbacks na ordem da fila")
	# chat repetido no polling nao duplica
	online.buscar_mundo()
	online._simular_resposta(200, JSON.stringify({
		"online": [], "chat": [{"id": 5, "nick": "Outro",
			"canal": "global", "texto": "oi"}], "eventos": []}))
	check(online.chat_remoto.size() == 1, "chat do polling nao duplica")
	# entrar no mundo liga polling/estado
	online.personagem = {"id": 1, "nick": "Eu", "mundo": "pvp",
		"classe": "cavaleiro", "roupa": {"cor_roupa": "2e6e8a"}}
	online.entrar(1)
	check(_payload_de(online, "/api/entrar") == {"personagem_id": 1},
		"payload entrar")
	online._simular_resposta(200, '{"ok":true,"mundo":"pvp"}')
	check(online.conectado and online.mundo == "pvp", "entrar conecta no mundo")
	online.conectado = false  # nao poluir o resto do teste com polling
	online.queue_free()

	# ---- main carrega offline (headless: sem tela de login) ----
	var save_path := ProjectSettings.globalize_path(
		"user://h4miragem_godot_save_1024.json")
	DirAccess.remove_absolute(save_path)
	var jogo = load("res://main.tscn").instantiate()
	root.add_child(jogo)
	for i in 12:
		await process_frame
	check(jogo.pronto, "main pronto com online integrado")
	check(jogo.online != null and not jogo.online.conectado
		and jogo.online.base_url == "", "offline por padrao (v18 intacta)")
	check(not jogo.online_overlay.visible,
		"tela de login nao abre em teste/headless")
	check(jogo.cfg.has("servidor_url") and jogo.cfg.has("online_token")
		and jogo.cfg.has("online_personagem"), "cfg guarda servidor/token/personagem")
	check(jogo.chat_input != null, "campo de chat global no HUD")
	jogo._abrir_painel_online("amigos")
	check(jogo.painel_online_overlay.visible, "painel online abre offline")
	jogo.painel_online_overlay.visible = false

	# ---- fluxos com servidor simulado ----
	jogo.online.transporte_teste = true
	jogo.online.configurar("https://servidor.test", "tok",
		{"id": 1, "nick": "Eu", "mundo": "pvp", "classe": "cavaleiro",
			"roupa": {"cor_roupa": "2e6e8a", "cor_cabelo": "2e2a26",
				"cor_calca": "3a3a42", "estilo": "capa"}})
	jogo.online.conectado = true
	jogo.online.mundo = "pvp"
	jogo._aplicar_personagem_online(jogo.online.personagem)
	check(jogo.nick_jogador == "Eu" and jogo.tint_jogador != Color.WHITE,
		"entrar aplica nick + tint da roupa")
	var remoto: Dictionary = OnlineScript.normalizar_jogador(
		{"id": 2, "nick": "Rival", "classe": "mago", "nivel": 9,
			"x": jogo.p_pos.x + 1.0, "y": jogo.p_pos.y, "z": jogo.andar,
			"guild": "H4", "roupa": {"cor_roupa": "b03a2e"}})
	jogo.online.jogadores_remotos = [remoto]
	check(jogo._remoto_no_toque(remoto["pos"]).get("nick", "") == "Rival",
		"toque acha jogador remoto perto")
	jogo._abrir_perfil(remoto)
	check(jogo.perfil_overlay.visible
		and jogo.perfil_texto.text.contains("Rival")
		and jogo.perfil_texto.text.contains("#2"), "perfil abre com nick/id")
	jogo.perfil_overlay.visible = false
	# PvP: atacar remoto manda canal pvp (sem endpoint de dano inventado)
	jogo.alvo_remoto = remoto
	jogo.acao_cd = 0.0
	jogo._attack()
	var payload_pvp: Dictionary = _payload_de(jogo.online, "/api/pvp/atacar")
	check(str(payload_pvp.get("alvo_id", "")) != "",
		"ataque PvP vai pro endpoint autoritativo")
	# PvE: sem ataque a jogador
	jogo.online.mundo = "pve"
	jogo.acao_cd = 0.0
	var antes_pve := _caminhos(jogo.online).count("/api/chat")
	jogo._attack()
	check(_caminhos(jogo.online).count("/api/chat") == antes_pve
		and jogo.alvo_remoto.is_empty(), "PvE nao ataca jogador")
	jogo.online.mundo = "pvp"
	# chat global pelo campo existente
	jogo._enviar_chat_local("ola mundo")
	var achou_global := false
	var itens: Array = [jogo.online._atual] + jogo.online._fila
	for item in itens:
		if item is Dictionary and String(item.get("caminho", "")) == "/api/chat" \
				and String(item["payload"].get("canal", "")) == "global" \
				and String(item["payload"].get("texto", "")) == "ola mundo":
			achou_global = true
	check(achou_global, "chat global envia pelo /api/chat canal global")
	# party XP compartilhado ao matar com party online
	jogo.online.party_id = "p1"
	jogo.dano_por_uid[77] = 42
	jogo._party_xp_online({"uid": 77, "nome": "Lobo", "xp": 30})
	var payload_xp: Dictionary = _payload_de(jogo.online, "/api/party/xp")
	check(payload_xp.get("inimigo", "") == "Lobo"
		and int(payload_xp.get("xp", 0)) == 30
		and (payload_xp.get("participantes", []) as Array).has(2)
		and int(payload_xp.get("dano", {}).get("1", 0)) == 42,
		"party XP com participantes perto + dano no mesmo inimigo")
	# painel logado renderiza aba com campos (casas = acoes completas)
	jogo._abrir_painel_online("casas")
	check(jogo.painel_online_overlay.visible
		and jogo.painel_campos.has("casa_valor"), "aba casas renderiza")
	jogo.painel_online_overlay.visible = false
	# save guarda servidor_url/token/personagem
	jogo._salvar_online_cfg()
	var dados: Variant = JSON.parse_string(
		FileAccess.get_file_as_string("user://h4miragem_godot_save_1024.json"))
	check(dados is Dictionary and dados.get("config", {}).get("servidor_url", "")
		== "https://servidor.test"
		and dados["config"].get("online_token", "") == "tok"
		and dados["config"].get("online_personagem", {}).get("nick", "") == "Eu",
		"save guarda servidor_url/token/personagem")
	jogo.online.conectado = false
	DirAccess.remove_absolute(save_path)
	print("TESTE ONLINE V19 ", "OK" if falhas == 0 else "FALHOU (%d)" % falhas)
	quit(1 if falhas > 0 else 0)
