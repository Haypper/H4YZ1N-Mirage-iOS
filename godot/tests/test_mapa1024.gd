extends SceneTree
## Teste headless: godot --headless --path . -s tests/test_mapa1024.gd

func _init() -> void:
	var falhas := 0
	var mapa = preload("res://mapa1024.gd").new()
	if not mapa.carregar() or not mapa.carregado():
		print("FALHOU carregar"); quit(1); return
	if mapa.BIOMA_NOME.size() != 32 or mapa.BIOMA_COR.size() != 32 \
			or mapa.BIOMA_ANDAVEL.size() != 32 or mapa.BIOMA_NOME[31] != "Vazio" \
			or mapa.BIOMA_NOME[30] != "Cristal":
		print("FALHOU arrays bioma desalinhados"); falhas += 1
	# spawn Capital andavel, oceano/lava bloqueiam
	if not mapa.andavel(512, 528, 7):
		print("FALHOU spawn andavel"); falhas += 1
	if mapa.andavel(5, 5, 7):
		print("FALHOU oceano andavel"); falhas += 1
	if mapa.andavel(845, 520, 7):
		print("FALHOU lava vulcao andavel"); falhas += 1
	# 12 cidades: praca andavel, muralha bloqueia (fora do portao)
	for c in mapa.CIDADES:
		if not mapa.andavel(int(c[1]), int(c[2]) + 8, 7):
			print("FALHOU praca ", c[0]); falhas += 1
		if mapa.andavel(int(c[1]) + int(int(c[3]) * 0.94),
				int(c[2]) + int(int(c[3]) * 0.34), 7):
			print("FALHOU muralha andavel ", c[0]); falhas += 1
	# portais: escada desce z7->z15 em cadeia, torre sobe z7->z0, pouso andavel
	for z in range(7, 15):
		if mapa.portal_em(530, 530, z) != z + 1:
			print("FALHOU escada z", z); falhas += 1
		var d: Vector3i = mapa.portal_destino(530, 530, z)
		if not mapa.andavel(d.x, d.y, d.z):
			print("FALHOU pouso escada z", z, " ", d); falhas += 1
	if mapa.portal_em(531, 530, 15) != 14:
		print("FALHOU volta do fundo"); falhas += 1
	for z in range(7, 0, -1):
		if mapa.portal_em(494, 494, z) != z - 1:
			print("FALHOU torre z", z); falhas += 1
	if mapa.portal_em(512, 528, 7) != -1:
		print("FALHOU portal no spawn"); falhas += 1
	# cada andar tem area andavel de verdade (amostra grade 4)
	for z in 16:
		var andaveis := 0
		var total := 0
		for y in range(0, 1024, 4):
			for x in range(0, 1024, 4):
				total += 1
				if mapa.andavel(x, y, z):
					andaveis += 1
		print("andar z", z, " andavel ", andaveis, "/", total,
			" (", int(100.0 * andaveis / total), "%)")
		if andaveis < (40 if z <= 2 else 200):  # z0-z2 = so torres/picos
			print("FALHOU andar z", z, " quase vazio"); falhas += 1
	# hunts: centro ou vizinhanca andavel no andar certo
	for h in mapa.HUNTS:
		var ok := false
		for dy in range(-6, 7, 3):
			for dx in range(-6, 7, 3):
				if mapa.andavel(int(h[1]) + dx, int(h[2]) + dy, int(h[3])):
					ok = true
		if not ok:
			print("FALHOU hunt sem chao ", h[0]); falhas += 1
	# biomas-chave por andar
	if mapa.bioma_em(512, 520, 7) != mapa.T_PAVIMENTO:
		print("FALHOU praca nao e pavimento: ", mapa.nome_bioma(512, 520, 7)); falhas += 1
	print("spawn: ", mapa.nome_bioma(512, 528, 7), " cidade: ",
		mapa.cidade_mais_perto(512, 528), " hunts: ", mapa.HUNTS.size(),
		" cidades: ", mapa.CIDADES.size())
	print("TESTE ", "OK" if falhas == 0 else "FALHOU (%d)" % falhas)
	quit(1 if falhas > 0 else 0)
