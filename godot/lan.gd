extends Node
## H4 Miragem v20 — MUNDO LAN (sem servidor hospedado).
## © H4YZ1N · @xzfelipezs.
##
## Um aparelho CRIA o mundo (nome + ID unico + PvP/PvE) e vira o
## anfitriao na rede local (Wi-Fi de casa / hotspot). O amigo, no
## mesmo Wi-Fi, ve o mundo na lista (descoberta por broadcast UDP)
## ou digita o ID do mundo (+ IP do anfitriao se a descoberta nao
## passar no roteador) e entra.
##
## Protocolo TCP/JSON por linha (jogo) + broadcast UDP (descoberta):
##  - anfitriao anuncia beacon a cada 1s na porta de descoberta
##    {tipo:"beacon", app:"h4miragem", mundo_id, nome, modo,
##     anfitriao, jogadores, porta}
##  - amigo manda {tipo:"entrar", mundo_id, jogador:{...}} e recebe
##    {tipo:"bemvindo", mundo:{...}, seu_id}
##  - amigo manda {tipo:"estado", jogador:{...}} 5x/s; anfitriao
##    responde {tipo:"mundo", jogadores:[...], chat:[...]} 5x/s
##  - chat: {tipo:"chat", texto} -> anfitriao retransmite p/ todos
##  - PvP: {tipo:"pvp", alvo_id, dano} -> anfitriao valida modo/
##    distancia/cooldown e manda {tipo:"pvp_dano", dano, de} ao alvo
##    (o alvo aplica no proprio HP) + {tipo:"pvp_resultado"} ao autor
##  - {tipo:"sair"} ao fechar; presenca expira em 6s sem pacote.
##
## Sem mundo LAN ativo nada sai da rede: offline intacto.
## v21: multiplayer e SOMENTE LAN (servidor URL/login removidos).

signal estado_mudou
signal chat_novo(mensagens: Array)
signal dano_pvp(dano: int, de_nick: String)
signal entrou_mundo(info: Dictionary)
signal erro_lan(msg: String)

const APP := "h4miragem"
const PORTA_JOGO := 24567
const PORTA_DESCOBERTA := 24568
const MAX_JOGADORES := 8
const EXPIRA_SEG := 6.0
const ALFABETO_ID := "ABCDEFGHJKMNPQRSTUVWXYZ23456789"

var ativo := false            # hospedando ou conectado como amigo
var sou_anfitriao := false
var mundo_nome := ""
var mundo_id := ""            # ex.: H4-7K2QX9
var mundo_modo := "pve"       # "pvp" | "pve"
var anfitriao_nick := ""
var anfitriao_ip := ""
var meu_id := ""              # id do meu jogador neste mundo LAN
var jogadores_remotos: Array = []  # {id,nick,classe,nivel,pos,z,roupa,guild,hp,hp_max}
var descobertos: Array = []   # mundos vistos na rede (beacons)
var ultimo_erro := ""
var provedor_estado: Callable # main: () -> {id,nick,classe,nivel,x,y,z,hp,hp_max,roupa}
var transporte_teste := false # teste headless sem socket de verdade

var _servidor: TCPServer      # anfitriao escuta amigos
var _cliente: StreamPeerTCP   # amigo conectado no anfitriao
var _conexoes := {}           # anfitriao: conn_id -> {peer, buffer}
var _prox_conn := 1
var _buffer_cliente := ""
var _entrar_enviado := false
var _desc: PacketPeerUDP      # descoberta (amigo escuta beacons)
var _peers := {}              # anfitriao: id -> {conn_id, jogador, visto}
var _conn_jogador := {}       # anfitriao: conn_id -> jogador id
var _chat_fila: Array = []    # anfitriao: chat p/ retransmitir
var _chat_seq := 0
var _chat_vistos := {}
var _t_beacon := 0.0
var _t_estado := 0.0
var _t_snapshot := 0.0
var _ultimo_pacote := 0.0     # amigo: ultimo snapshot do anfitriao
var _pvp_cd := {}             # anfitriao: autor_id -> tempo do ultimo golpe
var _rng := RandomNumberGenerator.new()
var _conectando := {}         # amigo: {ip, mundo_id, tentativas, t}

func _ready() -> void:
	_rng.randomize()

# ---------- puros / testaveis ----------
static func gerar_id_mundo(rng: RandomNumberGenerator) -> String:
	var s := "H4-"
	for i in 6:
		s += ALFABETO_ID[rng.randi_range(0, ALFABETO_ID.length() - 1)]
	return s

static func normalizar_id_mundo(txt: String) -> String:
	var s := txt.strip_edges().to_upper().replace(" ", "")
	if s.begins_with("H4-"):
		s = s.substr(3)
	elif s.begins_with("H4"):
		s = s.substr(2)
	return "H4-" + s if s.length() >= 4 else ""

static func validar_nome_mundo(nome: String) -> String:
	var n := nome.strip_edges()
	if n.length() < 3 or n.length() > 28:
		return "Nome do mundo precisa de 3 a 28 caracteres."
	return ""

static func eh_beacon(d: Variant) -> bool:
	return d is Dictionary and String(d.get("tipo", "")) == "beacon" \
		and String(d.get("app", "")) == APP \
		and String(d.get("mundo_id", "")) != ""

static func normalizar_remoto(bruto: Dictionary) -> Dictionary:
	var roupa: Dictionary = bruto.get("roupa", {}) \
		if bruto.get("roupa") is Dictionary else {}
	return {"id": String(bruto.get("id", "")),
		"nick": String(bruto.get("nick", "?")),
		"classe": String(bruto.get("classe", "")),
		"nivel": int(bruto.get("nivel", 1)),
		"pos": Vector2(float(bruto.get("x", 0.0)), float(bruto.get("y", 0.0))),
		"z": int(bruto.get("z", 7)), "roupa": roupa, "guild": "LAN",
		"hp": int(bruto.get("hp", -1)), "hp_max": int(bruto.get("hp_max", -1))}

static func cor_de_hex(hex: String) -> Color:
	var s := hex.strip_edges().trim_prefix("#")
	if s.length() == 3:
		s = s[0] + s[0] + s[1] + s[1] + s[2] + s[2]
	if s.length() != 6:
		return Color.WHITE
	for ch in s:
		if not "0123456789abcdefABCDEF".contains(ch):
			return Color.WHITE
	return Color(float(s.substr(0, 2).hex_to_int()) / 255.0,
		float(s.substr(2, 2).hex_to_int()) / 255.0,
		float(s.substr(4, 2).hex_to_int()) / 255.0)

## Tint do sprite a partir da roupa do jogador LAN.
static func tint_roupa(roupa: Dictionary) -> Color:
	if roupa.is_empty():
		return Color.WHITE
	var cor := cor_de_hex(String(roupa.get("cor_roupa", "ffffff")))
	cor = cor.lerp(cor_de_hex(String(roupa.get("cor_cabelo", "ffffff"))), 0.22)
	cor = cor.lerp(cor_de_hex(String(roupa.get("cor_calca", "ffffff"))), 0.14)
	return cor.lerp(Color.WHITE, 0.38)

## IPs locais IPv4 (pra mostrar o IP do anfitriao e montar broadcasts).
static func ips_locais() -> Array:
	var saida: Array = []
	for ip in IP.get_local_addresses():
		var s := String(ip)
		if s.count(".") == 3 and not s.begins_with("127.") \
				and not s.begins_with("169.254."):
			saida.append(s)
	return saida

static func broadcast_de(ip: String) -> String:
	var p := ip.split(".")
	return "%s.%s.%s.255" % [p[0], p[1], p[2]] if p.size() == 4 else ""

# ---------- ciclo de vida ----------
func _abrir_servidor() -> bool:
	_fechar_sockets()
	_servidor = TCPServer.new()
	if _servidor.listen(PORTA_JOGO, "*") != OK:
		ultimo_erro = "Porta LAN %d ocupada (outro mundo aberto neste aparelho?)." % PORTA_JOGO
		_servidor = null
		return false
	return true

func _abrir_cliente(ip: String) -> bool:
	_fechar_sockets()
	_cliente = StreamPeerTCP.new()
	_cliente.set_no_delay(true)
	if _cliente.connect_to_host(ip, PORTA_JOGO) != OK:
		ultimo_erro = "Nao consegui conectar em %s." % ip
		_cliente = null
		return false
	_entrar_enviado = false
	_buffer_cliente = ""
	return true

func _fechar_sockets() -> void:
	if _servidor:
		_servidor.stop()
		_servidor = null
	if _cliente:
		_cliente.disconnect_from_host()
		_cliente = null
	for conn_id in _conexoes:
		(_conexoes[conn_id]["peer"] as StreamPeerTCP).disconnect_from_host()
	_conexoes.clear()
	_conn_jogador.clear()
	if _desc:
		_desc.close()
		_desc = null

func _on_conexao_caiu(conn_id: int) -> void:
	_conexoes.erase(conn_id)
	var id := String(_conn_jogador.get(conn_id, ""))
	_conn_jogador.erase(conn_id)
	if id != "" and _peers.has(id):
		_peers.erase(id)
		_atualizar_remotos_host()
		estado_mudou.emit()

## Cria o mundo LAN: nome + modo; ID unico gerado aqui.
func criar_mundo(nome: String, modo: String) -> Dictionary:
	var erro := validar_nome_mundo(nome)
	if erro != "":
		return {"ok": false, "erro": erro}
	sair()
	sou_anfitriao = true
	mundo_nome = nome.strip_edges()
	mundo_modo = modo if modo in ["pvp", "pve"] else "pve"
	mundo_id = gerar_id_mundo(_rng)
	anfitriao_nick = String(_meu_estado().get("nick", "H4YZ1N"))
	meu_id = String(_meu_estado().get("id", "anfitriao"))
	var ips := ips_locais()
	anfitriao_ip = String(ips[0]) if not ips.is_empty() else ""
	if not transporte_teste and not _abrir_servidor():
		sou_anfitriao = false
		return {"ok": false, "erro": ultimo_erro}
	ativo = true
	_peers.clear()
	_chat_fila.clear()
	_t_beacon = 0.0
	estado_mudou.emit()
	entrou_mundo.emit(info_mundo())
	return {"ok": true, "mundo": info_mundo()}

## Liga a escuta de beacons (lista de mundos na rede).
func procurar_mundos() -> void:
	if transporte_teste or _desc:
		return
	_desc = PacketPeerUDP.new()
	if _desc.bind(PORTA_DESCOBERTA, "*") != OK:
		_desc = null
		ultimo_erro = "Nao consegui escutar a rede local (porta %d)." % PORTA_DESCOBERTA
		erro_lan.emit(ultimo_erro)

func parar_procurar() -> void:
	if _desc:
		_desc.close()
		_desc = null

## Entra num mundo descoberto (ou por IP manual + ID do mundo).
func entrar_mundo(ip: String, id_mundo: String) -> Dictionary:
	var alvo_ip := ip.strip_edges()
	var alvo_id := normalizar_id_mundo(id_mundo)
	if alvo_ip == "":
		return {"ok": false, "erro": "Informe o IP do anfitriao ou toque num mundo da lista."}
	if alvo_id == "":
		return {"ok": false, "erro": "ID do mundo invalido (ex.: H4-7K2QX9)."}
	sair()
	sou_anfitriao = false
	meu_id = String(_meu_estado().get("id", "amigo"))
	_conectando = {"ip": alvo_ip, "mundo_id": alvo_id, "tentativas": 0, "t": 0.0}
	if not transporte_teste and not _abrir_cliente(alvo_ip):
		_conectando = {}
		return {"ok": false, "erro": ultimo_erro}
	return {"ok": true, "conectando": true}

func sair() -> void:
	if ativo and not sou_anfitriao:
		_enviar_anfitriao({"tipo": "sair", "id": meu_id})
	if ativo and sou_anfitriao:
		for id in _peers:
			_enviar_peer(int(_peers[id]["conn_id"]),
				{"tipo": "mundo_fechou", "mundo_id": mundo_id})
	ativo = false
	sou_anfitriao = false
	mundo_nome = ""
	mundo_id = ""
	anfitriao_nick = ""
	anfitriao_ip = ""
	jogadores_remotos = []
	_peers.clear()
	_conectando = {}
	_fechar_sockets()
	estado_mudou.emit()

func info_mundo() -> Dictionary:
	return {"nome": mundo_nome, "id": mundo_id, "modo": mundo_modo,
		"anfitriao": anfitriao_nick, "ip": anfitriao_ip,
		"jogadores": total_jogadores(), "sou_anfitriao": sou_anfitriao}

func total_jogadores() -> int:
	return 1 + jogadores_remotos.size() if ativo else 0

func _meu_estado() -> Dictionary:
	if provedor_estado.is_valid():
		var e: Variant = provedor_estado.call()
		if e is Dictionary:
			return e
	return {"id": "jogador", "nick": "H4YZ1N", "classe": "", "nivel": 1,
		"x": 512.0, "y": 512.0, "z": 7, "hp": 100, "hp_max": 100, "roupa": {}}

# ---------- rede ----------
func _enviar_peer(conn_id: int, dados: Dictionary) -> void:
	if transporte_teste or not _conexoes.has(conn_id):
		return
	var peer := _conexoes[conn_id]["peer"] as StreamPeerTCP
	if peer.get_status() == StreamPeerTCP.STATUS_CONNECTED:
		peer.put_data((JSON.stringify(dados) + "\n").to_utf8_buffer())

func _enviar_anfitriao(dados: Dictionary) -> void:
	if transporte_teste or not _cliente:
		return
	if _cliente.get_status() == StreamPeerTCP.STATUS_CONNECTED:
		_cliente.put_data((JSON.stringify(dados) + "\n").to_utf8_buffer())

func _process(delta: float) -> void:
	_ler_descoberta()
	if not ativo and _conectando.is_empty():
		return
	_ler_jogo()
	if sou_anfitriao and ativo:
		_t_beacon -= delta
		if _t_beacon <= 0.0:
			_t_beacon = 1.0
			_anunciar()
		_t_snapshot -= delta
		if _t_snapshot <= 0.0:
			_t_snapshot = 0.2
			_expirar_peers()
			_enviar_snapshot()
	elif ativo:
		_t_estado -= delta
		if _t_estado <= 0.0:
			_t_estado = 0.2
			_enviar_anfitriao({"tipo": "estado", "jogador": _meu_estado()})
		if Time.get_ticks_msec() / 1000.0 - _ultimo_pacote > EXPIRA_SEG \
				and _ultimo_pacote > 0.0:
			ultimo_erro = "Conexao LAN caiu (anfitriao saiu ou Wi-Fi mudou)."
			erro_lan.emit(ultimo_erro)
			sair()
	elif not _conectando.is_empty():
		_conectando["t"] = float(_conectando["t"]) + delta
		if float(_conectando["t"]) >= 1.0:
			_conectando["t"] = 0.0
			_conectando["tentativas"] = int(_conectando["tentativas"]) + 1
			if int(_conectando["tentativas"]) > 5:
				ultimo_erro = "Mundo nao respondeu. Confira: mesmo Wi-Fi, ID certo e mundo aberto no aparelho do amigo."
				erro_lan.emit(ultimo_erro)
				_conectando = {}
				_fechar_sockets()
				estado_mudou.emit()
			else:
				_enviar_anfitriao({"tipo": "entrar", "app": APP,
					"mundo_id": String(_conectando["mundo_id"]),
					"jogador": _meu_estado()})

func _anunciar() -> void:
	if transporte_teste:
		return
	var beacon := {"tipo": "beacon", "app": APP, "mundo_id": mundo_id,
		"nome": mundo_nome, "modo": mundo_modo, "anfitriao": anfitriao_nick,
		"jogadores": total_jogadores(), "porta": PORTA_JOGO}
	var alvos := {"255.255.255.255": true}
	for ip in ips_locais():
		var b := broadcast_de(String(ip))
		if b != "":
			alvos[b] = true
	var bytes := JSON.stringify(beacon).to_utf8_buffer()
	for alvo in alvos:
		var bc := PacketPeerUDP.new()
		bc.set_broadcast_enabled(true)
		if bc.connect_to_host(String(alvo), PORTA_DESCOBERTA) == OK:
			bc.put_packet(bytes)
		bc.close()

func _ler_descoberta() -> void:
	if not _desc:
		return
	var mudou := false
	while _desc.get_available_packet_count() > 0:
		var bruto := _desc.get_packet()
		var ip := _desc.get_packet_ip()
		var d: Variant = JSON.parse_string(bruto.get_string_from_utf8())
		if _registrar_beacon(d, ip):
			mudou = true
	var agora := Time.get_ticks_msec() / 1000.0
	var antes := descobertos.size()
	descobertos = descobertos.filter(
		func(m): return agora - float(m["visto"]) < 4.0)
	if mudou or descobertos.size() != antes:
		estado_mudou.emit()

## Registra um beacon (rede real e teste usam o mesmo caminho).
func _registrar_beacon(d: Variant, ip: String) -> bool:
	if not eh_beacon(d):
		return false
	if false:
		pass
	var id := String(d["mundo_id"])
	if id == mundo_id:
		return false  # meu proprio mundo
	var item := {"id": id, "nome": String(d.get("nome", "?")),
		"modo": String(d.get("modo", "pve")),
		"anfitriao": String(d.get("anfitriao", "?")),
		"jogadores": int(d.get("jogadores", 1)), "ip": ip,
		"visto": Time.get_ticks_msec() / 1000.0}
	for i in descobertos.size():
		if String(descobertos[i]["id"]) == id:
			descobertos[i] = item
			return true
	descobertos.append(item)
	return true

func _ler_jogo() -> void:
	if transporte_teste:
		return
	if sou_anfitriao and _servidor:
		while _servidor.is_connection_available():
			var peer := _servidor.take_connection()
			peer.set_no_delay(true)
			_conexoes[_prox_conn] = {"peer": peer, "buffer": ""}
			_prox_conn += 1
		for conn_id in _conexoes.keys():
			var c: Dictionary = _conexoes[conn_id]
			var peer := c["peer"] as StreamPeerTCP
			peer.poll()
			if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
				_on_conexao_caiu(int(conn_id))
				continue
			if peer.get_available_bytes() > 0:
				var dados: Array = peer.get_data(peer.get_available_bytes())
				if int(dados[0]) == OK:
					c["buffer"] = String(c["buffer"]) + \
						(dados[1] as PackedByteArray).get_string_from_utf8()
					_conexoes[conn_id] = c
					_processar_linhas(conn_id)
	elif _cliente:
		_cliente.poll()
		var status := _cliente.get_status()
		if status == StreamPeerTCP.STATUS_CONNECTED:
			if not _entrar_enviado and not _conectando.is_empty():
				_entrar_enviado = true
				_enviar_anfitriao({"tipo": "entrar", "app": APP,
					"mundo_id": String(_conectando["mundo_id"]),
					"jogador": _meu_estado()})
			if _cliente.get_available_bytes() > 0:
				var dados: Array = _cliente.get_data(
					_cliente.get_available_bytes())
				if int(dados[0]) == OK:
					_buffer_cliente += \
						(dados[1] as PackedByteArray).get_string_from_utf8()
					_processar_linhas(0)
		elif status == StreamPeerTCP.STATUS_ERROR or \
				(status == StreamPeerTCP.STATUS_NONE and _entrar_enviado):
			if ativo or not _conectando.is_empty():
				ultimo_erro = "Conexao LAN caiu (anfitriao saiu ou Wi-Fi mudou)."
				erro_lan.emit(ultimo_erro)
				sair()

func _processar_linhas(conn_id: int) -> void:
	var buffer := _buffer_cliente if conn_id == 0 \
		else String(_conexoes[conn_id]["buffer"])
	while buffer.contains("\n"):
		var corte := buffer.find("\n")
		var linha := buffer.substr(0, corte)
		buffer = buffer.substr(corte + 1)
		var d: Variant = JSON.parse_string(linha)
		if d is Dictionary:
			_receber(d, "", conn_id)
	if conn_id == 0:
		_buffer_cliente = buffer
	elif _conexoes.has(conn_id):
		_conexoes[conn_id]["buffer"] = buffer

## Entrada unica de pacote (rede real e teste simulado usam a mesma).
func _receber(d: Dictionary, ip: String, conn_id: int) -> void:
	match String(d.get("tipo", "")):
		"entrar":
			if sou_anfitriao:
				_host_entrar(d, conn_id)
		"bemvindo":
			if not sou_anfitriao:
				_amigo_bemvindo(d, ip)
		"recusado":
			if not sou_anfitriao:
				ultimo_erro = String(d.get("erro", "Entrada recusada."))
				erro_lan.emit(ultimo_erro)
				_conectando = {}
				_fechar_sockets()
				estado_mudou.emit()
		"estado":
			if sou_anfitriao:
				_host_estado(d, conn_id)
		"mundo":
			if not sou_anfitriao and ativo:
				_amigo_mundo(d)
		"chat":
			if sou_anfitriao:
				var jog: Dictionary = d.get("jogador", {})
				_host_chat(String(jog.get("nick", "?")),
					String(d.get("texto", "")), String(jog.get("id", "")))
			elif ativo:
				_ingerir_chat(d.get("mensagens", []))
		"pvp":
			if sou_anfitriao:
				_host_pvp(d)
		"pvp_dano":
			if ativo:
				dano_pvp.emit(int(d.get("dano", 0)),
					String(d.get("de", "?")))
		"pvp_resultado":
			pass  # main le o resultado pelo log do snapshot/HP do alvo
		"sair":
			if sou_anfitriao:
				_peers.erase(String(d.get("id", "")))
				_atualizar_remotos_host()
		"mundo_fechou":
			if not sou_anfitriao and ativo:
				ultimo_erro = "O anfitriao fechou o mundo LAN."
				erro_lan.emit(ultimo_erro)
				sair()

func _host_entrar(d: Dictionary, conn_id: int) -> void:
	if String(d.get("app", "")) != APP:
		return
	if normalizar_id_mundo(String(d.get("mundo_id", ""))) != mundo_id:
		_enviar_peer(conn_id, {"tipo": "recusado",
			"erro": "ID do mundo nao confere com este anfitriao."})
		return
	var jog: Dictionary = d.get("jogador", {}) \
		if d.get("jogador") is Dictionary else {}
	var id := String(jog.get("id", ""))
	if id == "" or id == meu_id:
		id = "amigo-%d" % (_peers.size() + 2)
		jog["id"] = id
	if not _peers.has(id) and _peers.size() + 1 >= MAX_JOGADORES:
		_enviar_peer(conn_id, {"tipo": "recusado",
			"erro": "Mundo cheio (%d jogadores)." % MAX_JOGADORES})
		return
	_peers[id] = {"conn_id": conn_id, "jogador": jog,
		"visto": Time.get_ticks_msec() / 1000.0}
	_conn_jogador[conn_id] = id
	_enviar_peer(conn_id, {"tipo": "bemvindo", "seu_id": id,
		"mundo": info_mundo()})
	_host_chat("LAN", "%s entrou no mundo %s (%s)." % [
		String(jog.get("nick", "?")), mundo_nome, mundo_id], "")
	_atualizar_remotos_host()
	estado_mudou.emit()

func _host_estado(d: Dictionary, conn_id: int) -> void:
	var jog: Dictionary = d.get("jogador", {}) \
		if d.get("jogador") is Dictionary else {}
	var id := String(jog.get("id", ""))
	if not _peers.has(id):
		return
	_peers[id] = {"conn_id": conn_id, "jogador": jog,
		"visto": Time.get_ticks_msec() / 1000.0}
	_atualizar_remotos_host()

func _atualizar_remotos_host() -> void:
	jogadores_remotos = []
	for id in _peers:
		jogadores_remotos.append(
			normalizar_remoto(_peers[id]["jogador"]))

func _expirar_peers() -> void:
	var agora := Time.get_ticks_msec() / 1000.0
	var saiu: Array = []
	for id in _peers:
		if agora - float(_peers[id]["visto"]) > EXPIRA_SEG:
			saiu.append(id)
	for id in saiu:
		_peers.erase(id)
	if not saiu.is_empty():
		_atualizar_remotos_host()
		estado_mudou.emit()

func _todos_jogadores() -> Array:
	var lista: Array = [_meu_estado()]
	for id in _peers:
		lista.append(_peers[id]["jogador"])
	return lista

func _enviar_snapshot() -> void:
	var pacote := {"tipo": "mundo", "mundo_id": mundo_id,
		"jogadores": _todos_jogadores(), "chat": _chat_fila}
	for id in _peers:
		_enviar_peer(int(_peers[id]["conn_id"]), pacote)
	_chat_fila = []

func _host_chat(nick: String, texto: String, autor_id: String) -> void:
	var t := texto.strip_edges()
	if t == "":
		return
	_chat_seq += 1
	var msg := {"id": _chat_seq, "nick": nick, "canal": "lan",
		"texto": t, "autor_id": autor_id}
	_chat_fila.append(msg)
	_ingerir_chat([msg])

func _ingerir_chat(mensagens: Array) -> void:
	var novas: Array = []
	for msg in mensagens:
		if msg is Dictionary and not _chat_vistos.has(int(msg.get("id", -1))):
			_chat_vistos[int(msg["id"])] = true
			novas.append(msg)
	if not novas.is_empty():
		chat_novo.emit(novas)

func _amigo_bemvindo(d: Dictionary, ip: String) -> void:
	var info: Dictionary = d.get("mundo", {}) \
		if d.get("mundo") is Dictionary else {}
	mundo_nome = String(info.get("nome", "Mundo LAN"))
	mundo_id = String(info.get("id", ""))
	mundo_modo = String(info.get("modo", "pve"))
	anfitriao_nick = String(info.get("anfitriao", "?"))
	anfitriao_ip = String(_conectando.get("ip", ip))
	meu_id = String(d.get("seu_id", meu_id))
	_conectando = {}
	ativo = true
	_ultimo_pacote = Time.get_ticks_msec() / 1000.0
	estado_mudou.emit()
	entrou_mundo.emit(info_mundo())

func _amigo_mundo(d: Dictionary) -> void:
	_ultimo_pacote = Time.get_ticks_msec() / 1000.0
	jogadores_remotos = []
	for bruto in d.get("jogadores", []):
		if bruto is Dictionary and String(bruto.get("id", "")) != meu_id:
			jogadores_remotos.append(normalizar_remoto(bruto))
	_ingerir_chat(d.get("chat", []))

# ---------- acoes do main ----------
func enviar_chat(texto: String) -> void:
	if not ativo:
		return
	var eu := _meu_estado()
	if sou_anfitriao:
		_host_chat(String(eu.get("nick", "?")), texto, meu_id)
	else:
		_enviar_anfitriao({"tipo": "chat", "texto": texto, "jogador": eu})

## PvP LAN: anfitriao valida; dano cai no aparelho do alvo.
func atacar_pvp(alvo_id: String, dano: int) -> void:
	if not ativo or mundo_modo != "pvp":
		return
	var pedido := {"tipo": "pvp", "alvo_id": alvo_id,
		"dano": clampi(dano, 1, 999), "jogador": _meu_estado()}
	if sou_anfitriao:
		_host_pvp(pedido)
	else:
		_enviar_anfitriao(pedido)

func _host_pvp(d: Dictionary) -> void:
	if mundo_modo != "pvp":
		return
	var autor: Dictionary = d.get("jogador", {}) \
		if d.get("jogador") is Dictionary else {}
	var autor_id := String(autor.get("id", ""))
	var alvo_id := String(d.get("alvo_id", ""))
	var agora := Time.get_ticks_msec() / 1000.0
	if agora - float(_pvp_cd.get(autor_id, -9.0)) < 0.8:
		return
	# distancia/z conferidos com o estado que o anfitriao conhece
	var pos_autor := Vector2(float(autor.get("x", 0)), float(autor.get("y", 0)))
	var alvo: Dictionary = {}
	if alvo_id == meu_id:
		alvo = _meu_estado()
	elif _peers.has(alvo_id):
		alvo = _peers[alvo_id]["jogador"]
	if alvo.is_empty() or int(alvo.get("z", 7)) != int(autor.get("z", 7)):
		return
	if pos_autor.distance_to(Vector2(float(alvo.get("x", 0)),
			float(alvo.get("y", 0)))) > 2.6:
		return
	_pvp_cd[autor_id] = agora
	var dano := clampi(int(d.get("dano", 1)), 1, 999)
	var pacote := {"tipo": "pvp_dano", "dano": dano,
		"de": String(autor.get("nick", "?"))}
	if alvo_id == meu_id:
		dano_pvp.emit(dano, String(autor.get("nick", "?")))
	elif _peers.has(alvo_id):
		_enviar_peer(int(_peers[alvo_id]["conn_id"]), pacote)
