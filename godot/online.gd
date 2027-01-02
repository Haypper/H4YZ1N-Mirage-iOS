extends Node
## H4 Miragem v19 — cliente ONLINE (contrato fixo com o servidor paralelo).
## © H4YZ1N · @xzfelipezs.
##
## Base URL configuravel (cfg["servidor_url"] no save do main.gd);
## "" = offline puro (v18 intacta: nenhuma requisicao sai daqui).
## JSON + Authorization: Bearer <token>. Fila assincrona com UM
## HTTPRequest por vez, callbacks, timeout e dedupe de polling.
## Polling quando entrou no mundo: GET /api/mundo a cada 2s e
## POST /api/posicao a cada 1s (provedor de estado vem do main.gd).
##
## LIMITACAO PvP (contrato atual): nao existe endpoint de dano entre
## jogadores. O cliente marca o alvo remoto e avisa via
## POST /api/chat canal "pvp"; dano/morte/loot autoritativos ficam
## para o servidor futuro — nada e inventado aqui.

signal estado_mudou
signal mundo_atualizado
signal chat_novo(mensagens: Array)

const TIMEOUT_SEG := 8.0
const POLL_MUNDO_SEG := 2.0
const POLL_POSICAO_SEG := 1.0
const MUNDOS := ["pvp", "pve"]
const CLASSES := ["cavaleiro", "arqueiro", "mago", "druida"]
const ESTILOS_ROUPA := ["classico", "capuz", "capa", "armadura", "tunica"]
# paleta de cores da criacao de personagem (hex sem #)
const PALETA_CORES := ["2e2a26", "6b4a2f", "c9a86a", "e8dcc0", "b03a2e",
	"e07a3a", "d9b84a", "3f7a3a", "2e6e8a", "3a4a9a", "7a5aa8",
	"c94f8a", "e8ecec", "5a5f66", "1c1c22", "8a2e4a"]

var base_url := ""            # "" = offline
var token := ""
var usuario := ""
var personagem: Dictionary = {}   # {id, nick, mundo, classe, roupa, ...}
var mundo := ""                   # "pvp" | "pve" | ""
var conectado := false            # entrou no mundo (polling ligado)
var jogadores_remotos: Array = [] # normalizados por parse_mundo()
var chat_remoto: Array = []       # ultimas mensagens do /api/mundo
var eventos_remotos: Array = []
var party_id := ""
var party_membros: Array = []
var ultimo_erro := ""
var provedor_posicao: Callable    # main: () -> {x,y,z,hp,mp,nivel,xp,ouro}
var transporte_teste := false     # teste headless: nao chama HTTP de verdade

var _http: HTTPRequest
var _fila: Array = []             # [{metodo, caminho, payload, cb, tag}]
var _atual: Dictionary = {}
var _ocupado := false
var _t_mundo := 0.0
var _t_posicao := 0.0
var _chat_vistos := {}

func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = TIMEOUT_SEG
	_http.request_completed.connect(_on_request_completed)
	add_child(_http)

func _process(delta: float) -> void:
	if not conectado or base_url == "" or token == "":
		return
	_t_posicao -= delta
	_t_mundo -= delta
	if _t_posicao <= 0.0:
		_t_posicao = POLL_POSICAO_SEG
		if provedor_posicao.is_valid():
			enviar_posicao(provedor_posicao.call())
	if _t_mundo <= 0.0:
		_t_mundo = POLL_MUNDO_SEG
		buscar_mundo()

# ---------- configuracao / estado ----------
func configurar(url: String, tok := "", pers: Dictionary = {}) -> void:
	base_url = normalizar_url(url)
	token = tok
	if not pers.is_empty():
		personagem = pers.duplicate(true)
		mundo = String(personagem.get("mundo", ""))
	estado_mudou.emit()

func logado() -> bool:
	return base_url != "" and token != ""

func meu_id() -> Variant:
	return personagem.get("id", "")

func meu_nick() -> String:
	return String(personagem.get("nick", ""))

func sair() -> void:
	token = ""
	usuario = ""
	personagem = {}
	mundo = ""
	conectado = false
	jogadores_remotos = []
	chat_remoto = []
	eventos_remotos = []
	party_id = ""
	party_membros = []
	_fila.clear()
	estado_mudou.emit()

static func normalizar_url(url: String) -> String:
	var u := url.strip_edges()
	while u.ends_with("/"):
		u = u.substr(0, u.length() - 1)
	return u

# ---------- payloads (puros, testaveis) ----------
static func payload_register(usuario_: String, email: String, senha: String) -> Dictionary:
	return {"usuario": usuario_.strip_edges(), "email": email.strip_edges(),
		"senha": senha}

static func payload_login(usuario_ou_email: String, senha: String) -> Dictionary:
	return {"usuario_ou_email": usuario_ou_email.strip_edges(), "senha": senha}

static func payload_personagem(nick: String, mundo_: String, classe: String,
		roupa: Dictionary) -> Dictionary:
	return {"nick": nick.strip_edges(),
		"mundo": mundo_ if MUNDOS.has(mundo_) else "pve",
		"classe": classe if CLASSES.has(classe) else "cavaleiro",
		"roupa": {"cor_cabelo": String(roupa.get("cor_cabelo", "2e2a26")),
			"cor_roupa": String(roupa.get("cor_roupa", "2e6e8a")),
			"cor_calca": String(roupa.get("cor_calca", "3a3a42")),
			"estilo": String(roupa.get("estilo", "classico"))}}

static func payload_posicao(estado: Dictionary) -> Dictionary:
	return {"x": float(estado.get("x", 0.0)), "y": float(estado.get("y", 0.0)),
		"z": int(estado.get("z", 7)), "hp": int(estado.get("hp", 0)),
		"mp": int(estado.get("mp", 0)), "nivel": int(estado.get("nivel", 1)),
		"xp": int(estado.get("xp", 0)), "ouro": int(estado.get("ouro", 0))}

static func payload_chat(canal: String, texto: String) -> Dictionary:
	return {"canal": canal, "texto": texto.strip_edges()}

static func payload_party_xp(inimigo: String, xp: int, participantes: Array,
		dano: Dictionary) -> Dictionary:
	return {"inimigo": inimigo, "xp": xp, "participantes": participantes,
		"dano": dano}

static func validar_registro(usuario_: String, email: String, senha: String) -> String:
	if usuario_.strip_edges().length() < 3:
		return "Usuario precisa de 3+ letras."
	if not email.contains("@") or not email.contains("."):
		return "Email invalido."
	if senha.length() < 6:
		return "Senha precisa de 6+ caracteres."
	return ""

static func validar_login(usuario_ou_email: String, senha: String) -> String:
	if usuario_ou_email.strip_edges() == "":
		return "Informe usuario ou email."
	if senha == "":
		return "Informe a senha."
	return ""

static func validar_personagem(nick: String, mundo_: String, classe: String) -> String:
	var n := nick.strip_edges()
	if n.length() < 3 or n.length() > 20:
		return "Nick precisa de 3 a 20 caracteres."
	if not MUNDOS.has(mundo_):
		return "Mundo invalido (PvP ou PvE)."
	if not CLASSES.has(classe):
		return "Classe invalida."
	return ""

# ---------- parse de respostas (puro, testavel) ----------
static func parse_resposta(codigo: int, corpo: String) -> Dictionary:
	var dados: Variant = null
	if corpo.strip_edges() != "":
		dados = JSON.parse_string(corpo)
	var ok := codigo >= 200 and codigo < 300
	var erro := ""
	if not ok:
		erro = "HTTP %d" % codigo
		if dados is Dictionary:
			erro = String(dados.get("erro",
				dados.get("motivo", dados.get("mensagem", erro))))
	return {"ok": ok, "status": codigo, "dados": dados, "erro": erro}

static func extrair_token(dados: Variant) -> String:
	if dados is Dictionary:
		for chave in ["token", "access_token", "jwt"]:
			if String(dados.get(chave, "")) != "":
				return String(dados[chave])
	return ""

static func extrair_lista(dados: Variant, chaves: Array) -> Array:
	if dados is Array:
		return dados
	if dados is Dictionary:
		for chave in chaves:
			if dados.get(chave) is Array:
				return dados[chave]
	return []

static func id_str(id: Variant) -> String:
	return str(id)

static func normalizar_jogador(bruto: Dictionary) -> Dictionary:
	var roupa: Dictionary = bruto.get("roupa", {}) \
		if bruto.get("roupa") is Dictionary else {}
	return {"id": bruto.get("id", ""), "nick": String(bruto.get("nick", "?")),
		"classe": String(bruto.get("classe", "")),
		"nivel": int(bruto.get("nivel", 1)),
		"pos": Vector2(float(bruto.get("x", 0.0)), float(bruto.get("y", 0.0))),
		"z": int(bruto.get("z", 7)), "roupa": roupa,
		"guild": String(bruto.get("guild", bruto.get("guilda", ""))),
		"hp": int(bruto.get("hp", -1)), "hp_max": int(bruto.get("hp_max", -1))}

static func parse_mundo(dados: Variant, meu_id_: Variant) -> Dictionary:
	var jogadores: Array = []
	var chat: Array = []
	var eventos: Array = []
	if dados is Dictionary:
		for bruto in extrair_lista(dados, ["online", "jogadores"]):
			if bruto is Dictionary:
				var j := normalizar_jogador(bruto)
				if id_str(j["id"]) != id_str(meu_id_) or id_str(meu_id_) == "":
					jogadores.append(j)
		chat = extrair_lista(dados, ["chat", "mensagens"])
		eventos = extrair_lista(dados, ["eventos"])
	return {"jogadores": jogadores, "chat": chat, "eventos": eventos}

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

## Tint do sprite a partir da roupa: cor da roupa manda, cabelo/calca
## misturam um pouco; clareia rumo ao branco porque tint multiplica o
## sprite (cor pura escureceria demais o personagem).
static func tint_roupa(roupa: Dictionary) -> Color:
	if roupa.is_empty():
		return Color.WHITE
	var cor := cor_de_hex(String(roupa.get("cor_roupa", "ffffff")))
	cor = cor.lerp(cor_de_hex(String(roupa.get("cor_cabelo", "ffffff"))), 0.22)
	cor = cor.lerp(cor_de_hex(String(roupa.get("cor_calca", "ffffff"))), 0.14)
	return cor.lerp(Color.WHITE, 0.38)

static func formatar_chat(msg: Dictionary) -> String:
	var nick := String(msg.get("nick", msg.get("autor", msg.get("usuario", "?"))))
	var canal := String(msg.get("canal", "global"))
	var rotulo := "Global" if canal == "global" else canal.capitalize()
	return "[%s] %s: %s" % [rotulo, nick, String(msg.get("texto", ""))]

## Resumo generico de um item de lista do servidor (casas, leilao etc.)
## p/ as janelas rolaveis: chaves conhecidas primeiro, resto depois.
static func resumir_item(item: Variant) -> String:
	if item is String:
		return item
	if not (item is Dictionary):
		return str(item)
	var preferidas := ["id", "nick", "nome", "titulo", "classe", "nivel",
		"mundo", "preco", "valor", "lance_atual", "dono", "vendedor",
		"remetente", "assunto", "texto", "descricao", "status", "guild",
		"guilda", "membros", "xp", "pontos", "ouro", "quantidade", "qtd",
		"item", "item_id", "desbloqueada", "inicio", "fim", "x", "y", "z"]
	var partes: Array = []
	var usadas := {}
	for chave in preferidas:
		if item.has(chave) and not (item[chave] is Dictionary) \
				and not (item[chave] is Array):
			partes.append("%s: %s" % [chave, str(item[chave])])
			usadas[chave] = true
	for chave in item:
		if usadas.has(chave) or item[chave] is Dictionary \
				or item[chave] is Array:
			continue
		partes.append("%s: %s" % [String(chave), str(item[chave])])
	return " · ".join(partes) if not partes.is_empty() else "(vazio)"

# ---------- fila HTTP (1 request por vez) ----------
func tamanho_fila() -> int:
	return _fila.size() + (1 if _ocupado else 0)

func enfileirar(metodo: String, caminho: String, payload: Dictionary,
		cb: Callable = Callable(), tag := "") -> void:
	if base_url == "":
		ultimo_erro = "sem_servidor"
		if cb.is_valid():
			cb.call({"ok": false, "status": 0, "dados": null,
				"erro": "Servidor nao configurado (offline)."})
		return
	if tag != "":
		# dedupe de polling: ja tem um igual na fila ou em voo, ignora
		if _ocupado and String(_atual.get("tag", "")) == tag:
			return
		for item in _fila:
			if String(item.get("tag", "")) == tag:
				return
	_fila.append({"metodo": metodo, "caminho": caminho, "payload": payload,
		"cb": cb, "tag": tag})
	_despachar()

func _despachar() -> void:
	if _ocupado or _fila.is_empty():
		return
	_atual = _fila.pop_front()
	_ocupado = true
	if transporte_teste:
		return  # teste chama _simular_resposta()
	var metodo := String(_atual["metodo"])
	var url := base_url + String(_atual["caminho"])
	var payload: Dictionary = _atual["payload"]
	var headers := PackedStringArray(["Content-Type: application/json",
		"Accept: application/json"])
	if token != "":
		headers.append("Authorization: Bearer " + token)
	var corpo := ""
	if metodo == "GET":
		if not payload.is_empty():
			var qs: Array = []
			for chave in payload:
				qs.append("%s=%s" % [String(chave).uri_encode(),
					str(payload[chave]).uri_encode()])
			url += ("&" if url.contains("?") else "?") + "&".join(qs)
	else:
		corpo = JSON.stringify(payload)
	var metodo_http := HTTPClient.METHOD_GET if metodo == "GET" \
		else HTTPClient.METHOD_POST
	var err := _http.request(url, headers, metodo_http, corpo)
	if err != OK:
		_concluir({"ok": false, "status": 0, "dados": null,
			"erro": "Nao deu pra chamar o servidor (erro %d)." % err})

func _on_request_completed(result: int, codigo: int, _headers: PackedStringArray,
		corpo: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS:
		var msg := "Sem resposta do servidor"
		if result == HTTPRequest.RESULT_TIMEOUT:
			msg = "Servidor demorou demais (timeout)."
		elif result == HTTPRequest.RESULT_CANT_CONNECT \
				or result == HTTPRequest.RESULT_CANT_RESOLVE:
			msg = "Nao conectou no servidor. Confira a URL."
		_concluir({"ok": false, "status": codigo, "dados": null, "erro": msg})
		return
	_concluir(parse_resposta(codigo, corpo.get_string_from_utf8()))

## So p/ teste headless: completa o request em voo como se o servidor
## tivesse respondido (mesmo caminho do _on_request_completed).
func _simular_resposta(codigo: int, corpo_json: String) -> void:
	_concluir(parse_resposta(codigo, corpo_json))

func _concluir(resultado: Dictionary) -> void:
	var cb: Callable = _atual.get("cb", Callable())
	_atual = {}
	_ocupado = false
	if not bool(resultado.get("ok", false)):
		ultimo_erro = String(resultado.get("erro", "erro"))
	if cb.is_valid():
		cb.call(resultado)
	_despachar()

# ---------- endpoints do contrato ----------
func _com_token(cb: Callable) -> Callable:
	return func(r: Dictionary) -> void:
		if bool(r.get("ok", false)):
			var t := extrair_token(r.get("dados"))
			if t != "":
				token = t
			if r.get("dados") is Dictionary:
				var u: Variant = (r["dados"] as Dictionary).get("usuario", "")
				if u is Dictionary:
					usuario = String(u.get("usuario", u.get("nick", usuario)))
				elif String(u) != "":
					usuario = String(u)
			estado_mudou.emit()
		if cb.is_valid():
			cb.call(r)

func registrar(usuario_: String, email: String, senha: String,
		cb: Callable = Callable()) -> void:
	enfileirar("POST", "/api/register",
		payload_register(usuario_, email, senha), _com_token(cb))

func login(usuario_ou_email: String, senha: String,
		cb: Callable = Callable()) -> void:
	enfileirar("POST", "/api/login",
		payload_login(usuario_ou_email, senha), _com_token(cb))

func me(cb: Callable = Callable()) -> void:
	enfileirar("GET", "/api/me", {}, cb)

func status_servidor(cb: Callable = Callable()) -> void:
	enfileirar("GET", "/api/status", {}, cb)

func listar_personagens(cb: Callable = Callable()) -> void:
	enfileirar("GET", "/api/personagens", {}, cb)

func criar_personagem(nick: String, mundo_: String, classe: String,
		roupa: Dictionary, cb: Callable = Callable()) -> void:
	enfileirar("POST", "/api/personagens",
		payload_personagem(nick, mundo_, classe, roupa), cb)

func entrar(personagem_id: Variant, cb: Callable = Callable()) -> void:
	enfileirar("POST", "/api/entrar", {"personagem_id": personagem_id},
		func(r: Dictionary) -> void:
			if bool(r.get("ok", false)):
				var dados: Variant = r.get("dados")
				if dados is Dictionary:
					var p: Variant = dados.get("personagem", dados)
					if p is Dictionary and p.has("nick"):
						personagem = (p as Dictionary).duplicate(true)
					mundo = String(dados.get("mundo",
						personagem.get("mundo", mundo)))
				if mundo == "":
					mundo = String(personagem.get("mundo", "pve"))
				conectado = true
				_t_mundo = 0.0
				_t_posicao = 0.0
				estado_mudou.emit()
			if cb.is_valid():
				cb.call(r))

func enviar_posicao(estado: Dictionary, cb: Callable = Callable()) -> void:
	enfileirar("POST", "/api/posicao", payload_posicao(estado), cb, "posicao")

func buscar_mundo(cb: Callable = Callable()) -> void:
	var caminho := "/api/mundo?mundo=" + mundo.uri_encode() if mundo != "" \
		else "/api/mundo"
	enfileirar("GET", caminho, {}, func(r: Dictionary) -> void:
		if bool(r.get("ok", false)):
			var parsed := parse_mundo(r.get("dados"), meu_id())
			jogadores_remotos = parsed["jogadores"]
			eventos_remotos = parsed["eventos"]
			_ingerir_chat(parsed["chat"])
			mundo_atualizado.emit()
		if cb.is_valid():
			cb.call(r), "mundo")

func _ingerir_chat(mensagens: Array) -> void:
	var novas: Array = []
	for msg in mensagens:
		if not (msg is Dictionary):
			continue
		var chave := id_str(msg.get("id", "")) if msg.has("id") else \
			"%s|%s|%s" % [String(msg.get("nick", "")),
				String(msg.get("texto", "")),
				str(msg.get("criado_em", msg.get("ts", "")))]
		if _chat_vistos.has(chave):
			continue
		_chat_vistos[chave] = true
		chat_remoto.append(msg)
		novas.append(msg)
	while chat_remoto.size() > 60:
		chat_remoto.remove_at(0)
	if _chat_vistos.size() > 400:
		_chat_vistos.clear()
	if not novas.is_empty():
		chat_novo.emit(novas)

func enviar_chat(canal: String, texto: String,
		cb: Callable = Callable()) -> void:
	enfileirar("POST", "/api/chat", payload_chat(canal, texto), cb)

func amigos_listar(cb: Callable = Callable()) -> void:
	enfileirar("GET", "/api/amigos", {}, cb)

func amigos_adicionar(nick_ou_id: String, cb: Callable = Callable()) -> void:
	enfileirar("POST", "/api/amigos", {"nick_ou_id": nick_ou_id.strip_edges()}, cb)

func amigos_aceitar(nick_ou_id: String, cb: Callable = Callable()) -> void:
	enfileirar("POST", "/api/amigos/aceitar",
		{"nick_ou_id": nick_ou_id.strip_edges()}, cb)

func _com_party(cb: Callable) -> Callable:
	return func(r: Dictionary) -> void:
		if bool(r.get("ok", false)) and r.get("dados") is Dictionary:
			var d: Dictionary = r["dados"]
			var p: Variant = d.get("party", d)
			if p is Dictionary:
				party_id = id_str(p.get("id", party_id))
				if p.get("membros") is Array:
					party_membros = p["membros"]
			estado_mudou.emit()
		if cb.is_valid():
			cb.call(r)

func party_criar(cb: Callable = Callable()) -> void:
	enfileirar("POST", "/api/party/criar", {}, _com_party(cb))

func party_convidar(nick_ou_id: String, cb: Callable = Callable()) -> void:
	enfileirar("POST", "/api/party/convidar",
		{"nick_ou_id": nick_ou_id.strip_edges()}, cb)

func party_aceitar(party_ou_convite: String, cb: Callable = Callable()) -> void:
	enfileirar("POST", "/api/party/aceitar",
		{"party_id": party_ou_convite.strip_edges(),
			"nick_ou_id": party_ou_convite.strip_edges()}, _com_party(cb))

func party_xp(inimigo: String, xp: int, participantes: Array,
		dano: Dictionary, cb: Callable = Callable()) -> void:
	enfileirar("POST", "/api/party/xp",
		payload_party_xp(inimigo, xp, participantes, dano), cb)

func troca_listar(cb: Callable = Callable()) -> void:
	enfileirar("GET", "/api/troca", {}, cb)

func troca_propor(nick_ou_id: String, item_id: String, qtd: int,
		cb: Callable = Callable()) -> void:
	enfileirar("POST", "/api/troca/propor",
		{"nick_ou_id": nick_ou_id.strip_edges(), "item_id": item_id,
			"item": item_id, "qtd": qtd, "quantidade": qtd}, cb)

func troca_aceitar(troca_id: Variant, cb: Callable = Callable()) -> void:
	enfileirar("POST", "/api/troca/aceitar", {"troca_id": troca_id, "id": troca_id}, cb)

func casas_listar(cb: Callable = Callable()) -> void:
	var caminho := "/api/casas?mundo=" + mundo.uri_encode() if mundo != "" \
		else "/api/casas"
	enfileirar("GET", caminho, {}, cb)

## acao: lance|comprar|vender|transferir|permissoes|kick|banir|porta
func casa_acao(casa_id: Variant, acao: String, payload: Dictionary = {},
		cb: Callable = Callable()) -> void:
	enfileirar("POST", "/api/casas/%s/%s" % [id_str(casa_id).uri_encode(), acao],
		payload, cb)

func perfil(jogador_id: Variant, cb: Callable = Callable()) -> void:
	enfileirar("GET", "/api/perfil/" + id_str(jogador_id).uri_encode(), {}, cb)

func reportar(jogador_id: Variant, motivo: String,
		cb: Callable = Callable()) -> void:
	enfileirar("POST", "/api/reportar",
		{"jogador_id": jogador_id, "id": jogador_id, "motivo": motivo}, cb)

func bloquear(jogador_id: Variant, cb: Callable = Callable()) -> void:
	enfileirar("POST", "/api/bloquear",
		{"jogador_id": jogador_id, "id": jogador_id}, cb)

func guildas_listar(cb: Callable = Callable()) -> void:
	enfileirar("GET", "/api/guildas", {}, cb)

func guildas_criar(nome: String, cb: Callable = Callable()) -> void:
	enfileirar("POST", "/api/guildas", {"nome": nome.strip_edges()}, cb)

func guildas_entrar(guilda_id_ou_nome: String,
		cb: Callable = Callable()) -> void:
	enfileirar("POST", "/api/guildas/entrar",
		{"guilda_id": guilda_id_ou_nome.strip_edges(),
			"nome": guilda_id_ou_nome.strip_edges()}, cb)

func leilao_listar(cb: Callable = Callable()) -> void:
	enfileirar("GET", "/api/leilao", {}, cb)

func leilao_criar(item_id: String, qtd: int, preco: int,
		cb: Callable = Callable()) -> void:
	enfileirar("POST", "/api/leilao",
		{"item_id": item_id, "item": item_id, "qtd": qtd,
			"quantidade": qtd, "preco": preco}, cb)

func leilao_comprar(leilao_id: Variant, cb: Callable = Callable()) -> void:
	enfileirar("POST", "/api/leilao/%s/comprar" % id_str(leilao_id).uri_encode(),
		{}, cb)

func correio_listar(cb: Callable = Callable()) -> void:
	enfileirar("GET", "/api/correio", {}, cb)

func correio_enviar(destinatario: String, assunto: String, texto: String,
		cb: Callable = Callable()) -> void:
	enfileirar("POST", "/api/correio",
		{"destinatario": destinatario.strip_edges(),
			"nick_ou_id": destinatario.strip_edges(),
			"assunto": assunto.strip_edges(), "texto": texto.strip_edges()}, cb)

func ranking(cb: Callable = Callable()) -> void:
	enfileirar("GET", "/api/ranking", {}, cb)

func eventos(cb: Callable = Callable()) -> void:
	enfileirar("GET", "/api/eventos", {}, cb)

func conquistas(cb: Callable = Callable()) -> void:
	enfileirar("GET", "/api/conquistas", {}, cb)

func loja_cosmetica(cb: Callable = Callable()) -> void:
	enfileirar("GET", "/api/loja-cosmetica", {}, cb)

func comprar_cosmetico(item_id: String, cb: Callable = Callable()) -> void:
	enfileirar("POST", "/api/loja-cosmetica/comprar", {"item_id": item_id}, cb)

func atacar_pvp(alvo_id: String, cb: Callable = Callable()) -> void:
	enfileirar("POST", "/api/pvp/atacar", {"alvo_id": alvo_id}, cb)
