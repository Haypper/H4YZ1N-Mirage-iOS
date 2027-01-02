extends SceneTree
## v15: 8 cidades subterraneas (1 por andar z8..z15) com muralha/portoes/
## praca/ruas/casas entraveis + corredor largura 3 ate o hub (531,530).
## godot --headless --path . -s tests/test_subterraneas_v15.gd
var falhas := 0

func check(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		print("FALHOU ", msg)

## BFS 4-direcoes so em tile andavel, dentro do retangulo origem-destino
## + margem. Retorna passos ate o destino, ou -1 se nao alcanca.
func bfs(mapa, origem: Vector3i, destino: Vector3i, margem: int) -> int:
	var x0 := maxi(0, mini(origem.x, destino.x) - margem)
	var x1 := mini(1023, maxi(origem.x, destino.x) + margem)
	var y0 := maxi(0, mini(origem.y, destino.y) - margem)
	var y1 := mini(1023, maxi(origem.y, destino.y) + margem)
	var dist := {Vector2i(origem.x, origem.y): 0}
	var fila: Array[Vector2i] = [Vector2i(origem.x, origem.y)]
	var cabeca := 0
	while cabeca < fila.size():
		var p: Vector2i = fila[cabeca]
		cabeca += 1
		if p.x == destino.x and p.y == destino.y:
			return int(dist[p])
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = p + d
			if q.x < x0 or q.x > x1 or q.y < y0 or q.y > y1 or dist.has(q):
				continue
			if not mapa.andavel(q.x, q.y, origem.z):
				continue
			dist[q] = int(dist[p]) + 1
			fila.append(q)
	return -1

func _init() -> void:
	var mapa = preload("res://mapa1024.gd").new()
	check(mapa.carregar() and mapa.carregado(), "carregar")
	# const exata: 8 cidades, 1 por andar z8..z15, na ordem combinada
	var esperado := [
		["Cidade das Cavernas", 430, 530, 8, 34],
		["Vila da Pedra Funda", 620, 430, 9, 32],
		["Cidade das Masmorras", 512, 620, 10, 34],
		["Porto Sem Sol", 380, 600, 11, 32],
		["Cidade dos Tumulos", 430, 512, 12, 34],
		["Vila de Cristal", 560, 560, 13, 32],
		["Forja do Abismo", 600, 600, 14, 32],
		["Capital do Fundo", 512, 430, 15, 36],
	]
	check(mapa.CIDADES_SUBTERRANEAS.size() == 8,
		"8 cidades subterraneas, veio %d" % mapa.CIDADES_SUBTERRANEAS.size())
	check(mapa.CIDADES.size() == 18, "18 cidades superficie (regressao)")
	for i in esperado.size():
		var c: Array = mapa.CIDADES_SUBTERRANEAS[i]
		var e: Array = esperado[i]
		check(String(c[0]) == String(e[0]) and int(c[1]) == int(e[1])
			and int(c[2]) == int(e[2]) and int(c[3]) == int(e[3])
			and int(c[4]) == int(e[4]), "const exata #%d %s" % [i, e[0]])
	# todas_cidades: 18 + 8 num formato so
	var todas: Array = mapa.todas_cidades()
	check(todas.size() == 26, "todas_cidades 26, veio %d" % todas.size())
	var subs := 0
	for c in todas:
		if bool(c["subterranea"]):
			subs += 1
	check(subs == 8, "todas_cidades 8 subterraneas, veio %d" % subs)

	for c in mapa.CIDADES_SUBTERRANEAS:
		var nome := String(c[0])
		var cx := int(c[1]); var cy := int(c[2])
		var z := int(c[3]); var raio := int(c[4])
		# praca pavimento andavel (centro e anel da praca)
		check(mapa.bioma_em(cx, cy, z) == mapa.T_PAVIMENTO
			and mapa.andavel(cx, cy, z), "praca pavimento " + nome)
		check(mapa.bioma_em(cx, cy + 8, z) == mapa.T_PAVIMENTO
			and mapa.andavel(cx, cy + 8, z), "praca anel " + nome)
		# 4 portoes andaveis (pavimento) nos pontos cardeais da muralha
		for g in [Vector2i(cx + raio, cy), Vector2i(cx - raio, cy),
				Vector2i(cx, cy + raio), Vector2i(cx, cy - raio)]:
			check(mapa.bioma_em(g.x, g.y, z) == mapa.T_PAVIMENTO
				and mapa.andavel(g.x, g.y, z),
				"portao andavel %s em %s" % [nome, g])
		# muralha bloqueia fora do portao (diagonais do anel)
		for m in [Vector2i(cx + int(raio * 0.94), cy + int(raio * 0.34)),
				Vector2i(cx - int(raio * 0.94), cy - int(raio * 0.34))]:
			check(mapa.bioma_em(m.x, m.y, z) == mapa.T_MURALHA
				and not mapa.andavel(m.x, m.y, z),
				"muralha bloqueia %s em %s (veio %s)" % [nome, m,
					mapa.nome_bioma(m.x, m.y, z)])
		# casa entravel SE da praca: lote lx18..24, ly16..20 (px=lx%9, py=ly%8)
		# interior (px3,py2) e porta sul (px3,py4) de madeira andavel,
		# parede oeste (px0,py2) bloqueia; casa_em acha a casa no andar
		check(mapa.bioma_em(cx + 21, cy + 18, z) == mapa.T_MADEIRA
			and mapa.andavel(cx + 21, cy + 18, z), "casa interior " + nome)
		check(mapa.bioma_em(cx + 21, cy + 20, z) == mapa.T_MADEIRA
			and mapa.andavel(cx + 21, cy + 20, z), "casa porta sul " + nome)
		check(mapa.bioma_em(cx + 18, cy + 18, z) == mapa.T_PAREDE
			and not mapa.andavel(cx + 18, cy + 18, z), "casa parede " + nome)
		var casa: Dictionary = mapa.casa_em(cx + 21, cy + 18, z)
		check(String(casa.get("cidade", "")) == nome
			and int(casa.get("z", -1)) == z, "casa_em subsolo " + nome)
		# fora da casa (quintal px8,py2 em lx17) e pavimento
		check(mapa.bioma_em(cx + 17, cy + 18, z) == mapa.T_PAVIMENTO,
			"quintal pavimento " + nome)
		# corredor largura 3: amostra no meio do trecho do eixo do portao
		# (Vila de Cristal desvia por fora: trecho horizontal em y=524)
		var amostra: Vector2i
		var horizontal: bool
		if nome == "Vila de Cristal":
			amostra = Vector2i(545, 524); horizontal = true
		elif absi(531 - cx) >= absi(530 - cy):
			amostra = Vector2i((cx + 531) / 2, cy); horizontal = true
		else:
			amostra = Vector2i(cx, (cy + 530) / 2); horizontal = false
		for t in [-1, 0, 1]:
			var p := amostra + (Vector2i(0, t) if horizontal else Vector2i(t, 0))
			check(mapa.bioma_em(p.x, p.y, z) == mapa.T_PAVIMENTO
				and mapa.andavel(p.x, p.y, z),
				"corredor largura3 %s em %s" % [nome, p])
		# hub andavel no andar e BFS hub -> praca (e praca -> interior casa)
		check(mapa.andavel(531, 530, z), "hub andavel z%d" % z)
		var passos := bfs(mapa, Vector3i(531, 530, z), Vector3i(cx, cy, z), 24)
		check(passos > 0, "BFS hub->praca " + nome)
		var passos_casa := bfs(mapa, Vector3i(cx, cy, z),
			Vector3i(cx + 21, cy + 18, z), 8)
		check(passos_casa > 0, "BFS praca->casa interior " + nome)
		# helper: perto no andar certo, "" longe, nao confunde outro andar
		check(mapa.cidade_subterranea_mais_perto(cx, cy, z) == nome,
			"mais_perto centro " + nome)
		check(mapa.cidade_subterranea_mais_perto(60, 60, z) == "",
			"mais_perto longe vazio z%d" % z)
		var outro_z := z + 1 if z < 15 else 14
		check(mapa.cidade_subterranea_mais_perto(cx, cy, outro_z) != nome,
			"mais_perto outro andar " + nome)
		print(nome, " z", z, " raio ", raio, " BFS hub->praca ", passos,
			" passos, praca->casa ", passos_casa)

	# caminho completo escada de cidade da superficie -> praca subterranea:
	# pouso da escada do Porto do Pantano (829,828) em z8 ate Cidade das
	# Cavernas; pouso da Forja do Vulcao (769,593) em z13 (cristal nao
	# fecha corredor) ate Vila de Cristal
	check(bfs(mapa, Vector3i(829, 828, 8), Vector3i(430, 530, 8), 24) > 0,
		"BFS escada superficie z8 -> Cidade das Cavernas")
	check(bfs(mapa, Vector3i(769, 593, 13), Vector3i(560, 560, 13), 40) > 0,
		"BFS escada superficie z13 -> Vila de Cristal")
	# portais existentes continuam (escada Capital desce/volta, hub z15)
	check(mapa.portal_em(530, 530, 7) == 8, "portal Capital z7->z8")
	check(mapa.portal_em(531, 530, 15) == 14, "portal volta do fundo z15->z14")
	# regressao superficie: praca/spawn Capital pavimento andavel, casa z7
	check(mapa.bioma_em(512, 512, 7) == mapa.T_PAVIMENTO
		and mapa.andavel(512, 512, 7), "regressao praca Capital")
	check(mapa.bioma_em(512, 520, 7) == mapa.T_PAVIMENTO
		and mapa.andavel(512, 528, 7), "regressao spawn Capital")
	check(mapa.cidade_mais_perto(512, 528) == "Capital Miragem",
		"regressao cidade_mais_perto Capital")
	var casa7: Dictionary = mapa.casa_em(512 + 21, 512 + 18)
	check(String(casa7.get("cidade", "")) == "Capital Miragem",
		"regressao casa_em z7 padrao")
	print("cidades: superficie ", mapa.CIDADES.size(), " + subterraneas ",
		mapa.CIDADES_SUBTERRANEAS.size(), " = ", todas.size())
	print("TESTE subterraneas v15: ", "OK" if falhas == 0 else "%d FALHAS" % falhas)
	quit(1 if falhas > 0 else 0)
