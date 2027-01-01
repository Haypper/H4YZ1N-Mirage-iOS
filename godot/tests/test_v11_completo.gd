extends SceneTree
## v11: vocacao/magias, loja/trade, quests historia+secundarias,
## casa/guild/party offline, sprites 36 monstros + frames jogador, audio.
## godot --headless --path . -s tests/test_v11_completo.gd

var falhas := 0

func check(cond: bool, msg: String) -> void:
	if not cond:
		falhas += 1
		print("FALHOU ", msg)

func _init() -> void:
	var save_path := ProjectSettings.globalize_path(
		"user://h4miragem_godot_save_1024.json")
	DirAccess.remove_absolute(save_path)
	var Sis = load("res://sistemas1024.gd")
	# --- vocacao e magias proprias ---
	var sis = Sis.new()
	check(sis.vocacao == "", "sem vocacao no inicio")
	var r: Dictionary = sis.escolher_vocacao("mago")
	check(bool(r.get("ok", false)), "escolheu mago")
	check(int(sis.jogador["mp_max"]) > 50, "mago tem mais mana: %d" % int(sis.jogador["mp_max"]))
	check(sis.magias_da_vocacao().has("bola_fogo"), "mago tem Bola de Fogo")
	sis.jogador["nivel"] = 20
	sis.jogador["mp"] = int(sis.jogador["mp_max"])
	var uid: int = sis.spawn_monstro("lobo", Vector2(513, 529), 7)
	sis.definir_posicao_jogador(Vector2(512, 528), 7)
	var rm: Dictionary = sis.usar_magia("bola_fogo", uid)
	check(bool(rm.get("ok", false)), "bola de fogo lancou: %s" % str(rm))
	var rm2: Dictionary = sis.usar_magia("golpe_escudo", uid)
	check(String(rm2.get("motivo", "")) == "magia_de_outra_vocacao",
		"magia de cavaleiro bloqueada pro mago")
	var sis2 = Sis.new()
	sis2.escolher_vocacao("cavaleiro")
	check(int(sis2.jogador["hp_max"]) > 150, "cavaleiro tem mais vida")
	# --- loja/trade com qtd/preco/peso ---
	sis.jogador["ouro"] = 5000
	var cat: Array = sis.catalogo_npc("comerciante_capital")
	check(cat.size() >= 5, "catalogo da loja tem itens")
	check(float(cat[0].get("peso", 0.0)) > 0.0, "catalogo mostra peso")
	var antes: int = sis.mochila_contar("pocao_vida")
	var compra: Dictionary = sis.comprar("comerciante_capital", "pocao_vida", 5)
	check(bool(compra.get("ok", false)), "comprou 5 pocoes")
	check(sis.mochila_contar("pocao_vida") == antes + 5, "pocoes entraram")
	sis.mochila_adicionar_parcial("pele_lobo", 4)
	var venda: Dictionary = sis.vender("comerciante_capital", "pele_lobo", 4)
	check(bool(venda.get("ok", false)) and int(venda["total"]) > 0, "vendeu loot")
	# --- quests: historia encadeada + secundarias ---
	check(Sis.QUESTS.size() >= 24, "24+ quests: %d" % Sis.QUESTS.size())
	check(not Sis.quest_def("hist_9").is_empty(), "historia ate o Dragao Anciao")
	check(String(Sis.quest_def("q_fundo")["pre_req"]) == "hist_9",
		"Guardiao exige historia completa")
	for cidade in Sis.CIDADES:
		check(sis.quests_da_cidade(String(cidade)).size() >= 2,
			"cidade com 2+ quests: %s" % String(cidade))
	# --- casa/guild/party offline ---
	sis.jogador["ouro"] = 20000
	check(bool(sis.comprar_casa().get("ok", false)), "comprou casa")
	check(bool(sis.comprar_movel("cama").get("ok", false)), "decorou com cama")
	sis.mochila_adicionar_parcial("teia", 3)
	check(sis.bau_guardar("teia", 3), "guardou no bau")
	check(sis.bau_retirar("teia", 2), "retirou do bau")
	sis.jogador["hp"] = 10
	check(bool(sis.descansar_casa().get("ok", false))
		and int(sis.jogador["hp"]) == int(sis.jogador["hp_max"]), "descansou e curou")
	check(bool(sis.fundar_guild().get("ok", false)), "fundou guild")
	check(bool(sis.contribuir_guild(500).get("ok", false)), "contribuiu guild")
	check(bool(sis.recrutar_companheiro("ivo").get("ok", false)), "recrutou Ivo")
	check(bool(sis.recrutar_companheiro("lia").get("ok", false)), "recrutou Lia")
	check(sis.dano_party() > 0, "party da dano junto")
	# save/load mantem tudo
	var dados: Dictionary = sis.serializar()
	var sis3 = Sis.new()
	sis3.desserializar(dados)
	check(sis3.vocacao == "mago", "save guarda vocacao")
	check(bool(sis3.casa.get("propria", false)), "save guarda casa")
	check(sis3.party.size() == 2, "save guarda party")
	# --- main: sprites, frames, audio, overlays ---
	var jogo = load("res://main.tscn").instantiate()
	root.add_child(jogo)
	for i in 12:
		await process_frame
	check(jogo.pronto, "main pronto")
	check(jogo.sprites_monstro.size() == 36,
		"36 monstros com sprite: %d" % jogo.sprites_monstro.size())
	check(jogo.sprites_monstro_b.size() == 36,
		"36 monstros frame B: %d" % jogo.sprites_monstro_b.size())
	check(jogo.frames_jogador.size() >= 18,
		"frames jogador 4dir x4 + ataque/idle: %d" % jogo.frames_jogador.size())
	check(jogo.audio_sfx.size() >= 8, "sons carregados: %d" % jogo.audio_sfx.size())
	jogo._abrir_loja("comerciante_capital")
	check(jogo.loja_overlay.visible, "janela de loja abre")
	check(jogo.loja_lista.get_child_count() >= 5, "loja lista itens")
	jogo.loja_overlay.visible = false
	jogo._abrir_menu()
	check(jogo.menu_overlay.visible, "menu casa/guild/party abre")
	jogo.menu_overlay.visible = false
	jogo._abrir_vocacao()
	check(jogo.vocacao_overlay.visible, "escolha de vocacao abre")
	print("TESTE V11 ", "OK" if falhas == 0 else "FALHAS=%d" % falhas)
	quit(1 if falhas > 0 else 0)
