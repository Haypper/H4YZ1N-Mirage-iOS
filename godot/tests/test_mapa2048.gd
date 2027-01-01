extends SceneTree
## Teste headless: godot --headless --path . -s tests/test_mapa2048.gd

func _init() -> void:
	var falhas := 0
	var mapa = preload("res://mapa2048.gd").new()
	if not mapa.carregar():
		print("FALHOU carregar pack"); quit(1); return
	# spawn na Capital, andar 7, andavel
	if not mapa.andavel(1024, 1040, 7):
		print("FALHOU spawn andavel"); falhas += 1
	# agua nao andavel (canto do mapa)
	if mapa.andavel(5, 5, 7):
		print("FALHOU agua andavel"); falhas += 1
	# portais: escada da Capital desce, torre sobe
	if mapa.portal_em(1054, 1054, 7) != 8:
		print("FALHOU portal escada"); falhas += 1
	if mapa.portal_em(1024, 1024, 7) != 6:
		print("FALHOU portal torre"); falhas += 1
	if mapa.portal_em(1054, 1054, 15) != -1:
		print("FALHOU portal fundo"); falhas += 1
	# subsolo existe e tem tile andavel perto da escada
	var achou := false
	for z in range(8, 16):
		for dy in range(-40, 41, 8):
			if mapa.andavel(1054, 1054 + dy, z):
				achou = true
	if not achou:
		print("FALHOU subsolo vazio"); falhas += 1
	# cache LRU limitado
	for z in 16:
		for cx in 16:
			mapa.bioma_em(cx * 128, 0, z)
	if mapa._cache.size() > 25:
		print("FALHOU cache > 25: ", mapa._cache.size()); falhas += 1
	print("bioma spawn: ", mapa.nome_bioma(1024, 1040, 7),
		" cidade: ", mapa.cidade_mais_perto(1024, 1040))

	var sis = preload("res://sistemas2048.gd").new()
	# mochila empilha/remove
	sis.mochila_adicionar("gelatina", 5)
	if sis.mochila_contar("gelatina") != 5:
		print("FALHOU mochila"); falhas += 1
	# quest entrega
	var feitas: Array = sis.entregar_quests()
	if feitas.size() != 1 or sis.mochila_contar("gelatina") != 0:
		print("FALHOU quest"); falhas += 1
	# loot dragao garantido + trade
	var loot: Array = sis.rolar_loot("Dragao da Miragem", 7)
	if loot.size() != 3:
		print("FALHOU loot dragao ", loot); falhas += 1
	for item in loot:
		if String(item[0]) != "moeda":
			sis.mochila_adicionar(String(item[0]), int(item[1]))
	var ouro: int = sis.vender_loot()
	if ouro <= 0:
		print("FALHOU trade"); falhas += 1
	# skill curva
	if sis.ganhar_skill_xp(0, 10000) <= 1:
		print("FALHOU skill"); falhas += 1
	print("loot dragao: ", loot, " venda: ", ouro, " ouro")
	print("TESTE ", "OK" if falhas == 0 else "FALHOU (%d)" % falhas)
	quit(1 if falhas > 0 else 0)
