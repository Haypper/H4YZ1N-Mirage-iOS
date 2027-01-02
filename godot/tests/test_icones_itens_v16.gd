extends SceneTree
## v16: icone procedural UNICO por item (icones_itens.gd).
## Gera o icone de TODOS os 1.978 itens cat_* + todos os ITENS fixos,
## faz hash MD5 dos bytes da imagem e exige 100% unicos. Mede o tempo
## e salva folha de contato em prova/prova-v16-itens.png (amostras de
## todas as bases + tier 9 de cada categoria + fixos, ampliada nearest).
## godot --headless --path . -s tests/test_icones_itens_v16.gd

var falhas := 0

func check(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		print("FALHOU ", msg)

func _hash_bytes(dados: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	ctx.update(dados)
	return ctx.finish().hex_encode()

func _init() -> void:
	var Sis = preload("res://sistemas1024.gd")
	var Icones = preload("res://icones_itens.gd")
	var icones = Icones.new()

	# ---- todos os ids: 1.978 gerados + fixos ----
	var ids: Array = []
	var contagem: Dictionary = Sis.catalogo_contagem()
	var total_cat := 0
	for categoria in contagem.keys():
		for i in int(contagem[categoria]):
			ids.append(Sis.catalogo_id(String(categoria), i))
		total_cat += int(contagem[categoria])
	var fixos: Array = Sis.ITENS.keys()
	for id in fixos:
		ids.append(String(id))
	check(total_cat == 1978, "catalogo 1978, veio %d" % total_cat)
	print("itens: catalogo=%d fixos=%d total=%d" % [total_cat, fixos.size(),
		ids.size()])

	# ---- gera todos, hash dos bytes, unicidade ----
	var vistos := {}
	var duplicados: Array = []
	var min_opacos := 99999
	var tempo_geracao_us := 0
	var inicio := Time.get_ticks_msec()
	for id in ids:
		var def: Dictionary = Sis.item_def(String(id))
		check(not def.is_empty(), "def existe " + String(id))
		var t0 := Time.get_ticks_usec()
		var tex: Texture2D = icones.icone(String(id), def)
		tempo_geracao_us += Time.get_ticks_usec() - t0
		check(tex != null and tex.get_width() == 48
			and tex.get_height() == 48, "icone 48x48 " + String(id))
		var img := tex.get_image()
		var dados := img.get_data()
		var opacos := 0
		for p in range(3, dados.size(), 4):
			if dados[p] > 128:
				opacos += 1
		min_opacos = mini(min_opacos, opacos)
		check(opacos >= 80, "icone nao vazio %s (%d px)" % [id, opacos])
		var chave := _hash_bytes(dados)
		if vistos.has(chave):
			duplicados.append("%s (%s) == %s (%s)" % [id, def["nome"],
				vistos[chave], Sis.nome_item(String(vistos[chave]))])
		else:
			vistos[chave] = String(id)
	var tempo_total_ms := Time.get_ticks_msec() - inicio
	print("unicos=%d/%d duplicados=%d" % [vistos.size(), ids.size(),
		duplicados.size()])
	for d in duplicados.slice(0, 20):
		print("DUPLICADO ", d)
	check(duplicados.is_empty(), "100%% icones unicos (%d duplicados)"
		% duplicados.size())
	check(vistos.size() == ids.size(), "unicos == total")
	print("tempo geracao=%.1f ms (%.3f ms/item) total_teste=%d ms min_opacos=%d"
		% [tempo_geracao_us / 1000.0,
			tempo_geracao_us / 1000.0 / float(ids.size()),
			tempo_total_ms, min_opacos])

	# ---- determinismo + cache ----
	var id_det := "cat_arma_300"
	var def_det: Dictionary = Sis.item_def(id_det)
	var a: Texture2D = icones.icone(id_det, def_det)
	var b: Texture2D = icones.icone(id_det, def_det)
	check(a == b, "cache devolve a mesma textura")
	var outro = Icones.new()
	var c: Texture2D = outro.icone(id_det, def_det)
	check(_hash_bytes(a.get_image().get_data())
		== _hash_bytes(c.get_image().get_data()),
		"deterministico entre instancias")
	# def vazia / id desconhecido nao quebra (fallback generico)
	var generico: Texture2D = icones.icone("item_que_nao_existe", {})
	check(generico != null and generico.get_width() == 48,
		"fallback generico 48x48")

	# ---- folha de contato: todas as bases + tier alto + fixos ----
	var amostras: Array = []  # [id, rotulo]
	var bases_vistas := {}
	for categoria in contagem.keys():
		for i in int(contagem[categoria]):
			var id: String = Sis.catalogo_id(String(categoria), i)
			var def2: Dictionary = Sis.item_def(id)
			var base_nome := String(def2["nome"]).split(" de ")[0]
			var chave_base := String(categoria) + "|" + base_nome
			if not bases_vistas.has(chave_base):
				bases_vistas[chave_base] = true
				amostras.append([id, String(def2["nome"])])
		# tier 9 da categoria (ultimo indice)
		var id_alto: String = Sis.catalogo_id(String(categoria),
			int(contagem[categoria]) - 1)
		amostras.append([id_alto, Sis.nome_item(id_alto) + " [tier 9]"])
	for id in ["moeda", "pocao_vida", "pocao_mana_grande", "espada_longa",
			"lamina_cristal", "machado_guerra", "cajado_miragem",
			"armadura_placas", "escudo_ferro", "mochila_grande", "flecha",
			"pele_lobo", "cristal_miragem", "escama_dragao",
			"coracao_lava", "fragmento_guardiao", "pao", "carne_assada"]:
		amostras.append([id, Sis.nome_item(id)])
	print("amostras folha=%d (bases distintas=%d)" % [amostras.size(),
		bases_vistas.size()])

	var colunas := 17
	var escala := 2
	var celula := 48 * escala + 6
	var linhas := int(ceil(float(amostras.size()) / float(colunas)))
	var folha := Image.create(colunas * celula + 6, linhas * celula + 6,
		false, Image.FORMAT_RGBA8)
	folha.fill(Color(0.13, 0.12, 0.16))
	for idx in amostras.size():
		var id: String = amostras[idx][0]
		var tex2: Texture2D = icones.icone(id, Sis.item_def(id))
		var img2 := tex2.get_image()
		img2.resize(48 * escala, 48 * escala, Image.INTERPOLATE_NEAREST)
		var cx := 6 + (idx % colunas) * celula
		var cy := 6 + (idx / colunas) * celula
		folha.fill_rect(Rect2i(cx - 3, cy - 3, celula - 2, celula - 2),
			Color(0.19, 0.18, 0.23))
		folha.blend_rect(img2, Rect2i(0, 0, 48 * escala, 48 * escala),
			Vector2i(cx, cy))
	var caminho := ProjectSettings.globalize_path(
		"res://prova/prova-v16-itens.png")
	var erro := folha.save_png(caminho)
	check(erro == OK, "salvou folha de contato (%d)" % erro)
	print("folha: ", caminho, " ", folha.get_width(), "x",
		folha.get_height())
	for idx in amostras.size():
		print("amostra %d: %s = %s" % [idx, amostras[idx][0],
			amostras[idx][1]])

	print("TESTE V16 ICONES ", "OK" if falhas == 0
		else "FALHOU (%d)" % falhas)
	quit(1 if falhas > 0 else 0)
