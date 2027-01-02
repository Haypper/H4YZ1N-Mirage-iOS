extends SceneTree
## v15: catalogo grande gerado (1.978 itens), 8 cidades subterraneas
## z8-z15 (+24 NPCs = 66, +16 quests = 63), slots novos de equipamento,
## usar_item de todos os tipos novos, loot gerado e save roundtrip.
## godot --headless --path . -s tests/test_catalogo_sub_v15.gd

var falhas := 0

func check(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		print("FALHOU ", msg)

func _init() -> void:
	var Sis = preload("res://sistemas1024.gd")

	# ---- contagens exatas por categoria ----
	var esperado := {"armas": 536, "armaduras": 166, "capacetes": 144,
		"escudos_livros": 117, "botas": 69, "calcas": 68, "aneis": 58,
		"produtos_criatura": 120, "comidas": 80, "bebidas": 60,
		"ferramentas": 80, "chaves": 60, "itens_quest": 80,
		"decoracao": 100, "addons": 60, "imbuements": 80,
		"livros_papeis": 100}
	var contagem: Dictionary = Sis.catalogo_contagem()
	check(contagem.size() == esperado.size(), "17 categorias no catalogo")
	var total := 0
	for categoria in esperado.keys():
		check(int(contagem.get(categoria, -1)) == int(esperado[categoria]),
			"contagem %s = %d, veio %s" % [categoria,
				int(esperado[categoria]), str(contagem.get(categoria))])
		total += int(esperado[categoria])
	check(total == 1978, "total gerado 1978")

	# ---- nomes unicos por categoria + amostras de cada categoria ----
	var tipos_esperados := {
		"armas": ["arma_espada", "arma_machado", "arma_clava",
			"arma_distancia", "arma_magia"],
		"armaduras": ["armadura"], "capacetes": ["capacete"],
		"escudos_livros": ["escudo", "livro_magia"], "botas": ["bota"],
		"calcas": ["calca"], "aneis": ["anel"],
		"produtos_criatura": ["loot"], "comidas": ["comida"],
		"bebidas": ["bebida"], "ferramentas": ["ferramenta"],
		"chaves": ["chave"], "itens_quest": ["quest"],
		"decoracao": ["decoracao"], "addons": ["addon"],
		"imbuements": ["imbuement"], "livros_papeis": ["livro", "papel"]}
	for categoria in esperado.keys():
		var nomes := {}
		var qtd := int(esperado[categoria])
		for i in qtd:
			var id: String = Sis.catalogo_id(String(categoria), i)
			check(id != "" and Sis.item_existe(id), "existe " + id)
			var nome: String = Sis.nome_item(id)
			check(not nomes.has(nome), "nome unico %s: %s" % [categoria, nome])
			nomes[nome] = true
		check(nomes.size() == qtd, "nomes unicos %s (%d)" % [categoria, nomes.size()])
		for i in [0, qtd / 2, qtd - 1]:
			var id2: String = Sis.catalogo_id(String(categoria), int(i))
			var d: Dictionary = Sis.item_def(id2)
			check(not d.is_empty() and int(d["preco"]) > 0
				and float(d["peso"]) > 0.0 and int(d["empilha"]) >= 1,
				"amostra valida " + id2)
			check((tipos_esperados[categoria] as Array).has(String(d["tipo"])),
				"tipo da amostra %s = %s" % [id2, String(d["tipo"])])
			check(Sis.preco_compra(id2) == int(d["preco"])
				and Sis.preco_venda(id2) > 0, "precos " + id2)
		# stats/preco escalam com o indice
		var primeiro: Dictionary = Sis.item_def(Sis.catalogo_id(String(categoria), 0))
		var ultimo: Dictionary = Sis.item_def(Sis.catalogo_id(String(categoria), qtd - 1))
		check(int(ultimo["preco"]) > int(primeiro["preco"]),
			"preco escala " + String(categoria))
		check(int(ultimo["tier"]) == 9 and int(primeiro["tier"]) == 0,
			"tier 0..9 " + String(categoria))
	check(Sis.item_def("cat_arma_535")["tipo"] != null
		and Sis.item_existe("cat_arma_000") and Sis.item_existe("cat_arma_535"),
		"ids cat_arma_000..535")
	check(not Sis.item_existe("cat_arma_536")
		and not Sis.item_existe("cat_arma_53")
		and not Sis.item_existe("cat_naoexiste_000")
		and Sis.item_def("item_que_nao_existe").is_empty(),
		"id gerado invalido nao existe")
	check(int(Sis.item_def("cat_arma_535")["ataque"])
		> int(Sis.item_def("cat_arma_000")["ataque"]), "ataque de arma escala")
	check(int(Sis.item_def("cat_armadura_165")["defesa"])
		> int(Sis.item_def("cat_armadura_000")["defesa"]), "defesa de armadura escala")

	# ---- cidades subterraneas: NPCs/quests/totais ----
	var sis = Sis.new()
	var sub := [["Cidade das Cavernas", 8], ["Vila da Pedra Funda", 9],
		["Cidade das Masmorras", 10], ["Porto Sem Sol", 11],
		["Cidade dos Tumulos", 12], ["Vila de Cristal", 13],
		["Forja do Abismo", 14], ["Capital do Fundo", 15]]
	check(Sis.CIDADES.size() == 26, "26 cidades, veio %d" % Sis.CIDADES.size())
	check(Sis.NPCS.size() == 66, "66 NPCs, veio %d" % Sis.NPCS.size())
	check(Sis.QUESTS.size() == 63, "63 quests, veio %d" % Sis.QUESTS.size())
	for cidade in sub:
		var nome_cidade := String(cidade[0])
		check(Sis.CIDADES.has(nome_cidade), "cidade existe " + nome_cidade)
		check(int(Sis.CIDADE_ANDAR[nome_cidade]) == int(cidade[1]),
			"andar de " + nome_cidade)
		check(sis.npcs_da_cidade(nome_cidade).size() >= 3,
			">=3 NPCs em " + nome_cidade)
		check(sis.quests_da_cidade(nome_cidade).size() >= 2,
			">=2 quests em " + nome_cidade)
		for npc in sis.npcs_da_cidade(nome_cidade):
			check(String(npc["fala"]).length() > 20, "fala PT-BR " + String(npc["id"]))
			check(not (npc["compra_tipos"] as Array).is_empty(),
				"compra_tipos " + String(npc["id"]))
			var tem_gerado := false
			for item_id in npc["vende"]:
				check(Sis.item_existe(String(item_id)),
					"vende item que existe %s/%s" % [npc["id"], item_id])
				if String(item_id).begins_with("cat_"):
					tem_gerado = true
			check(tem_gerado, "vende gerado " + String(npc["id"]))
		for quest in sis.quests_da_cidade(nome_cidade):
			check(int(quest["nivel_min"]) >= 6 and int(quest["nivel_min"]) <= 70,
				"nivel_min quest sub " + String(quest["id"]))
			check(Sis.NPCS.has(String(quest["npc"])), "npc da quest " + String(quest["id"]))
			if String(quest["item_recompensa"]) != "":
				check(Sis.item_existe(String(quest["item_recompensa"])),
					"recompensa existe " + String(quest["id"]))
			if String(quest["tipo"]) == "matar":
				var md: Dictionary = Sis.monstro_def(String(quest["alvo"]))
				check(not md.is_empty()
					and int(cidade[1]) >= int(md["andar_min"])
					and int(cidade[1]) <= int(md["andar_max"]),
					"alvo no andar certo " + String(quest["id"]))
			else:
				check(Sis.item_existe(String(quest["alvo"])),
					"alvo loot existe " + String(quest["id"]))
	check(int(Sis.quest_def("q_sub8_asas")["nivel_min"]) == 6, "z8 nivel_min ~6")
	check(int(Sis.quest_def("q_sub15_guardiao")["nivel_min"]) == 70, "z15 nivel_min ~70")

	# ---- catalogo NPC: ~24 gerados rotativos, tier maior no fundo ----
	var cat_fundo: Array = sis.catalogo_npc("mercador_fundo")
	var gerados_fundo: Array = []
	for item in cat_fundo:
		if bool(item.get("gerado", false)):
			gerados_fundo.append(item)
	check(gerados_fundo.size() >= 24,
		"catalogo fundo com 24+ gerados: %d" % gerados_fundo.size())
	var tier_min_fundo := 9
	for item in gerados_fundo:
		tier_min_fundo = mini(tier_min_fundo, int(item["tier"]))
	check(tier_min_fundo >= 7, "tier alto no fundo (min %d)" % tier_min_fundo)
	var cat_capital: Array = sis.catalogo_npc("comerciante_capital")
	var gerados_capital := 0
	var tier_max_capital := 0
	for item in cat_capital:
		if bool(item.get("gerado", false)):
			gerados_capital += 1
			tier_max_capital = maxi(tier_max_capital, int(item["tier"]))
	check(gerados_capital >= 24, "catalogo capital com 24+ gerados")
	check(tier_max_capital <= 2, "tier baixo na superficie (max %d)" % tier_max_capital)
	# rotacao deterministica: mesmo NPC, mesmo catalogo
	var cat_fundo2: Array = Sis.new().catalogo_npc("mercador_fundo")
	check(cat_fundo.size() == cat_fundo2.size()
		and String(cat_fundo[5]["id"]) == String(cat_fundo2[5]["id"]),
		"rotacao deterministica")

	# ---- comprar/vender gerado em NPC subterraneo ----
	var comprador = Sis.new()
	comprador.jogador["ouro"] = 999999
	var alvo_compra := {}
	for item in comprador.catalogo_npc("mercador_fundo"):
		if bool(item.get("gerado", false)) and float(item["peso"]) < 10.0:
			if alvo_compra.is_empty() \
					or int(item["preco"]) < int(alvo_compra["preco"]):
				alvo_compra = item
	check(not alvo_compra.is_empty(), "achou gerado compravel no fundo")
	var compra: Dictionary = comprador.comprar("mercador_fundo",
		String(alvo_compra["id"]), 1)
	check(bool(compra.get("ok", false)), "comprou gerado: %s" % str(compra))
	check(comprador.mochila_contar(String(alvo_compra["id"])) == 1,
		"gerado entrou na mochila")
	var venda: Dictionary = comprador.vender("mercador_fundo",
		String(alvo_compra["id"]), 1)
	check(bool(venda.get("ok", false)) and int(venda["total"]) > 0,
		"vendeu gerado de volta: %s" % str(venda))

	# ---- equipar slots novos: defesa/ataque sobem ----
	var eq = Sis.new()
	var defesa0: int = eq.defesa_total()
	var ataque0: int = eq.ataque_total()
	for item_id in ["cat_capacete_100", "cat_calca_050", "cat_bota_050"]:
		check(eq.mochila_adicionar(item_id, 1), "adicionou " + item_id)
		var antes: int = eq.defesa_total()
		check(eq.equipar(item_id), "equipou " + item_id)
		check(eq.defesa_total() > antes, "defesa subiu com " + item_id)
	check(eq.mochila_adicionar("cat_anel_050", 1) and eq.equipar("cat_anel_050"),
		"equipou anel gerado")
	check(eq.defesa_total() > defesa0, "defesa total subiu com slots novos")
	check(eq.ataque_total() > ataque0, "ataque subiu com anel")
	# livro_magia vai pro slot escudo e soma defesa
	var livro_magia_id := ""
	var escudo_id := ""
	for i in 117:
		var cand: String = Sis.catalogo_id("escudos_livros", i)
		if String(Sis.item_def(cand)["tipo"]) == "livro_magia" and livro_magia_id == "":
			livro_magia_id = cand
		if String(Sis.item_def(cand)["tipo"]) == "escudo" and escudo_id == "":
			escudo_id = cand
	check(livro_magia_id != "" and escudo_id != "", "tem escudo e livro_magia gerados")
	var defesa_antes_livro: int = eq.defesa_total()
	check(eq.mochila_adicionar(livro_magia_id, 1) and eq.equipar(livro_magia_id),
		"equipou livro_magia")
	check(String(eq.equipamento["escudo"]) == livro_magia_id,
		"livro_magia no slot escudo")
	check(eq.defesa_total() != defesa_antes_livro, "defesa mudou com livro_magia")

	# ---- usar_item: comida/bebida/ferramenta/chave/decoracao/addon/
	#      imbuement/livro/papel ----
	var uso = Sis.new()
	uso.definir_seed(15)
	uso.jogador["hp"] = 10
	check(uso.mochila_adicionar("cat_comida_040", 1), "adicionou comida gerada")
	var r_comida: Dictionary = uso.usar_item("cat_comida_040")
	check(bool(r_comida.get("ok", false)) and int(uso.jogador["hp"]) > 10
		and uso.mochila_contar("cat_comida_040") == 0, "comeu comida gerada e curou")
	uso.jogador["mp"] = 0
	check(uso.mochila_adicionar("cat_bebida_040", 1), "adicionou bebida gerada")
	var r_bebida: Dictionary = uso.usar_item("cat_bebida_040")
	check(bool(r_bebida.get("ok", false)) and int(uso.jogador["mp"]) > 0
		and uso.mochila_contar("cat_bebida_040") == 0, "bebeu bebida gerada e deu mana")

	check(uso.mochila_adicionar("cat_ferramenta_040", 1), "adicionou ferramenta")
	var r_ferr: Dictionary = uso.usar_item("cat_ferramenta_040")
	check(bool(r_ferr.get("ok", false)) and String(r_ferr.get("msg", "")) != ""
		and uso.mochila_contar("cat_ferramenta_040") == 1,
		"ferramenta rendeu material sem consumir: %s" % str(r_ferr))
	check(String(r_ferr.get("item_ganho", "")).begins_with("cat_produto_criatura_")
		and uso.mochila_contar(String(r_ferr["item_ganho"])) >= 1,
		"material da ferramenta na mochila")
	check(not bool(uso.usar_item("cat_ferramenta_040").get("ok", true)),
		"ferramenta em cooldown")
	uso.atualizar(6.0)
	check(bool(uso.usar_item("cat_ferramenta_040").get("ok", false)),
		"ferramenta liberou apos cooldown")

	uso.jogador["ouro"] = 100
	check(uso.mochila_adicionar("cat_chave_030", 1), "adicionou chave gerada")
	var r_chave: Dictionary = uso.usar_item("cat_chave_030")
	check(bool(r_chave.get("ok", false)) and int(uso.jogador["ouro"]) > 100
		and uso.mochila_contar("cat_chave_030") == 0,
		"chave consumiu e deu recompensa")

	check(uso.mochila_adicionar("cat_decoracao_010", 1), "adicionou decoracao")
	var r_decor_sem: Dictionary = uso.usar_item("cat_decoracao_010")
	check(not bool(r_decor_sem.get("ok", true))
		and String(r_decor_sem.get("motivo", "")) == "sem_casa"
		and uso.mochila_contar("cat_decoracao_010") == 1,
		"decoracao sem casa: erro claro, nao consome")
	uso.jogador["ouro"] = 20000
	check(bool(uso.comprar_casa().get("ok", false)), "comprou casa")
	var r_decor: Dictionary = uso.usar_item("cat_decoracao_010")
	check(bool(r_decor.get("ok", false))
		and (uso.casa["moveis"] as Array).has("cat_decoracao_010"),
		"decoracao guardada em casa.moveis")

	check(uso.mochila_adicionar("cat_addon_030", 1), "adicionou addon")
	var r_addon: Dictionary = uso.usar_item("cat_addon_030")
	check(bool(r_addon.get("ok", false))
		and String(uso.jogador.get("addon", "")) == "cat_addon_030",
		"addon equipado em jogador.addon")

	var ataque_antes_imb: int = uso.ataque_total()
	check(uso.mochila_adicionar("cat_imbuement_060", 1), "adicionou imbuement")
	var r_imb: Dictionary = uso.usar_item("cat_imbuement_060")
	check(bool(r_imb.get("ok", false)) and uso.ataque_total() > ataque_antes_imb,
		"imbuement subiu ataque")
	uso.atualizar(10000.0)
	check(uso.ataque_total() == ataque_antes_imb
		and (uso.jogador.get("imbuement", {}) as Dictionary).is_empty(),
		"imbuement expirou no tick")

	var livro_id := ""
	var papel_id := ""
	for i in 100:
		var cand2: String = Sis.catalogo_id("livros_papeis", i)
		if String(Sis.item_def(cand2)["tipo"]) == "livro" and livro_id == "":
			livro_id = cand2
		if String(Sis.item_def(cand2)["tipo"]) == "papel" and papel_id == "":
			papel_id = cand2
	check(livro_id != "" and papel_id != "", "tem livro e papel gerados")
	check(uso.mochila_adicionar(livro_id, 1), "adicionou livro")
	var xp_antes: int = int(uso.jogador["xp"])
	var r_livro: Dictionary = uso.usar_item(livro_id)
	check(bool(r_livro.get("ok", false)) and int(uso.jogador["xp"]) > xp_antes
		and uso.mochila_contar(livro_id) == 1, "livro leu: xp sem consumir")
	var xp_depois: int = int(uso.jogador["xp"])
	uso.usar_item(livro_id)
	check(int(uso.jogador["xp"]) == xp_depois, "reler livro nao farma xp")
	check(uso.mochila_adicionar(papel_id, 1), "adicionou papel")
	var r_papel: Dictionary = uso.usar_item(papel_id)
	check(bool(r_papel.get("ok", false)) and int(uso.jogador["xp"]) > xp_depois
		and uso.mochila_contar(papel_id) == 0, "papel leu: xp e consumiu")

	# ---- loot gerado dropa de verdade ----
	var cacador = Sis.new()
	cacador.definir_seed(777)
	var produtos := 0
	var equipamentos := 0
	for i in 400:
		for item in cacador.rolar_loot("orc_guerreiro", 11):
			var iid := String(item[0])
			check(Sis.item_existe(iid), "loot existe " + iid)
			if iid.begins_with("cat_produto_criatura_"):
				produtos += 1
			elif iid.begins_with("cat_"):
				equipamentos += 1
	check(produtos > 0, "loot dropa produto_criatura gerado (%d)" % produtos)
	check(equipamentos > 0, "loot dropa equipamento gerado raro (%d)" % equipamentos)

	# ---- save roundtrip com gerado equipado/addon/imbuement ----
	var save1 = Sis.new()
	save1.mochila_adicionar("cat_capacete_100", 1)
	save1.equipar("cat_capacete_100")
	save1.mochila_adicionar("cat_anel_050", 1)
	save1.equipar("cat_anel_050")
	save1.mochila_adicionar("cat_addon_030", 1)
	save1.usar_item("cat_addon_030")
	save1.mochila_adicionar("cat_imbuement_060", 1)
	save1.usar_item("cat_imbuement_060")
	save1.mochila_adicionar("cat_arma_300", 1)
	var dados: Dictionary = JSON.parse_string(JSON.stringify(save1.serializar()))
	var save2 = Sis.new()
	check(save2.desserializar(dados), "desserializou save v15")
	check(String(save2.equipamento["capacete"]) == "cat_capacete_100"
		and String(save2.equipamento["anel"]) == "cat_anel_050",
		"equipamento gerado preservado")
	check(String(save2.jogador.get("addon", "")) == "cat_addon_030",
		"addon preservado")
	check(not (save2.jogador.get("imbuement", {}) as Dictionary).is_empty()
		and save2.ataque_total() == save1.ataque_total()
		and save2.defesa_total() == save1.defesa_total(),
		"imbuement/ataque/defesa preservados")
	check(save2.mochila_contar("cat_arma_300") == 1, "item gerado na mochila preservado")

	# ---- save antigo sem slots novos continua carregando ----
	var antigo := {"jogador": {"nome": "H4YZ1N", "xp": 0, "hp": 100, "mp": 30,
			"ouro": 500, "x": 512.0, "z": 512.0, "andar": 7, "mortes": 0,
			"kills": 0},
		"mochila": [{"id": "pocao_vida", "qtd": 2}],
		"equipamento": {"arma": "espada_longa", "armadura": "cota_malha",
			"escudo": "escudo_ferro", "mochila": ""},
		"skill_xp": [0, 0, 0, 0, 0, 0, 0], "quests_estado": {},
		"quests_feitas": [], "vocacao": "", "casa": {"propria": false,
			"moveis": [], "bau": []}, "guild": {"nome": "", "nivel": 0,
			"contribuicao": 0}, "party": []}
	var save3 = Sis.new()
	check(save3.desserializar(antigo), "save antigo carrega")
	check(String(save3.equipamento["arma"]) == "espada_longa"
		and String(save3.equipamento["capacete"]) == ""
		and String(save3.equipamento["anel"]) == ""
		and save3.defesa_total() > 0 and save3.ataque_total() > 0,
		"slots novos vazios no save antigo, stats ok")

	print("catalogo=%d npcs=%d quests=%d cidades=%d" % [total, Sis.NPCS.size(),
		Sis.QUESTS.size(), Sis.CIDADES.size()])
	print("TESTE V15 ", "OK" if falhas == 0 else "FALHOU (%d)" % falhas)
	quit(1 if falhas > 0 else 0)
