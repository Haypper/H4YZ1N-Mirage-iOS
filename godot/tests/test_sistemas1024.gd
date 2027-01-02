extends SceneTree
## Teste headless: godot --headless --path . -s tests/test_sistemas1024.gd
## Cobre catalogo (36 monstros/hunts), IA (persegue/foge/ajuda/magia),
## combate, loot/corpo, container peso/slots/sacola, trade, quests,
## skills por uso, morte do jogador e save/load offline.

var falhas := 0

func check(cond: bool, msg: String) -> void:
    if not cond:
        falhas += 1
        print("FALHOU ", msg)

func _init() -> void:
    var Sis = preload("res://sistemas1024.gd")

    # ---- catalogo: monstros definidos com o Felipe, por hunt/andar ----
    check(Sis.MONSTROS.size() == 44, "44 monstros (36+8 bosses), veio %d" % Sis.MONSTROS.size())
    var esperados := {
        7: ["lobo", "aranha", "bandido", "escorpiao", "cobra", "mumia",
            "lobo_branco", "yeti", "bandido_gelo", "sapo_venenoso",
            "crocodilo", "bruxa", "lagarto_fogo", "elemental_lava"],
        8: ["rato", "morcego", "esqueleto", "goblin_mineiro", "aranha_caverna"],
        10: ["orc_guerreiro", "orc_xama", "troll", "minotauro",
            "cavaleiro_morto_vivo"],
        12: ["zumbi", "fantasma", "vampiro", "lich_menor"],
        13: ["golem_cristal", "elemental_gelo", "dragao_jovem"],
        14: ["demonio_fogo", "elemental_maior", "dragao_lava"],
        15: ["dragao_anciao", "guardiao_miragem"],
    }
    var sis = Sis.new()
    sis.definir_seed(42)
    for andar in esperados.keys():
        var do_andar: Array = sis.monstros_do_andar(int(andar))
        for id in esperados[andar]:
            check(do_andar.has(id), "%s no andar %d" % [id, int(andar)])
    for id in Sis.MONSTROS.keys():
        var d: Dictionary = Sis.monstro_def(String(id))
        check(int(d["hp"]) > 0 and int(d["xp"]) > 0
            and int(d["dano_max"]) >= int(d["dano_min"]),
            "stats validos " + String(id))
        check(not (d["loot"] as Array).is_empty(), "loot " + String(id))
        for linha in d["loot"]:
            check(Sis.ITENS.has(String(linha[0])),
                "loot item existe %s/%s" % [id, String(linha[0])])
        check(Sis.HUNTS.has(String(d["hunt"])), "hunt existe " + String(id))
    check(bool(Sis.monstro_def("dragao_anciao")["boss"])
        and bool(Sis.monstro_def("guardiao_miragem")["boss"]), "2 bosses z15")
    check(float(Sis.monstro_def("bandido")["foge_abaixo"]) > 0.0, "bandido foge")
    check(float(Sis.monstro_def("lobo")["ajuda_raio"]) > 0.0, "lobo chama ajuda")
    check(String(Sis.monstro_def("bruxa")["magia_tipo"]) != ""
        and float(Sis.monstro_def("bruxa")["magia_alcance"]) > 2.5,
        "bruxa magia a distancia")

    # ---- quests: >=7, uma por cidade ----
    check(Sis.QUESTS.size() >= 7, "pelo menos 7 quests")
    for cidade in Sis.CIDADES:
        check(not sis.quests_da_cidade(String(cidade)).is_empty(),
            "quest em " + String(cidade))
        check(not sis.npcs_da_cidade(String(cidade)).is_empty(),
            "npc em " + String(cidade))
    for q in Sis.QUESTS:
        var qd: Dictionary = Sis.quest_def(String(q[0]))
        check(String(qd["descricao"]).length() > 40, "texto quest " + String(q[0]))
        check(Sis.NPCS.has(String(qd["npc"])), "npc quest " + String(q[0]))

    # ---- container: empilha, peso, slots, sacola aninhada ----
    var s2 = Sis.new()
    s2.definir_seed(7)
    check(s2.mochila_adicionar("pele_lobo", 60), "empilha 50+10")
    check(s2.mochila_contar("pele_lobo") == 60, "conta empilhado")
    check(s2.mochila_remover("pele_lobo", 55)
        and s2.mochila_contar("pele_lobo") == 5, "remove atravessando pilha")
    check(not s2.mochila_adicionar("armadura_placas", 20),
        "peso barra 20 placas (280kg)")
    check(s2.peso_total() > 0.0 and s2.peso_total() <= s2.peso_maximo(),
        "peso dentro do limite")
    check(s2.mochila_adicionar("sacola", 1), "adiciona sacola")
    var slot_sacola := -1
    for i in s2.mochila.size():
        if String(s2.mochila[i]["id"]) == "sacola":
            slot_sacola = i
    check(slot_sacola >= 0 and s2.guardar_na_sacola(slot_sacola, "pele_lobo", 5),
        "guarda na sacola")
    check(s2.mochila_contar("pele_lobo") == 5, "conta dentro da sacola")
    check(s2.retirar_da_sacola(s2.indice_container("sacola"), "pele_lobo", 5),
        "retira da sacola")
    var entrou: int = s2.mochila_adicionar_parcial("osso", 5000)
    check(entrou > 0 and entrou < 5000, "parcial respeita peso/slots: %d" % entrou)

    # ---- trade comprar/vender ----
    var s3 = Sis.new()
    s3.jogador["ouro"] = 500
    var compra: Dictionary = s3.comprar("comerciante_capital", "pocao_vida", 2)
    check(bool(compra["ok"]) and int(s3.jogador["ouro"]) == 400,
        "comprar 2 pocoes por 100")
    check(not bool(s3.comprar("comerciante_capital", "espada_longa", 1)["ok"]),
        "npc nao vende o que nao tem")
    s3.jogador["ouro"] = 10
    check(String(s3.comprar("comerciante_capital", "pocao_vida", 1)["motivo"])
        == "sem_ouro", "sem ouro nao compra")
    s3.mochila_adicionar("pele_lobo", 4)
    var venda: Dictionary = s3.vender("comerciante_capital", "pele_lobo", 4)
    check(bool(venda["ok"]) and int(venda["total"]) == 60,
        "vender 4 peles a 60%% = 60, veio %s" % str(venda))
    check(not bool(s3.vender("ancia_luma", "pele_lobo", 1)["ok"]),
        "ancia nao compra loot")
    s3.mochila_adicionar("presa", 2)
    check(s3.vender_loot("comerciante_capital") == 48, "vender_loot npc")

    # ---- combate + IA persegue + loot no corpo + xp + skill por uso ----
    var s4 = Sis.new()
    s4.definir_seed(99)
    s4.definir_posicao_jogador(Vector2(100, 100), 8)
    var uid_rato: int = s4.spawn_monstro("rato", Vector2(106, 100), 8)
    check(uid_rato > 0, "spawn rato")
    var pos_antes: Vector2 = s4.monstro_por_uid(uid_rato)["pos"]
    for i in 10:
        s4.atualizar(0.2)
    var pos_depois: Vector2 = s4.monstro_por_uid(uid_rato)["pos"]
    check(pos_depois.x < pos_antes.x, "IA persegue o jogador")
    s4.definir_alvo(uid_rato)
    var skill_antes: int = int(s4.skill_xp[0])
    var morreu := false
    for i in 60:
        # main move o jogador atras do alvo (rato foge com HP baixo)
        var mp: Vector2 = s4.monstro_por_uid(uid_rato)["pos"]
        s4.definir_posicao_jogador(mp + Vector2(1.2, 0), 8)
        var ev: Array = s4.atualizar(0.5)
        for e in ev:
            if String(e.get("tipo", "")) == "monstro_morreu":
                morreu = true
        if morreu:
            break
    check(morreu, "combate continuo mata o rato")
    check(int(s4.jogador["kills"]) == 1 and int(s4.jogador["xp"]) >= 15,
        "xp/kill creditados")
    check(int(s4.skill_xp[0]) > skill_antes, "skill Espada sobe usando")
    if not s4.corpos.is_empty():
        var resto: Array = s4.pegar_loot_corpo(0)
        check(resto.is_empty(), "pega loot do corpo inteiro")

    # ---- IA foge com HP baixo ----
    var s5 = Sis.new()
    s5.definir_seed(5)
    s5.definir_posicao_jogador(Vector2(100, 100), 7)
    var uid_bandido: int = s5.spawn_monstro("bandido", Vector2(103, 100), 7)
    s5.monstro_por_uid(uid_bandido)["hp"] = 10  # < 25% de 150
    s5.monstro_por_uid(uid_bandido)["aggro"] = true
    s5.atualizar(0.5)
    check(String(s5.monstro_por_uid(uid_bandido)["estado"]) == "fugindo"
        and (s5.monstro_por_uid(uid_bandido)["pos"] as Vector2).x > 103.0,
        "bandido ferido foge")

    # ---- IA chama ajuda ----
    var s6 = Sis.new()
    s6.definir_seed(6)
    s6.definir_posicao_jogador(Vector2(100, 100), 7)
    var uid_lobo: int = s6.spawn_monstro("lobo", Vector2(105, 100), 7)
    var uid_lobo2: int = s6.spawn_monstro("lobo", Vector2(112, 100), 7)
    s6.atualizar(0.1)
    check(bool(s6.monstro_por_uid(uid_lobo2)["aggro"]),
        "lobo chama ajuda da matilha")

    # ---- magia de monstro a distancia + magia do jogador ----
    var s7 = Sis.new()
    s7.definir_seed(1234)
    s7.jogador["nivel"] = 20
    s7.jogador["xp"] = Sis.xp_total_para_nivel_jogador(20)
    s7._recalcular_maximos()
    s7.jogador["hp"] = int(s7.jogador["hp_max"])
    s7.jogador["mp"] = int(s7.jogador["mp_max"])
    s7.definir_posicao_jogador(Vector2(100, 100), 7)
    var uid_bruxa: int = s7.spawn_monstro("bruxa", Vector2(106, 100), 7)
    s7.monstro_por_uid(uid_bruxa)["cd_magia"] = 0.0
    var hp_antes := int(s7.jogador["hp"])
    var lancou := false
    for i in 30:
        var ev2: Array = s7.atualizar(0.5)
        for e in ev2:
            if String(e.get("tipo", "")) == "monstro_magia":
                lancou = true
        if lancou:
            break
        s7.monstro_por_uid(uid_bruxa)["cd_magia"] = 0.0
    check(lancou and int(s7.jogador["hp"]) < hp_antes,
        "bruxa lanca magia a distancia e fere")
    var magia: Dictionary = s7.usar_magia("lanca_gelo", uid_bruxa)
    check(bool(magia["ok"]) and int(magia["dano_total"]) > 0,
        "jogador lanca Lanca de Gelo")
    s7.jogador["hp"] = 50
    var cura: Dictionary = s7.usar_magia("toque_restaurador")
    check(bool(cura["ok"]) and int(s7.jogador["hp"]) > 50, "magia de cura")

    # ---- quest coletar + matar + entregar ----
    var s8 = Sis.new()
    s8.definir_seed(8)
    check(bool(s8.aceitar_quest("q_capital")["ok"]), "aceita quest capital")
    check(not bool(s8.entregar_quest("q_capital")["ok"]),
        "nao entrega incompleta")
    s8.mochila_adicionar("pele_lobo", 8)
    check(s8.progresso_quest("q_capital") == 8, "progresso coletar")
    var ouro_antes := int(s8.jogador["ouro"])
    var entrega: Dictionary = s8.entregar_quest("q_capital")
    check(bool(entrega["ok"]) and int(s8.jogador["ouro"]) == ouro_antes + 300
        and s8.mochila_contar("pele_lobo") == 0, "entrega quest e paga")
    check(s8.estado_quest("q_capital") == "entregue", "estado entregue")
    check(String(s8.aceitar_quest("q_fundo")["motivo"]) == "pre_requisito",
        "quest final exige pre-requisito")
    s8.jogador["nivel"] = 60
    s8.quests_feitas.append("hist_9")
    check(bool(s8.aceitar_quest("q_fundo")["ok"]), "aceita quest final")
    s8._registrar_morte_quest("guardiao_miragem")
    check(s8.progresso_quest("q_fundo") == 1, "progresso matar boss")

    # ---- loot alias antigo + boss garantido ----
    var loot_boss: Array = sis.rolar_loot("Dragao da Miragem", 15)
    var tem_escama := false
    for item in loot_boss:
        if String(item[0]) == "escama_anciao":
            tem_escama = true
    check(tem_escama, "alias antigo rola loot do Anciao")
    check(sis.rolar_loot("monstro_que_nao_existe", 7).is_empty(),
        "loot desconhecido vazio")

    # ---- morte do jogador: penalidade + renasce cheio ----
    var s9 = Sis.new()
    s9.jogador["ouro"] = 1000
    s9.jogador["hp"] = 1
    var ev3: Array = []
    s9._ferir_jogador(9999, "dragao_anciao", "fisico", ev3)
    check(int(s9.jogador["mortes"]) == 1 and int(s9.jogador["ouro"]) == 900
        and int(s9.jogador["hp"]) == int(s9.jogador["hp_max"]),
        "morte: -10%% ouro, renasce cheio")

    # ---- equipar / pocao / distancia consome flecha ----
    var s10 = Sis.new()
    s10.mochila_adicionar("espada_longa", 1)
    check(s10.equipar("espada_longa")
        and String(s10.equipamento["arma"]) == "espada_longa"
        and s10.mochila_contar("espada_curta") == 1, "equipar troca e guarda antiga")
    s10.jogador["hp"] = 10
    check(bool(s10.usar_item("pocao_vida")["ok"])
        and int(s10.jogador["hp"]) == 100, "pocao cura 90")

    # ---- save/load offline roundtrip ----
    var s11 = Sis.new()
    s11.definir_seed(11)
    s11.definir_posicao_jogador(Vector2(777, 555), 12)
    s11.jogador["ouro"] = 4321
    s11.mochila_adicionar("cristal_miragem", 3)
    s11.aceitar_quest("q_capital")
    s11.ganhar_skill_xp(0, 500)
    var caminho := "user://test_sistemas1024_save.json"
    check(s11.salvar(caminho), "salva")
    var s12 = Sis.new()
    check(s12.carregar(caminho), "carrega")
    check(int(s12.jogador["ouro"]) == 4321
        and int(s12.jogador["andar"]) == 12
        and (s12.jogador["pos"] as Vector2) == Vector2(777, 555)
        and s12.mochila_contar("cristal_miragem") == 3
        and s12.estado_quest("q_capital") == "ativa"
        and int(s12.skill_xp[0]) == 500, "roundtrip pos/andar/mochila/quest/skill")
    DirAccess.remove_absolute(ProjectSettings.globalize_path(caminho))

    print("monstros=%d hunts=%d quests=%d npcs=%d itens=%d magias=%d" % [
        Sis.MONSTROS.size(), Sis.HUNTS.size(), Sis.QUESTS.size(),
        Sis.NPCS.size(), Sis.ITENS.size(), Sis.MAGIAS.size()])
    print("TESTE ", "OK" if falhas == 0 else "FALHOU (%d)" % falhas)
    quit(1 if falhas > 0 else 0)
