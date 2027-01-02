class_name Sistemas1024
extends RefCounted
## H4 Miragem — sistemas refeitos do zero (© H4YZ1N · @xzfelipezs).
## Comportamento classico de MMORPG (combate continuo com cooldown, loot em
## corpo, container com peso, trade com NPC, quest, skill que sobe usando),
## mas codigo, nomes, textos e numeros TODOS nossos. Nada da CipSoft.
## 100% offline, sem servidor. Nao edita main.gd: o setor codigo liga aqui.
##
## ============================ API PUBLICA ============================
## Criar:      var sis = preload("res://sistemas1024.gd").new()
##             sis.definir_seed(1234)            # opcional, deterministico
##             sis.pode_andar_cb = func(x, z, andar): return mapa.andavel(x, z, andar)
## Posicao:    sis.definir_posicao_jogador(Vector2(x, z), andar)  # a cada frame
## Tick:       var eventos = sis.atualizar(delta)  # IA+combate+regen+efeitos
##             # eventos: Array[Dictionary] {tipo, ...}; ou use os sinais abaixo.
## Monstros:   sis.povoar_hunt("cavernas", centro, raio) -> Array[uid]
##             sis.spawn_monstro("lobo", Vector2(x, z), andar) -> uid (int, -1 erro)
##             sis.monstros_ativos -> Array[Dictionary] (uid,id,nome,hp,hp_max,
##                 pos:Vector2, andar, estado, boss...) p/ main desenhar os nos
##             sis.monstro_por_uid(uid) -> Dictionary ({} se nao existe)
##             sis.definir_alvo(uid)  # -1 limpa; ataque automatico no tick
##             sis.atacar_alvo() -> Dictionary  # golpe imediato se cd liberou
##             sis.usar_magia("chama_miragem", uid) -> Dictionary {ok, motivo...}
##             sis.usar_item("pocao_vida") / sis.equipar("espada_longa")
## Catalogos:  Sistemas1024.monstro_def(id), .item_def(id), .hunt_def(id),
##             .npc_def(id), .quest_def(id), .magia_def(id)  (Dictionary, {} erro)
##             sis.monstros_do_andar(z), sis.tabela_spawn(z)  # ids / pesos
##             sis.npcs_da_cidade("Capital Miragem"), sis.quests_da_cidade(...)
## Loot:       sis.rolar_loot("lobo", andar) -> [[item_id, qtd], ...] (puro)
##             sis.corpos -> corpos com loot; sis.pegar_loot_corpo(idx) -> resto
## Mochila:    sis.mochila_adicionar(id, qtd) -> bool (slots+peso)
##             sis.mochila_adicionar_parcial(id, qtd) -> int (quanto coube)
##             sis.mochila_contar(id), sis.mochila_remover(id, qtd)
##             sis.peso_total(), sis.peso_maximo(), sis.slots_usados()
##             sis.guardar_na_sacola(slot_sacola, id, qtd) / retirar_da_sacola(...)
## Trade:      sis.catalogo_npc(npc_id) -> [{id,nome,preco}] (preco p/ jogador)
##             sis.comprar(npc_id, item_id, qtd) -> Dictionary {ok, motivo, total}
##             sis.vender(npc_id, item_id, qtd)  -> Dictionary {ok, motivo, total}
##             sis.vender_loot(npc_id) -> int ouro (ja creditado no jogador)
## Quests:     sis.aceitar_quest(id), sis.entregar_quest(id) -> Dictionary
##             sis.entregar_quests() -> [[titulo, ouro, xp]] (so ativas prontas)
##             sis.quest_atual() -> String p/ HUD; sis.progresso_quest(id)
## Skills:     sis.nivel_skill("Espada"), sis.ganhar_skill_xp(idx, qtd)
##             (sobe usando: bater=arma, apanhar com escudo=Escudo, magia=Magia,
##              andar=Velocidade via sis.registrar_movimento(distancia))
## Save:       sis.salvar() / sis.carregar()  (user://, offline)
##             sis.serializar() -> Dictionary / sis.desserializar(dict)
##             (p/ main fundir no save dele; inclui posicao/andar/mochila/
##              equipamento/quests/skills/ouro/nivel/hp/mp)
## Estado:     sis.jogador (Dictionary), sis.mochila, sis.equipamento,
##             sis.skill_xp, sis.quests_feitas, sis.resumo_mochila()
##
## MIGRACAO do sistemas2048 (main.gd atual): nomes compativeis mantidos
## (rolar_loot, mochila_*, preco_compra/venda, vender_loot, entregar_quests,
## quest_atual, ganhar_skill_xp, nivel_por_xp, nome_item, resumo_mochila).
## Diferenca: aqui o OURO e o XP sao do sis.jogador — vender_loot/
## entregar_quests JA creditam; main NAO deve somar de novo no gold/xp dele.
## ENEMY_TYPES do main deve virar povoar_hunt()/monstros_ativos (uid=chave
## do no). Monstro e autoritativo aqui (hp/pos/estado); main so desenha.
##
## SINAIS: monstro_ferido(uid, dano, hp_restante), monstro_morreu(uid, id, xp),
## jogador_ferido(dano, fonte_id, tipo), jogador_morreu(perda_xp, perda_ouro),
## nivel_subiu(nivel), skill_subiu(nome, nivel), quest_aceita(id),
## quest_completada(id, titulo, ouro, xp), item_obtido(id, qtd),
## ouro_mudou(total), magia_lancada(magia_id, uid_alvo), loot_no_corpo(idx)

signal monstro_ferido(uid: int, dano: int, hp_restante: int)
signal monstro_morreu(uid: int, monstro_id: String, xp: int)
signal jogador_ferido(dano: int, fonte_id: String, tipo: String)
signal jogador_morreu(perda_xp: int, perda_ouro: int)
signal nivel_subiu(nivel: int)
signal skill_subiu(nome: String, nivel: int)
signal quest_aceita(quest_id: String)
signal quest_completada(quest_id: String, titulo: String, ouro: int, xp: int)
signal item_obtido(item_id: String, qtd: int)
signal ouro_mudou(total: int)
signal magia_lancada(magia_id: String, uid_alvo: int)
signal loot_no_corpo(indice: int)

# ---------------- itens ----------------
# id -> [nome, preco_base, empilha_max, peso(kg), tipo, ataque, defesa, cura, mana]
# tipo: moeda|consumivel|comida|arma_espada|arma_machado|arma_clava|
#       arma_distancia|arma_magia|municao|armadura|escudo|container|loot|quest
const ITENS := {
    "moeda": ["Moeda de Ouro", 1, 100000, 0.01, "moeda", 0, 0, 0, 0],
    "pocao_vida": ["Pocao de Vida", 50, 100, 0.3, "consumivel", 0, 0, 90, 0],
    "pocao_vida_grande": ["Pocao de Vida Grande", 160, 50, 0.5, "consumivel", 0, 0, 260, 0],
    "pocao_mana": ["Pocao de Mana", 60, 100, 0.3, "consumivel", 0, 0, 0, 70],
    "pocao_mana_grande": ["Pocao de Mana Grande", 190, 50, 0.5, "consumivel", 0, 0, 0, 200],
    "pao": ["Pao da Capital", 8, 50, 0.2, "comida", 0, 0, 0, 0],
    "carne_assada": ["Carne Assada", 25, 50, 0.4, "comida", 0, 0, 0, 0],
    "flecha": ["Flecha de Madeira", 3, 100, 0.05, "municao", 0, 0, 0, 0],
    "espada_curta": ["Espada Curta", 120, 1, 2.5, "arma_espada", 14, 0, 0, 0],
    "espada_longa": ["Espada Longa do Ferreiro", 900, 1, 3.5, "arma_espada", 34, 0, 0, 0],
    "lamina_cristal": ["Lamina de Cristal", 4200, 1, 2.0, "arma_espada", 52, 0, 0, 0],
    "machado_guerra": ["Machado de Guerra", 750, 1, 5.0, "arma_machado", 38, 0, 0, 0],
    "clava_pesada": ["Clava Pesada", 300, 1, 4.5, "arma_clava", 26, 0, 0, 0],
    "arco_curto": ["Arco Curto", 450, 1, 1.8, "arma_distancia", 28, 0, 0, 0],
    "cajado_miragem": ["Cajado da Miragem", 1500, 1, 2.2, "arma_magia", 30, 0, 0, 0],
    "tunica": ["Tunica de Tecido", 60, 1, 1.5, "armadura", 0, 3, 0, 0],
    "cota_malha": ["Cota de Malha", 800, 1, 8.0, "armadura", 0, 11, 0, 0],
    "armadura_placas": ["Armadura de Placas", 3500, 1, 14.0, "armadura", 0, 20, 0, 0],
    "escudo_madeira": ["Escudo de Madeira", 90, 1, 3.0, "escudo", 0, 6, 0, 0],
    "escudo_ferro": ["Escudo de Ferro", 1100, 1, 6.0, "escudo", 0, 15, 0, 0],
    "sacola": ["Sacola de Couro", 80, 1, 0.8, "container", 0, 0, 0, 0],
    "mochila_grande": ["Mochila Grande", 600, 1, 2.0, "container", 0, 0, 0, 0],
    "pele_lobo": ["Pele de Lobo", 25, 50, 0.6, "loot", 0, 0, 0, 0],
    "presa": ["Presa Curva", 40, 50, 0.2, "loot", 0, 0, 0, 0],
    "teia": ["Teia Grossa", 35, 50, 0.2, "loot", 0, 0, 0, 0],
    "capuz_bandido": ["Capuz Rasgado", 70, 20, 0.4, "loot", 0, 0, 0, 0],
    "ferrao_escorpiao": ["Ferrao de Escorpiao", 90, 50, 0.2, "loot", 0, 0, 0, 0],
    "pele_cobra": ["Pele de Cobra", 65, 50, 0.5, "loot", 0, 0, 0, 0],
    "faixa_mumia": ["Faixa de Tumulo", 140, 50, 0.3, "loot", 0, 0, 0, 0],
    "pele_branca": ["Pele Branca da Neve", 110, 50, 0.7, "loot", 0, 0, 0, 0],
    "chifre_yeti": ["Chifre de Yeti", 320, 20, 1.0, "loot", 0, 0, 0, 0],
    "cristal_neve": ["Cristal da Neve", 260, 20, 0.5, "loot", 0, 0, 0, 0],
    "veneno_sapo": ["Veneno de Sapo", 85, 50, 0.2, "loot", 0, 0, 0, 0],
    "couro_crocodilo": ["Couro de Crocodilo", 180, 20, 1.2, "loot", 0, 0, 0, 0],
    "erva_pantano": ["Erva do Pantano", 70, 50, 0.2, "loot", 0, 0, 0, 0],
    "escama_fogo": ["Escama de Fogo", 240, 50, 0.4, "loot", 0, 0, 0, 0],
    "nucleo_lava": ["Nucleo de Lava", 480, 20, 0.8, "loot", 0, 0, 0, 0],
    "cauda_rato": ["Cauda de Rato", 12, 50, 0.1, "loot", 0, 0, 0, 0],
    "asa_morcego": ["Asa de Morcego", 45, 50, 0.2, "loot", 0, 0, 0, 0],
    "osso": ["Osso Antigo", 30, 50, 0.4, "loot", 0, 0, 0, 0],
    "minerio_ferro": ["Minerio de Ferro", 95, 50, 1.5, "loot", 0, 0, 0, 0],
    "olho_aranha": ["Olho de Aranha da Caverna", 130, 50, 0.1, "loot", 0, 0, 0, 0],
    "machado_quebrado": ["Machado Orc Quebrado", 160, 20, 2.0, "loot", 0, 0, 0, 0],
    "totem_xama": ["Totem do Xama", 380, 20, 0.6, "loot", 0, 0, 0, 0],
    "couro_troll": ["Couro Grosso de Troll", 290, 20, 1.5, "loot", 0, 0, 0, 0],
    "chifre_minotauro": ["Chifre de Minotauro", 520, 20, 1.0, "loot", 0, 0, 0, 0],
    "elmo_enferrujado": ["Elmo Enferrujado", 640, 10, 2.5, "loot", 0, 0, 0, 0],
    "carne_podre": ["Carne Podre", 40, 50, 0.5, "loot", 0, 0, 0, 0],
    "ectoplasma": ["Ectoplasma Frio", 420, 20, 0.2, "loot", 0, 0, 0, 0],
    "presa_vampiro": ["Presa de Vampiro", 780, 20, 0.2, "loot", 0, 0, 0, 0],
    "gema_sombria": ["Gema Sombria", 1250, 10, 0.3, "loot", 0, 0, 0, 0],
    "cristal_miragem": ["Cristal da Miragem", 900, 20, 0.5, "loot", 0, 0, 0, 0],
    "nucleo_gelo": ["Nucleo de Gelo", 980, 20, 0.8, "loot", 0, 0, 0, 0],
    "escama_dragao": ["Escama de Dragao", 1600, 10, 1.0, "loot", 0, 0, 0, 0],
    "chifre_demonio": ["Chifre de Demonio", 2100, 10, 0.8, "loot", 0, 0, 0, 0],
    "coracao_lava": ["Coracao de Lava", 3200, 5, 1.2, "loot", 0, 0, 0, 0],
    "escama_anciao": ["Escama do Anciao", 8000, 5, 2.0, "quest", 0, 0, 0, 0],
    "fragmento_guardiao": ["Fragmento do Guardiao", 12000, 1, 1.0, "quest", 0, 0, 0, 0],
}
# container -> [slots, peso_max kg]
const CONTAINERS := {"sacola": [8, 25.0], "mochila_grande": [24, 90.0]}

# ---------------- monstros ----------------
# id -> [nome, hunt, andar_min, andar_max, hp, dano_min, dano_max, defesa,
#        xp, velocidade(tiles/s), visao, alcance_ataque, cadencia(s),
#        foge_abaixo(0=nunca), ajuda_raio(0=nao chama), magia_tipo,
#        magia_dano_max, magia_alcance, magia_chance(%), cor_hex, escala, boss]
const MONSTROS := {
    # superficie z7 — floresta/capital
    "lobo": ["Lobo", "floresta", 7, 7, 90, 4, 16, 3, 35, 3.6, 9.0, 1.7, 1.8, 0.15, 10.0, "", 0, 0.0, 0, "8a8d94", 0.9, false],
    "aranha": ["Aranha", "floresta", 7, 7, 70, 3, 14, 2, 30, 3.2, 8.0, 1.7, 1.6, 0.0, 0.0, "veneno", 8, 1.8, 25, "4a3566", 0.8, false],
    "bandido": ["Bandido", "floresta", 7, 7, 150, 8, 26, 6, 80, 3.4, 10.0, 1.7, 2.0, 0.25, 12.0, "", 0, 0.0, 0, "6e4a2f", 1.0, false],
    # superficie z7 — deserto/oasis
    "escorpiao": ["Escorpiao", "deserto", 7, 7, 110, 6, 22, 7, 55, 3.0, 8.0, 1.7, 1.9, 0.0, 0.0, "veneno", 12, 1.8, 30, "d99a33", 0.9, false],
    "cobra": ["Cobra do Deserto", "deserto", 7, 7, 80, 5, 18, 3, 45, 3.8, 8.0, 1.7, 1.5, 0.2, 0.0, "veneno", 10, 1.8, 35, "b8a04a", 0.7, false],
    "mumia": ["Mumia", "deserto", 7, 7, 320, 12, 38, 10, 220, 2.4, 9.0, 1.7, 2.2, 0.0, 0.0, "sombra", 30, 6.0, 30, "cbb98a", 1.05, false],
    # superficie z7 — neve
    "lobo_branco": ["Lobo Branco", "neve", 7, 7, 140, 8, 28, 5, 90, 3.8, 10.0, 1.7, 1.7, 0.15, 11.0, "", 0, 0.0, 0, "eef2f5", 0.95, false],
    "yeti": ["Yeti", "neve", 7, 7, 520, 18, 55, 14, 420, 2.8, 9.0, 1.9, 2.3, 0.0, 0.0, "gelo", 40, 5.0, 25, "dfeaf2", 1.5, false],
    "bandido_gelo": ["Bandido do Gelo", "neve", 7, 7, 240, 12, 36, 9, 160, 3.4, 10.0, 6.5, 2.1, 0.25, 12.0, "", 0, 0.0, 0, "5a7d9e", 1.0, false],
    # superficie z7 — pantano
    "sapo_venenoso": ["Sapo Venenoso", "pantano", 7, 7, 100, 4, 16, 3, 50, 2.8, 8.0, 1.7, 1.8, 0.0, 0.0, "veneno", 16, 4.5, 40, "5da33c", 0.8, false],
    "crocodilo": ["Crocodilo", "pantano", 7, 7, 380, 16, 50, 13, 300, 3.0, 8.0, 1.9, 2.2, 0.0, 0.0, "", 0, 0.0, 0, "3f6b35", 1.3, false],
    "bruxa": ["Bruxa do Pantano", "pantano", 7, 7, 300, 8, 24, 6, 380, 3.1, 11.0, 1.7, 2.0, 0.3, 0.0, "veneno", 55, 7.0, 55, "6b3f7d", 1.0, false],
    # superficie z7 — vulcao
    "lagarto_fogo": ["Lagarto de Fogo", "vulcao", 7, 7, 420, 16, 52, 12, 460, 3.3, 9.0, 1.8, 2.0, 0.1, 0.0, "fogo", 45, 5.0, 35, "c94f26", 1.2, false],
    "elemental_lava": ["Elemental de Lava", "vulcao", 7, 7, 700, 20, 65, 18, 800, 2.5, 10.0, 1.9, 2.4, 0.0, 0.0, "fogo", 80, 6.0, 45, "e06a1e", 1.5, false],
    # cavernas z8-9
    "rato": ["Rato de Caverna", "cavernas", 8, 9, 35, 2, 8, 1, 15, 3.9, 7.0, 1.6, 1.4, 0.3, 8.0, "", 0, 0.0, 0, "7d7268", 0.6, false],
    "morcego": ["Morcego", "cavernas", 8, 9, 55, 3, 12, 2, 25, 4.4, 8.0, 1.6, 1.4, 0.2, 9.0, "", 0, 0.0, 0, "4a4458", 0.65, false],
    "esqueleto": ["Esqueleto", "cavernas", 8, 9, 160, 8, 28, 6, 110, 3.0, 9.0, 1.7, 2.0, 0.0, 0.0, "", 0, 0.0, 0, "e3ded0", 1.0, false],
    "goblin_mineiro": ["Goblin Mineiro", "cavernas", 8, 9, 190, 9, 30, 7, 140, 3.5, 9.0, 1.7, 1.8, 0.35, 12.0, "", 0, 0.0, 0, "6f9e4a", 0.85, false],
    "aranha_caverna": ["Aranha de Caverna", "cavernas", 8, 9, 260, 12, 40, 8, 230, 3.6, 10.0, 1.8, 1.8, 0.0, 0.0, "veneno", 28, 2.0, 35, "33244a", 1.1, false],
    # masmorras z10-11
    "orc_guerreiro": ["Orc Guerreiro", "masmorras", 10, 11, 450, 18, 58, 14, 420, 3.2, 10.0, 1.8, 2.0, 0.1, 13.0, "", 0, 0.0, 0, "4a7d35", 1.15, false],
    "orc_xama": ["Orc Xama", "masmorras", 10, 11, 380, 10, 30, 8, 520, 3.1, 11.0, 1.7, 2.0, 0.35, 13.0, "raio", 70, 7.0, 55, "5d8a3a", 1.05, false],
    "troll": ["Troll", "masmorras", 10, 11, 850, 24, 78, 16, 750, 2.7, 9.0, 2.0, 2.4, 0.0, 0.0, "", 0, 0.0, 0, "5e7a5a", 1.6, false],
    "minotauro": ["Minotauro", "masmorras", 10, 11, 1100, 30, 95, 20, 1100, 3.3, 10.0, 1.9, 2.1, 0.0, 0.0, "", 0, 0.0, 0, "8a5a35", 1.5, false],
    "cavaleiro_morto_vivo": ["Cavaleiro Morto-Vivo", "masmorras", 10, 11, 1400, 34, 110, 26, 1500, 3.0, 11.0, 1.9, 2.0, 0.0, 10.0, "sombra", 60, 6.0, 30, "5a5f6e", 1.2, false],
    # catacumbas z12
    "zumbi": ["Zumbi", "catacumbas", 12, 12, 900, 26, 85, 14, 950, 2.4, 9.0, 1.8, 2.3, 0.0, 9.0, "veneno", 30, 1.9, 30, "6e8a5a", 1.05, false],
    "fantasma": ["Fantasma", "catacumbas", 12, 12, 750, 20, 70, 10, 1200, 3.7, 11.0, 1.8, 1.9, 0.0, 0.0, "sombra", 85, 6.5, 50, "bcd2e8", 1.0, false],
    "vampiro": ["Vampiro", "catacumbas", 12, 12, 1600, 36, 120, 22, 2200, 3.8, 12.0, 1.8, 1.8, 0.2, 0.0, "sombra", 110, 7.0, 50, "7d2438", 1.1, false],
    "lich_menor": ["Lich Menor", "catacumbas", 12, 12, 2000, 28, 90, 20, 3200, 3.0, 12.0, 1.8, 2.0, 0.2, 12.0, "sombra", 150, 8.0, 60, "3a2f5e", 1.2, false],
    # gruta de cristal z13
    "golem_cristal": ["Golem de Cristal", "cristal", 13, 13, 2800, 42, 140, 34, 4200, 2.5, 10.0, 2.1, 2.4, 0.0, 0.0, "cristal", 110, 6.0, 40, "7fd4d9", 1.7, false],
    "elemental_gelo": ["Elemental de Gelo", "cristal", 13, 13, 2400, 36, 125, 24, 4600, 2.9, 11.0, 1.9, 2.2, 0.0, 0.0, "gelo", 160, 7.5, 55, "a8e2f2", 1.5, false],
    "dragao_jovem": ["Dragao Jovem", "cristal", 13, 13, 3400, 48, 165, 30, 6500, 3.4, 12.0, 2.2, 2.1, 0.1, 0.0, "sopro_gelo", 190, 7.0, 45, "4a8ab8", 2.0, false],
    # lava z14
    "demonio_fogo": ["Demonio de Fogo", "lava", 14, 14, 4200, 58, 200, 34, 9500, 3.6, 12.0, 2.0, 1.9, 0.0, 11.0, "fogo", 220, 7.5, 55, "a8261e", 1.6, false],
    "elemental_maior": ["Elemental Maior", "lava", 14, 14, 5600, 64, 220, 42, 12000, 2.6, 11.0, 2.2, 2.4, 0.0, 0.0, "fogo", 260, 7.0, 50, "e04a12", 2.0, false],
    "dragao_lava": ["Dragao de Lava", "lava", 14, 14, 6500, 72, 250, 40, 16000, 3.3, 12.0, 2.3, 2.1, 0.0, 0.0, "sopro_fogo", 300, 7.5, 50, "c93a1a", 2.3, false],
    # fundo z15 — bosses
    "dragao_anciao": ["Dragao Anciao", "fundo", 15, 15, 12000, 90, 320, 55, 40000, 3.2, 14.0, 2.5, 2.0, 0.0, 0.0, "sopro_fogo", 420, 8.5, 55, "8a1e14", 2.8, true],
    "guardiao_miragem": ["Guardiao da Miragem", "fundo", 15, 15, 15000, 100, 360, 65, 60000, 3.5, 15.0, 2.4, 1.9, 0.0, 0.0, "cristal", 500, 9.0, 60, "2e6e8a", 2.6, true],
}
# loot: monstro_id -> [[item_id, chance %, min, max], ...]
const LOOT := {
    "lobo": [["pele_lobo", 90, 1, 1], ["presa", 30, 1, 1], ["carne_assada", 20, 1, 1]],
    "aranha": [["teia", 65, 1, 2], ["presa", 25, 1, 1]],
    "bandido": [["moeda", 90, 15, 70], ["capuz_bandido", 45, 1, 1], ["pocao_vida", 15, 1, 1]],
    "escorpiao": [["ferrao_escorpiao", 60, 1, 1], ["moeda", 40, 5, 30]],
    "cobra": [["pele_cobra", 65, 1, 1], ["presa", 35, 1, 2]],
    "mumia": [["faixa_mumia", 70, 1, 2], ["moeda", 80, 60, 220], ["gema_sombria", 6, 1, 1]],
    "lobo_branco": [["pele_branca", 75, 1, 1], ["cristal_neve", 20, 1, 1], ["presa", 30, 1, 1]],
    "yeti": [["chifre_yeti", 55, 1, 1], ["cristal_neve", 60, 1, 2], ["pele_branca", 50, 1, 2]],
    "bandido_gelo": [["moeda", 90, 40, 140], ["capuz_bandido", 40, 1, 1], ["flecha", 50, 5, 20]],
    "sapo_venenoso": [["veneno_sapo", 70, 1, 2], ["erva_pantano", 30, 1, 1]],
    "crocodilo": [["couro_crocodilo", 70, 1, 1], ["presa", 50, 1, 2], ["carne_assada", 40, 1, 2]],
    "bruxa": [["erva_pantano", 70, 1, 3], ["pocao_mana", 35, 1, 1], ["moeda", 75, 50, 180]],
    "lagarto_fogo": [["escama_fogo", 70, 1, 2], ["moeda", 60, 40, 150]],
    "elemental_lava": [["nucleo_lava", 55, 1, 1], ["escama_fogo", 60, 1, 3], ["moeda", 70, 80, 260]],
    "rato": [["cauda_rato", 60, 1, 1], ["moeda", 35, 1, 10]],
    "morcego": [["asa_morcego", 65, 1, 2]],
    "esqueleto": [["osso", 80, 1, 2], ["moeda", 60, 10, 50]],
    "goblin_mineiro": [["minerio_ferro", 65, 1, 3], ["moeda", 70, 20, 90], ["pocao_vida", 12, 1, 1]],
    "aranha_caverna": [["olho_aranha", 55, 1, 2], ["teia", 70, 1, 3]],
    "orc_guerreiro": [["machado_quebrado", 50, 1, 1], ["moeda", 90, 60, 220], ["pocao_vida", 18, 1, 1]],
    "orc_xama": [["totem_xama", 55, 1, 1], ["pocao_mana", 40, 1, 1], ["moeda", 85, 80, 280]],
    "troll": [["couro_troll", 65, 1, 2], ["moeda", 70, 70, 300], ["carne_assada", 50, 1, 2]],
    "minotauro": [["chifre_minotauro", 60, 1, 1], ["moeda", 85, 150, 500], ["pocao_vida_grande", 15, 1, 1]],
    "cavaleiro_morto_vivo": [["elmo_enferrujado", 55, 1, 1], ["moeda", 90, 200, 650], ["escudo_ferro", 4, 1, 1]],
    "zumbi": [["carne_podre", 70, 1, 2], ["moeda", 65, 80, 320]],
    "fantasma": [["ectoplasma", 60, 1, 2], ["moeda", 70, 100, 400]],
    "vampiro": [["presa_vampiro", 65, 1, 2], ["moeda", 90, 300, 900], ["pocao_vida_grande", 25, 1, 1]],
    "lich_menor": [["gema_sombria", 60, 1, 2], ["cajado_miragem", 5, 1, 1], ["moeda", 95, 500, 1400]],
    "golem_cristal": [["cristal_miragem", 75, 1, 3], ["moeda", 80, 400, 1100]],
    "elemental_gelo": [["nucleo_gelo", 65, 1, 2], ["cristal_neve", 60, 1, 3], ["moeda", 80, 400, 1200]],
    "dragao_jovem": [["escama_dragao", 80, 1, 2], ["cristal_miragem", 60, 1, 2], ["moeda", 100, 900, 2400]],
    "demonio_fogo": [["chifre_demonio", 65, 1, 2], ["moeda", 95, 900, 2600], ["pocao_mana_grande", 30, 1, 1]],
    "elemental_maior": [["coracao_lava", 50, 1, 1], ["nucleo_lava", 80, 2, 4], ["moeda", 95, 1200, 3200]],
    "dragao_lava": [["escama_dragao", 90, 2, 4], ["coracao_lava", 45, 1, 1], ["moeda", 100, 2000, 5000], ["lamina_cristal", 4, 1, 1]],
    "dragao_anciao": [["escama_anciao", 100, 1, 3], ["escama_dragao", 100, 3, 6], ["moeda", 100, 8000, 16000], ["armadura_placas", 25, 1, 1]],
    "guardiao_miragem": [["fragmento_guardiao", 100, 1, 1], ["cristal_miragem", 100, 5, 10], ["moeda", 100, 12000, 24000], ["lamina_cristal", 40, 1, 1]],
}
# hunt -> [nome, andar_min, andar_max, nivel_recomendado, descricao, [monstros]]
const HUNTS := {
    "floresta": ["Floresta da Capital", 7, 7, 1, "Lobos e bandidos rondam as estradas da Capital.", ["lobo", "aranha", "bandido"]],
    "deserto": ["Deserto do Oasis", 7, 7, 8, "Areia quente, ferrao e tumulos esquecidos.", ["escorpiao", "cobra", "mumia"]],
    "neve": ["Terras da Neve", 7, 7, 10, "Frio que morde e gente que rouba no branco.", ["lobo_branco", "yeti", "bandido_gelo"]],
    "pantano": ["Pantano do Sul", 7, 7, 10, "Agua parada, veneno e uma bruxa que nao gosta de visita.", ["sapo_venenoso", "crocodilo", "bruxa"]],
    "vulcao": ["Encostas do Vulcao", 7, 7, 18, "Pedra quente e criatura feita de fogo.", ["lagarto_fogo", "elemental_lava"]],
    "cavernas": ["Cavernas Rasas", 8, 9, 5, "Primeiro subsolo: rato, morcego e goblin minerando no escuro.", ["rato", "morcego", "esqueleto", "goblin_mineiro", "aranha_caverna"]],
    "masmorras": ["Masmorras de Pedra", 10, 11, 22, "Orc organizado, troll faminto e cavaleiro que nao descansa.", ["orc_guerreiro", "orc_xama", "troll", "minotauro", "cavaleiro_morto_vivo"]],
    "catacumbas": ["Catacumbas", 12, 12, 35, "Onde o reino enterrava quem nao devia voltar.", ["zumbi", "fantasma", "vampiro", "lich_menor"]],
    "cristal": ["Gruta de Cristal", 13, 13, 48, "Cristal que anda, gelo que pensa e dragao novo.", ["golem_cristal", "elemental_gelo", "dragao_jovem"]],
    "lava": ["Rios de Lava", 14, 14, 60, "Perto do fundo, o chao e so uma sugestao.", ["demonio_fogo", "elemental_maior", "dragao_lava"]],
    "fundo": ["Fundo da Miragem", 15, 15, 75, "Dois guardioes antigos. Ninguem desce aqui por acidente.", ["dragao_anciao", "guardiao_miragem"]],
}
# nomes antigos do main.gd/sistemas2048 -> id novo (rolar_loot aceita os dois)
const ALIAS_MONSTRO := {
    "Lobo": "lobo", "Aranha": "aranha", "Esqueleto": "esqueleto",
    "Orc": "orc_guerreiro", "Fantasma": "fantasma", "Escorpiao": "escorpiao",
    "Dragao da Miragem": "dragao_anciao",
}

# ---------------- NPCs de trade (18 cidades do mapa1024) ----------------
# id -> [nome, cidade, profissao, [tipos que compra], mult_preco_venda_ao_npc,
#        mult_preco_compra_do_npc, [itens que vende], fala PT-BR nossa]
const NPCS := {
    "ancia_luma": ["Ancia Luma", "Capital Miragem", "Ancia", [], 0.0, 1.0, [],
        "A Miragem nao entrega nada de graca, menino. Traga prova do seu trabalho."],
    "comerciante_capital": ["Rui do Balcao", "Capital Miragem", "Comerciante",
        ["loot"], 1.0, 1.0,
        ["pocao_vida", "pocao_mana", "pao", "carne_assada", "flecha", "sacola"],
        "Compro couro, presa e tranqueira de cacada. Pocao tem no balcao."],
    "ferreiro_capital": ["Bento Ferreiro", "Capital Miragem", "Ferreiro",
        ["loot", "arma_espada", "arma_machado", "arma_clava", "armadura", "escudo"], 0.9, 1.0,
        ["espada_curta", "espada_longa", "machado_guerra", "clava_pesada",
         "cota_malha", "escudo_madeira", "escudo_ferro", "mochila_grande"],
        "Aco bom dura mais que promessa. Traga minerio que eu pago bem."],
    "maga_capital": ["Sibila das Runas", "Capital Miragem", "Maga",
        ["loot"], 0.85, 1.1,
        ["pocao_mana", "pocao_mana_grande", "cajado_miragem", "tunica"],
        "Mana nao se compra com pressa. Mas pocao, sim, aqui."],
    "cacadora_neve": ["Inga da Neve", "Cidade da Neve", "Cacadora",
        ["loot"], 1.15, 1.05,
        ["pocao_vida", "carne_assada", "flecha", "arco_curto", "sacola"],
        "Pele branca vale ouro aqui. Yeti, so com juizo e pocao."],
    "guia_floresta": ["Tomas do Mato", "Cidade da Floresta", "Guia",
        ["loot"], 1.1, 1.0,
        ["pocao_vida", "pao", "flecha", "arco_curto"],
        "Teia grossa segura carga melhor que corda. Traga que eu compro."],
    "marinheiro_porto": ["Velho Caio", "Vila do Porto", "Marinheiro",
        ["loot"], 1.05, 1.0,
        ["pocao_vida", "pocao_mana", "pao", "carne_assada", "sacola"],
        "Morcego de caverna? Asa serve pra vela remendada. Pago na hora."],
    "ferreira_vulcao": ["Marta da Forja", "Forja do Vulcao", "Ferreira",
        ["loot", "arma_espada", "armadura", "escudo"], 1.2, 1.05,
        ["pocao_vida_grande", "espada_longa", "armadura_placas", "escudo_ferro"],
        "Nucleo de lava mantem minha forja acesa. Traga e saia rico."],
    "mercador_oasis": ["Salim do Oasis", "Oasis do Sul", "Mercador",
        ["loot"], 1.15, 1.0,
        ["pocao_vida", "pocao_mana", "pao", "carne_assada", "flecha"],
        "Ferrao de escorpiao vira remedio na mao certa. Na minha, por exemplo."],
    "herbalista_pantano": ["Dona Zefa", "Porto do Pantano", "Herbalista",
        ["loot"], 1.2, 1.0,
        ["pocao_vida", "pocao_mana", "pocao_vida_grande", "tunica"],
        "Veneno de sapo, na dose certa, cura. Na errada, enterra. Traga com cuidado."],
    "banqueiro_capital": ["Otavio do Cofre", "Capital Miragem", "Banqueiro",
        ["loot"], 0.95, 1.0, ["sacola", "mochila_grande"],
        "Ouro guardado nao enferruja. Loot eu compro, mas sem pressa no preco."],
    "taverneiro_capital": ["Seu Bira", "Capital Miragem", "Taverneiro",
        ["loot"], 0.9, 0.95, ["pao", "carne_assada", "pocao_vida"],
        "Senta, come um pao e conta onde foi a cacada. Historia boa vale desconto."],
    "sacerdote_capital": ["Padre Anselmo", "Capital Miragem", "Sacerdote",
        [], 0.0, 1.0, ["pocao_vida", "pocao_mana"],
        "A Miragem cobra caro de quem desce sem preparo. Leve pocao e volte vivo."],
    "capitao_capital": ["Capitao Viana", "Capital Miragem", "Capitao da Guarda",
        ["loot", "arma_espada", "escudo"], 0.9, 1.05,
        ["espada_curta", "escudo_madeira", "pocao_vida"],
        "Estrada segura e cidade viva. Bandido na rota, me traga o capuz como prova."],
    "pescador_porto": ["Ze da Rede", "Vila do Porto", "Pescador",
        ["loot"], 1.05, 0.95, ["pao", "carne_assada", "pocao_vida"],
        "Peixe nao morde quem espera. Rato de porao, esse morde. Cuidado la embaixo."],
    "lenhador_floresta": ["Beto Machado", "Cidade da Floresta", "Lenhador",
        ["loot"], 1.05, 1.0, ["machado_guerra", "pao", "pocao_vida"],
        "Madeira boa, machado afiado e aranha longe da trilha. E so isso que eu peco."],
    "mineiro_vulcao": ["Duda Picareta", "Forja do Vulcao", "Mineira",
        ["loot"], 1.15, 1.0, ["pocao_vida", "pocao_mana", "sacola"],
        "Minerio de ferro sai da pedra e do goblin. Dos dois, o goblin reclama mais."],
    "alquimista_pantano": ["Lia do Frasco", "Porto do Pantano", "Alquimista",
        ["loot"], 1.15, 1.05, ["pocao_mana", "pocao_mana_grande", "pocao_vida"],
        "Erva do pantano, veneno de sapo e um frasco limpo: remedio pra qualquer febre."],
    "arqueira_neve": ["Sonia Flecha", "Cidade da Neve", "Arqueira",
        ["loot"], 1.1, 1.0, ["flecha", "arco_curto", "pocao_vida"],
        "No branco, quem nao mira duas vezes vira almoco do lobo. Flecha tem aqui."],
    "cigana_oasis": ["Madame Zara", "Oasis do Sul", "Vidente",
        ["loot"], 1.0, 1.1, ["pocao_mana", "pocao_vida"],
        "Vejo areia, tumulo e ouro no seu caminho. Nessa ordem, se tiver juizo."],
    "prefeito_colinas": ["Prefeito Ramos", "Vila das Colinas", "Prefeito",
        ["loot"], 1.0, 1.0, ["pao", "pocao_vida", "sacola"],
        "Colina pequena, estrada grande. Quem mantem a rota aberta e bem-vindo aqui."],
    "ferreiro_colinas": ["Nico Ferradura", "Vila das Colinas", "Ferreiro",
        ["loot", "arma_machado", "arma_clava", "escudo"], 1.0, 1.0,
        ["clava_pesada", "escudo_madeira", "pocao_vida"],
        "Ferradura, clava e escudo: o basico bem feito dura a viagem inteira."],
    "mercadora_rio": ["Clara do Rio", "Cidade do Rio", "Mercadora",
        ["loot"], 1.05, 1.0, ["pocao_vida", "pocao_mana", "pao", "flecha"],
        "O rio traz mercadoria e leva problema. Loot de cacada eu compro na margem."],
    "pescador_rio": ["Tiao Anzol", "Cidade do Rio", "Pescador",
        ["loot"], 1.1, 0.95, ["carne_assada", "pao", "pocao_vida"],
        "Crocodilo rio acima, peixe rio abaixo. Escolhe bem onde molha o pe."],
    "capitao_costa": ["Capita Marina", "Porto da Costa", "Capita do Porto",
        ["loot", "arma_espada", "armadura"], 1.05, 1.05,
        ["espada_longa", "cota_malha", "pocao_vida_grande"],
        "Costa leste nao perdoa distraido. Orc e escorpiao rondam a encosta do vulcao."],
    "mercador_costa": ["Ramon do Cais", "Porto da Costa", "Mercador",
        ["loot"], 1.1, 1.0, ["pocao_vida", "pocao_mana", "carne_assada", "sacola"],
        "Barco chega, barco sai, e o preco do loot sobe. Aproveita a mare."],
    "fazendeira_campo": ["Dona Rosa", "Vila do Campo", "Fazendeira",
        ["loot"], 1.0, 0.9, ["pao", "carne_assada", "pocao_vida"],
        "Lobo come a galinha e bandido come a colheita. Ajuda aqui que a vila paga."],
    "taverneiro_campo": ["Seu Chico", "Vila do Campo", "Taverneiro",
        ["loot"], 0.95, 0.95, ["pao", "carne_assada", "pocao_mana"],
        "Quarto limpo, sopa quente e rumor fresco: a taverna do campo tem tudo."],
    "mineiro_chefe": ["Chefe Braga", "Cidade das Minas", "Chefe da Mina",
        ["loot"], 1.2, 1.0, ["pocao_vida_grande", "mochila_grande", "sacola"],
        "A mina rende ferro e problema em igual medida. Traga minerio que eu pago o dobro."],
    "ferreira_minas": ["Vera Bigorna", "Cidade das Minas", "Ferreira",
        ["loot", "arma_machado", "armadura", "escudo"], 1.1, 1.0,
        ["machado_guerra", "armadura_placas", "escudo_ferro"],
        "Ferro daqui vira armadura que aguenta o fundo. So nao aguenta pressa."],
    "prefeita_norte": ["Prefeita Iara", "Vila do Norte", "Prefeita",
        ["loot"], 1.05, 1.0, ["pocao_vida", "pao", "sacola", "flecha"],
        "Vila do Norte vive da mata e da estrada da neve. Lobo demais la fora."],
    "cacador_norte": ["Rui Cacador", "Vila do Norte", "Cacador",
        ["loot"], 1.1, 1.0, ["arco_curto", "flecha", "pocao_vida"],
        "Teia e pele pagam a lenha do inverno. Traga que eu compro."],
    "capita_praia": ["Capita Luna", "Cidade da Praia", "Capita do Porto",
        ["loot", "arma_espada", "escudo"], 1.05, 1.05,
        ["espada_curta", "escudo_madeira", "pocao_vida_grande"],
        "Bandido na costa rouba carga e some na mata. Capuz dele vale recompensa."],
    "mercador_praia": ["Beto do Cais", "Cidade da Praia", "Mercador",
        ["loot"], 1.1, 0.95, ["pocao_vida", "pocao_mana", "pao", "carne_assada"],
        "Loot de cacada gira rapido no cais. Preco justo, sem enrolacao."],
    "guia_serra": ["Sara da Serra", "Vila da Serra", "Guia",
        ["loot"], 1.15, 1.0, ["pocao_vida", "flecha", "arco_curto", "sacola"],
        "Serra gelada nao perdoa bota furada nem pocao esquecida."],
    "ferreiro_serra": ["Otto Bigorna", "Vila da Serra", "Ferreiro",
        ["loot", "arma_machado", "armadura", "escudo"], 1.1, 1.0,
        ["machado_guerra", "cota_malha", "escudo_ferro", "pocao_vida"],
        "Osso antigo vira cabo de ferramenta boa. Traga dos esqueletos da serra."],
    "pescadora_lago": ["Nina do Lago", "Cidade do Lago", "Pescadora",
        ["loot"], 1.05, 0.95, ["pao", "carne_assada", "pocao_vida"],
        "Lobo na margem espanta peixe e pescador. Limpa la que a cidade agradece."],
    "mercadora_lago": ["Val do Lago", "Cidade do Lago", "Mercadora",
        ["loot"], 1.1, 1.0, ["pocao_vida", "pocao_mana", "flecha", "sacola"],
        "Presa e teia vendem bem pra quem desce pro pantano."],
    "mercador_dunas": ["Yusuf das Dunas", "Cidade das Dunas", "Mercador",
        ["loot"], 1.2, 1.0, ["pocao_vida", "pocao_mana", "pao", "flecha"],
        "Ferrao e presa do deserto valem mais aqui que no oasis. Confere."],
    "guia_dunas": ["Farah da Areia", "Cidade das Dunas", "Guia",
        ["loot"], 1.1, 1.0, ["pocao_vida_grande", "carne_assada", "sacola"],
        "Duna muda de lugar, escorpiao nao. Anda com pocao e olho aberto."],
    "capitao_sul": ["Capitao Roque", "Porto do Sul", "Capitao do Porto",
        ["loot", "arma_espada", "armadura"], 1.1, 1.05,
        ["espada_longa", "cota_malha", "pocao_vida_grande"],
        "Orc na costa do sul fecha a rota do porto. Machado quebrado e a prova."],
    "alquimista_sul": ["Cida do Frasco", "Porto do Sul", "Alquimista",
        ["loot"], 1.15, 1.05, ["pocao_mana", "pocao_mana_grande", "pocao_vida"],
        "Teia grossa filtra remedio melhor que pano. Traga das aranhas da costa."],
}
const CIDADES := ["Capital Miragem", "Cidade da Neve", "Cidade da Floresta",
    "Vila do Porto", "Forja do Vulcao", "Oasis do Sul", "Porto do Pantano",
    "Vila das Colinas", "Cidade do Rio", "Porto da Costa", "Vila do Campo",
    "Cidade das Minas", "Vila do Norte", "Cidade da Praia", "Vila da Serra",
    "Cidade do Lago", "Cidade das Dunas", "Porto do Sul"]

# ---------------- quests (1 por cidade + final do fundo) ----------------
# [id, titulo, cidade, npc_id, descricao, tipo(coletar|matar), alvo, qtd,
#  recompensa_ouro, recompensa_xp, item_recompensa, qtd_item, nivel_min, pre_req]
const QUESTS := [
    ["q_capital", "Peles pra Capital", "Capital Miragem", "ancia_luma",
     "Os lobos cercaram a estrada da Capital e o coureiro ficou sem material. Cace lobos na floresta e traga as peles pra Ancia Luma.",
     "coletar", "pele_lobo", 8, 300, 250, "pocao_vida", 3, 1, ""],
    ["q_floresta", "Teia pra Carga", "Cidade da Floresta", "guia_floresta",
     "Tomas amarra a carga das carroças com teia grossa de aranha. Junte teia na floresta e entregue pra ele na Cidade da Floresta.",
     "coletar", "teia", 10, 350, 300, "flecha", 30, 3, ""],
    ["q_porto", "Asas pro Remendo", "Vila do Porto", "marinheiro_porto",
     "O Velho Caio remenda vela com asa de morcego das cavernas rasas. Desca um andar, cace morcegos e volte pra Vila do Porto.",
     "coletar", "asa_morcego", 10, 500, 450, "sacola", 1, 5, ""],
    ["q_oasis", "Remedio de Ferrao", "Oasis do Sul", "mercador_oasis",
     "Salim faz remedio com ferrao de escorpiao do deserto. Traga ferrao bastante e ele paga em ouro vivo no Oasis do Sul.",
     "coletar", "ferrao_escorpiao", 8, 900, 800, "pocao_mana", 3, 8, ""],
    ["q_neve", "Cristal da Neve", "Cidade da Neve", "cacadora_neve",
     "Inga precisa de cristal da neve pra marcar a trilha segura no branco. Lobo branco e yeti carregam esse cristal no pelo.",
     "coletar", "cristal_neve", 5, 1600, 1400, "pocao_vida_grande", 2, 10, ""],
    ["q_pantano", "Veneno na Dose Certa", "Porto do Pantano", "herbalista_pantano",
     "Dona Zefa destila veneno de sapo pra remedio do porto. Colete o veneno no pantano e entregue sem derramar uma gota.",
     "coletar", "veneno_sapo", 10, 1800, 1600, "pocao_mana_grande", 2, 10, ""],
    ["q_vulcao", "Forja Acesa", "Forja do Vulcao", "ferreira_vulcao",
     "A forja da Marta so acende com nucleo de lava de verdade. Enfrente o elemental nas encostas e traga o nucleo ainda quente.",
     "coletar", "nucleo_lava", 3, 3500, 3000, "escudo_ferro", 1, 18, ""],
    # cadeia principal da historia: Capital -> cidades -> bosses do fundo
    ["hist_1", "Historia I: Estradas Cercadas", "Capital Miragem", "ancia_luma",
     "A Ancia conta que a Miragem esta fechando as estradas. Prove que aguenta a floresta: derrote lobos fora dos muros.",
     "matar", "lobo", 10, 500, 500, "pocao_vida", 5, 2, "q_capital"],
    ["hist_2", "Historia II: Recado pro Porto", "Vila do Porto", "marinheiro_porto",
     "Leve o recado da Ancia ao Velho Caio e limpe as cavernas rasas de esqueletos no caminho.",
     "matar", "esqueleto", 8, 900, 900, "pocao_mana", 4, 6, "hist_1"],
    ["hist_3", "Historia III: Areia e Tumulos", "Oasis do Sul", "mercador_oasis",
     "Salim viu mumias saindo dos tumulos do deserto. Derrote-as e traga faixas como prova.",
     "coletar", "faixa_mumia", 6, 2200, 2000, "pocao_vida_grande", 2, 14, "hist_2"],
    ["hist_4", "Historia IV: Branco Silencioso", "Cidade da Neve", "cacadora_neve",
     "Inga perdeu caçadores pro yeti. Cace o branco e volte com chifres.",
     "coletar", "chifre_yeti", 3, 4000, 3600, "arco_curto", 1, 18, "hist_3"],
    ["hist_5", "Historia V: A Bruxa do Pantano", "Porto do Pantano", "herbalista_pantano",
     "A bruxa esta envenenando o porto. Dona Zefa pede que voce a enfrente.",
     "matar", "bruxa", 3, 5500, 5000, "pocao_mana_grande", 3, 20, "hist_4"],
    ["hist_6", "Historia VI: Orcs Organizados", "Cidade da Floresta", "guia_floresta",
     "Tomas achou bandeira orc nas masmorras. Quebre a guarda deles.",
     "matar", "orc_guerreiro", 10, 8000, 7500, "espada_longa", 1, 26, "hist_5"],
    ["hist_7", "Historia VII: Mortos que Andam", "Capital Miragem", "ancia_luma",
     "As catacumbas acordaram. A Ancia manda descer e calar os vampiros.",
     "matar", "vampiro", 5, 14000, 13000, "cota_malha", 1, 36, "hist_6"],
    ["hist_8", "Historia VIII: Cristal Vivo", "Forja do Vulcao", "ferreira_vulcao",
     "Marta quer cristal da gruta pra forjar a lamina que fere o Guardiao.",
     "coletar", "cristal_miragem", 5, 20000, 19000, "lamina_cristal", 1, 46, "hist_7"],
    ["hist_9", "Historia IX: O Dragao Anciao", "Capital Miragem", "ancia_luma",
     "Antes do Guardiao, o Dragao Anciao guarda o fundo. Derrote ele.",
     "matar", "dragao_anciao", 1, 35000, 32000, "armadura_placas", 1, 58, "hist_8"],
    # secundarias por cidade
    ["sec_capital", "Bandidos da Estrada", "Capital Miragem", "comerciante_capital",
     "Rui perdeu duas carroças pros bandidos da floresta. De um jeito neles.",
     "matar", "bandido", 8, 700, 650, "pocao_vida", 4, 4, ""],
    ["sec_forja_capital", "Minerio pro Bento", "Capital Miragem", "ferreiro_capital",
     "Bento paga bem por minerio de ferro dos goblins mineiros.",
     "coletar", "minerio_ferro", 10, 900, 800, "escudo_madeira", 1, 6, ""],
    ["sec_neve", "Peles Brancas", "Cidade da Neve", "cacadora_neve",
     "Inga compra pele branca pra roupa de inverno da cidade.",
     "coletar", "pele_branca", 8, 1500, 1300, "pocao_vida", 4, 11, ""],
    ["sec_floresta", "Aranhas da Mata", "Cidade da Floresta", "guia_floresta",
     "Aranha demais na trilha das carroças. Tomas pede limpeza.",
     "matar", "aranha", 12, 650, 600, "flecha", 40, 3, ""],
    ["sec_porto", "Ratos do Porão", "Vila do Porto", "marinheiro_porto",
     "Rato de caverna entrou no armazem do porto. Caio quer caudas.",
     "coletar", "cauda_rato", 12, 450, 420, "pao", 6, 3, ""],
    ["sec_oasis", "Cobras na Trilha", "Oasis do Sul", "mercador_oasis",
     "Cobra do deserto fechou a trilha do oasis. Salim paga pela limpeza.",
     "matar", "cobra", 10, 1100, 1000, "pocao_mana", 3, 9, ""],
    ["sec_pantano", "Couro de Crocodilo", "Porto do Pantano", "herbalista_pantano",
     "Zefa faz bolsa de remedio com couro de crocodilo do pantano.",
     "coletar", "couro_crocodilo", 6, 2000, 1800, "pocao_vida_grande", 2, 14, ""],
    ["sec_vulcao", "Escamas de Fogo", "Forja do Vulcao", "ferreira_vulcao",
     "Escama de lagarto de fogo reveste a forja da Marta.",
     "coletar", "escama_fogo", 10, 3200, 3000, "pocao_vida_grande", 3, 20, ""],
    ["q_colinas", "Estrada das Colinas", "Vila das Colinas", "prefeito_colinas",
     "O Prefeito Ramos quer a rota norte aberta: lobos rondam as colinas entre a Capital e a neve.",
     "matar", "lobo", 8, 600, 550, "pocao_vida", 3, 3, ""],
    ["q_rio", "Margem Limpa", "Cidade do Rio", "mercadora_rio",
     "Clara perdeu carga pros bandidos da margem. De um jeito neles e traga os capuzes.",
     "coletar", "capuz_bandido", 5, 800, 700, "pocao_mana", 3, 5, ""],
    ["q_costa", "Encosta Segura", "Porto da Costa", "capitao_costa",
     "A Capita Marina quer a encosta do vulcao limpa de escorpioes pra caravana passar.",
     "matar", "escorpiao", 8, 2400, 2100, "pocao_vida_grande", 2, 12, ""],
    ["q_campo", "Plantacao a Salvo", "Vila do Campo", "fazendeira_campo",
     "Lobos da planicie estao atacando o gado da Dona Rosa. Limpe a area ao norte da vila.",
     "matar", "lobo", 8, 500, 450, "pao", 6, 2, ""],
    ["q_minas", "Ferro da Mina", "Cidade das Minas", "mineiro_chefe",
     "O Chefe Braga paga o dobro por minerio de ferro. Goblin mineiro carrega bastante.",
     "coletar", "minerio_ferro", 12, 1600, 1400, "mochila_grande", 1, 8, ""],
    ["sec_colinas", "Aranhas da Rota", "Vila das Colinas", "ferreiro_colinas",
     "Aranha na rota norte espanta carrocas. Nico pede limpeza da trilha.",
     "matar", "aranha", 10, 700, 620, "flecha", 30, 4, ""],
    ["sec_rio", "Couro de Crocodilo do Rio", "Cidade do Rio", "pescador_rio",
     "Tiao quer couro de crocodilo rio acima pra remendar a canoa.",
     "coletar", "couro_crocodilo", 5, 1500, 1300, "pocao_vida_grande", 2, 10, ""],
    ["sec_costa", "Presas da Costa", "Porto da Costa", "mercador_costa",
     "Ramon compra presa curva de lobo e orc pra vender no cais.",
     "coletar", "presa", 10, 1300, 1150, "pocao_mana_grande", 2, 9, ""],
    ["sec_campo", "Bandidos do Celeiro", "Vila do Campo", "taverneiro_campo",
     "Bandido rondando o celeiro a noite. Seu Chico paga por capuz como prova.",
     "coletar", "capuz_bandido", 6, 900, 800, "carne_assada", 4, 5, ""],
    ["sec_minas", "Goblins na Galeria", "Cidade das Minas", "ferreira_minas",
     "Goblin mineiro tomou a galeria leste. Vera quer a mina livre de novo.",
     "matar", "goblin_mineiro", 10, 1800, 1600, "escudo_ferro", 1, 11, ""],
    ["q_fundo", "O Guardiao da Miragem", "Capital Miragem", "ancia_luma",
     "No fundo, quinze andares abaixo da praca, o Guardiao segura a Miragem fechada. Derrote ele e traga um fragmento como prova. A Ancia espera.",
     "matar", "guardiao_miragem", 1, 50000, 40000, "lamina_cristal", 1, 60, "hist_9"],
    ["q_norte", "Lobos da Mata do Norte", "Vila do Norte", "prefeita_norte",
     "A Prefeita Iara quer a mata ao sul da Vila do Norte limpa de lobos pra estrada reabrir.",
     "matar", "lobo", 10, 900, 800, "pocao_vida", 4, 4, ""],
    ["sec_norte", "Teia pro Inverno", "Vila do Norte", "cacador_norte",
     "Rui amarra lenha e carga com teia de aranha da mata do norte.",
     "coletar", "teia", 10, 850, 750, "flecha", 40, 4, ""],
    ["q_praia", "Bandidos da Costa", "Cidade da Praia", "capita_praia",
     "A Capita Luna paga por capuz de bandido da costa oeste como prova.",
     "coletar", "capuz_bandido", 6, 1100, 950, "pocao_vida_grande", 2, 6, ""],
    ["sec_praia", "Aranhas do Cais", "Cidade da Praia", "mercador_praia",
     "Aranha demais perto do cais espanta comprador. Beto pede limpeza.",
     "matar", "aranha", 12, 800, 700, "pocao_mana", 3, 4, ""],
    ["q_serra", "Esqueletos da Serra", "Vila da Serra", "guia_serra",
     "Esqueleto descendo a serra gelada fechou a trilha da Vila da Serra.",
     "matar", "esqueleto", 8, 1800, 1600, "pocao_vida_grande", 2, 10, ""],
    ["sec_serra", "Ossos pra Forja", "Vila da Serra", "ferreiro_serra",
     "Otto faz cabo de ferramenta com osso antigo dos esqueletos da serra.",
     "coletar", "osso", 10, 1500, 1300, "escudo_ferro", 1, 9, ""],
    ["q_lago", "Margem do Lago Limpa", "Cidade do Lago", "pescadora_lago",
     "Lobos na margem do lago estao atacando pescadores. Nina pede ajuda.",
     "matar", "lobo", 10, 1000, 900, "carne_assada", 6, 5, ""],
    ["sec_lago", "Presas do Lago", "Cidade do Lago", "mercadora_lago",
     "Val compra presa curva pra vender pra cacador do pantano.",
     "coletar", "presa", 10, 950, 850, "pocao_mana_grande", 2, 6, ""],
    ["q_dunas", "Ferroes das Dunas", "Cidade das Dunas", "mercador_dunas",
     "Yusuf paga o melhor preco por ferrao de escorpiao das dunas do oeste.",
     "coletar", "ferrao_escorpiao", 10, 1600, 1400, "pocao_mana", 4, 9, ""],
    ["sec_dunas", "Cobras nas Dunas", "Cidade das Dunas", "guia_dunas",
     "Cobra do deserto na trilha das dunas. Farah quer a rota segura.",
     "matar", "cobra", 10, 1400, 1250, "pocao_vida_grande", 2, 9, ""],
    ["q_sul", "Orcs da Costa do Sul", "Porto do Sul", "capitao_sul",
     "O Capitao Roque quer machado orc quebrado como prova da costa limpa.",
     "coletar", "machado_quebrado", 5, 3200, 2800, "espada_longa", 1, 16, ""],
    ["sec_sul", "Teia da Costa", "Porto do Sul", "alquimista_sul",
     "Cida filtra remedio com teia grossa das aranhas da costa do sul.",
     "coletar", "teia", 12, 2200, 1900, "pocao_mana_grande", 3, 13, ""],
]

# ---------------- magias do jogador (nomes nossos) ----------------
# id -> [nome, mana, cooldown_s, nivel_min, dano_min, dano_max, alcance,
#        area_raio(0=alvo unico), cura, tipo]
const MAGIAS := {
    "toque_restaurador": ["Toque Restaurador", 20, 4.0, 5, 0, 0, 0.0, 0.0, 120, "cura"],
    "chama_miragem": ["Chama da Miragem", 25, 2.5, 8, 40, 90, 7.0, 2.5, 0, "fogo"],
    "lanca_gelo": ["Lanca de Gelo", 30, 3.0, 12, 70, 150, 8.0, 0.0, 0, "gelo"],
    "raio_curto": ["Raio Curto", 45, 4.0, 20, 110, 230, 8.0, 0.0, 0, "raio"],
    "onda_cristal": ["Onda de Cristal", 70, 6.0, 32, 160, 340, 6.0, 3.5, 0, "cristal"],
    "restauracao_maior": ["Restauracao Maior", 60, 8.0, 30, 0, 0, 0.0, 0.0, 420, "cura"],
    # vocacao: cavaleiro
    "golpe_escudo": ["Golpe de Escudo", 15, 5.0, 6, 50, 110, 2.2, 0.0, 0, "fisico"],
    "furia_capital": ["Furia da Capital", 40, 9.0, 24, 140, 300, 3.2, 2.6, 0, "fisico"],
    # vocacao: arqueiro
    "flecha_perfurante": ["Flecha Perfurante", 18, 4.0, 6, 60, 130, 8.5, 0.0, 0, "distancia"],
    "chuva_flechas": ["Chuva de Flechas", 45, 9.0, 26, 130, 280, 8.0, 3.2, 0, "distancia"],
    # vocacao: mago
    "bola_fogo": ["Bola de Fogo", 35, 4.5, 10, 90, 190, 8.0, 2.2, 0, "fogo"],
    "tempestade_miragem": ["Tempestade da Miragem", 90, 12.0, 40, 240, 520, 7.0, 4.0, 0, "raio"],
    # vocacao: druida
    "cura_natureza": ["Cura da Natureza", 25, 5.0, 6, 0, 0, 0.0, 0.0, 220, "cura"],
    "raizes_pantano": ["Raizes do Pantano", 38, 7.0, 20, 110, 240, 7.5, 3.0, 0, "veneno"],
}
# vocacao -> [nome, descricao, mult_hp, mult_mp, arma_inicial, [magias]]
const VOCACOES := {
    "cavaleiro": ["Cavaleiro", "Tanque de espada e escudo. Muita vida, magia curta.", 1.45, 0.7, "espada_curta",
        ["golpe_escudo", "toque_restaurador", "furia_capital"]],
    "arqueiro": ["Arqueiro", "Dano a distancia e velocidade. Usa flechas.", 1.0, 1.0, "arco_curto",
        ["flecha_perfurante", "toque_restaurador", "chuva_flechas"]],
    "mago": ["Mago", "Magia de area devastadora, pouca vida.", 0.75, 1.8, "cajado_miragem",
        ["chama_miragem", "lanca_gelo", "bola_fogo", "tempestade_miragem"]],
    "druida": ["Druida", "Cura forte e veneno da natureza.", 1.05, 1.45, "cajado_miragem",
        ["cura_natureza", "lanca_gelo", "raizes_pantano", "restauracao_maior"]],
}
# companheiros NPC de party/guild offline (sem online/servidor)
const COMPANHEIROS := {
    "ivo": ["Ivo Escudeiro", "cavaleiro", 180, 40, 26],
    "lia": ["Lia Arqueira", "arqueiro", 130, 60, 34],
    "sibila": ["Sibila Aprendiz", "mago", 100, 130, 46],
    "zefa": ["Zefa Curandeira", "druida", 120, 110, 20],
}
const GUILD_NOME := "Guilda da Miragem"
const CASA_PRECO := 5000
const MOVEIS_CASA := {"cama": ["Cama", 400], "mesa": ["Mesa de Carvalho", 250],
    "tapete": ["Tapete Vermelho", 300], "lareira": ["Lareira", 600],
    "estante": ["Estante de Livros", 450], "trofeu": ["Trofeu de Cacada", 800]}

const SKILLS := ["Espada", "Machado", "Clava", "Distancia", "Escudo",
    "Magia", "Velocidade"]
const SAVE_PATH := "user://h4miragem_sistemas1024_save.json"
const VERSAO_SAVE := 1
const CAPACIDADE_SLOTS := 20
const PESO_BASE := 120.0  # kg que o jogador carrega sem mochila grande equipada
const CD_ATAQUE_JOGADOR := 2.0  # turno continuo classico
const ALCANCE_MELEE := 1.9
const ALCANCE_DISTANCIA := 7.0
const ALCANCE_ARMA_MAGIA := 6.0
const RESPAWN_PADRAO := 25.0  # hunt inicial nao pode secar
const RESPAWN_BOSS := 3600.0
const CORPO_EXPIRA := 180.0

var rng := RandomNumberGenerator.new()
var pode_andar_cb: Callable  # (x:int, z:int, andar:int) -> bool; vazio = tudo andavel
var jogador := {}
var mochila: Array = []       # [{id, qtd}] ou [{id, qtd:1, conteudo:[...]}]
var capacidade := CAPACIDADE_SLOTS
var equipamento := {"arma": "espada_curta", "armadura": "tunica",
    "escudo": "escudo_madeira", "mochila": ""}
var skill_xp: Array = [0, 0, 0, 0, 0, 0, 0]
var quests_estado := {}       # id -> {estado, progresso}
var quests_feitas: Array = [] # ids entregues (compat sistemas2048)
var vocacao := ""             # cavaleiro|arqueiro|mago|druida ("" = nao escolheu)
var casa := {"propria": false, "moveis": [], "bau": []}  # casa do jogador
var guild := {"nome": "", "nivel": 0, "contribuicao": 0}
var party: Array = []         # ids de COMPANHEIROS (NPCs offline)
var monstros_ativos: Array = []
var corpos: Array = []        # [{pos:Vector2, andar, itens:[[id,qtd]], expira}]
var alvo_uid := -1
var _proximo_uid := 1
var _cd_ataque := 0.0
var _cds_magia := {}
var _efeitos: Array = []      # [{tipo, dano_tick, restante, tick_cd, fonte}]
var _saciedade := 0.0         # segundos de regen de comida
var _dist_acumulada := 0.0
var _tempo := 0.0

func _init() -> void:
    rng.seed = 2027
    jogador = {"nome": "H4YZ1N", "nivel": 1, "xp": 0, "hp": 150, "hp_max": 150,
        "mp": 50, "mp_max": 50, "ouro": 100, "pos": Vector2(1024, 1040),
        "andar": 7, "mortes": 0, "kills": 0, "vocacao": ""}
    mochila_adicionar("pocao_vida", 3)
    mochila_adicionar("pao", 2)

func definir_seed(s: int) -> void:
    rng.seed = s

func definir_posicao_jogador(pos: Vector2, andar: int) -> void:
    jogador["pos"] = pos
    jogador["andar"] = andar

# ---------------- catalogos ----------------
static func item_def(id: String) -> Dictionary:
    if not ITENS.has(id):
        return {}
    var r: Array = ITENS[id]
    return {"id": id, "nome": String(r[0]), "preco": int(r[1]),
        "empilha": int(r[2]), "peso": float(r[3]), "tipo": String(r[4]),
        "ataque": int(r[5]), "defesa": int(r[6]), "cura": int(r[7]),
        "mana": int(r[8])}

static func nome_item(id: String) -> String:
    return String(ITENS[id][0]) if ITENS.has(id) else id

static func monstro_def(id: String) -> Dictionary:
    id = String(ALIAS_MONSTRO.get(id, id))
    if not MONSTROS.has(id):
        return {}
    var r: Array = MONSTROS[id]
    return {"id": id, "nome": String(r[0]), "hunt": String(r[1]),
        "andar_min": int(r[2]), "andar_max": int(r[3]), "hp": int(r[4]),
        "dano_min": int(r[5]), "dano_max": int(r[6]), "defesa": int(r[7]),
        "xp": int(r[8]), "velocidade": float(r[9]), "visao": float(r[10]),
        "alcance": float(r[11]), "cadencia": float(r[12]),
        "foge_abaixo": float(r[13]), "ajuda_raio": float(r[14]),
        "magia_tipo": String(r[15]), "magia_dano": int(r[16]),
        "magia_alcance": float(r[17]), "magia_chance": int(r[18]),
        "cor": Color.html(String(r[19])), "escala": float(r[20]),
        "boss": bool(r[21]), "loot": LOOT.get(id, [])}

static func hunt_def(id: String) -> Dictionary:
    if not HUNTS.has(id):
        return {}
    var r: Array = HUNTS[id]
    return {"id": id, "nome": String(r[0]), "andar_min": int(r[1]),
        "andar_max": int(r[2]), "nivel_recomendado": int(r[3]),
        "descricao": String(r[4]), "monstros": (r[5] as Array).duplicate()}

static func npc_def(id: String) -> Dictionary:
    if not NPCS.has(id):
        return {}
    var r: Array = NPCS[id]
    return {"id": id, "nome": String(r[0]), "cidade": String(r[1]),
        "profissao": String(r[2]), "compra_tipos": (r[3] as Array).duplicate(),
        "mult_venda": float(r[4]), "mult_compra": float(r[5]),
        "vende": (r[6] as Array).duplicate(), "fala": String(r[7])}

static func quest_def(id: String) -> Dictionary:
    for q in QUESTS:
        if String(q[0]) == id:
            return {"id": id, "titulo": String(q[1]), "cidade": String(q[2]),
                "npc": String(q[3]), "descricao": String(q[4]),
                "tipo": String(q[5]), "alvo": String(q[6]), "qtd": int(q[7]),
                "ouro": int(q[8]), "xp": int(q[9]),
                "item_recompensa": String(q[10]), "qtd_item": int(q[11]),
                "nivel_min": int(q[12]), "pre_req": String(q[13])}
    return {}

static func magia_def(id: String) -> Dictionary:
    if not MAGIAS.has(id):
        return {}
    var r: Array = MAGIAS[id]
    return {"id": id, "nome": String(r[0]), "mana": int(r[1]),
        "cooldown": float(r[2]), "nivel_min": int(r[3]),
        "dano_min": int(r[4]), "dano_max": int(r[5]),
        "alcance": float(r[6]), "area": float(r[7]), "cura": int(r[8]),
        "tipo": String(r[9])}

func monstros_do_andar(andar: int) -> Array:
    var saida: Array = []
    for id in MONSTROS.keys():
        var d := monstro_def(String(id))
        if andar >= int(d["andar_min"]) and andar <= int(d["andar_max"]):
            saida.append(String(id))
    return saida

## Pesos de spawn do andar (boss raro, resto igual). [{id, peso}]
func tabela_spawn(andar: int) -> Array:
    var saida: Array = []
    for id in monstros_do_andar(andar):
        saida.append({"id": id, "peso": 1 if bool(monstro_def(id)["boss"]) else 10})
    return saida

func npcs_da_cidade(cidade: String) -> Array:
    var saida: Array = []
    for id in NPCS.keys():
        if String(NPCS[id][1]) == cidade:
            saida.append(npc_def(String(id)))
    return saida

func quests_da_cidade(cidade: String) -> Array:
    var saida: Array = []
    for q in QUESTS:
        if String(q[2]) == cidade:
            saida.append(quest_def(String(q[0])))
    return saida

# ---------------- niveis / skills ----------------
static func xp_total_para_nivel_jogador(nivel: int) -> int:
    return 0 if nivel <= 1 else int(100.0 * pow(float(nivel - 1), 2.2))

static func nivel_jogador_por_xp(xp: int) -> int:
    var n := 1
    while xp_total_para_nivel_jogador(n + 1) <= xp:
        n += 1
    return n

static func xp_para_nivel(nivel: int) -> int:  # skill (compat 2048)
    return 0 if nivel <= 1 else int(30.0 * pow(float(nivel - 1), 2.0))

static func nivel_por_xp(xp: int) -> int:  # skill (compat 2048)
    var n := 1
    while xp_para_nivel(n + 1) <= xp:
        n += 1
    return n

func nivel_skill(nome: String) -> int:
    var idx := SKILLS.find(nome)
    return nivel_por_xp(int(skill_xp[idx])) if idx >= 0 else 0

## Soma xp de skill; devolve novo nivel se subiu, senao 0 (compat 2048).
func ganhar_skill_xp(idx: int, qtd: int) -> int:
    if idx < 0 or idx >= SKILLS.size() or qtd <= 0:
        return 0
    var antes := nivel_por_xp(int(skill_xp[idx]))
    skill_xp[idx] = int(skill_xp[idx]) + qtd
    var depois := nivel_por_xp(int(skill_xp[idx]))
    if depois > antes:
        skill_subiu.emit(SKILLS[idx], depois)
        return depois
    return 0

func _treinar(nome: String, qtd: int) -> void:
    ganhar_skill_xp(SKILLS.find(nome), qtd)

func registrar_movimento(distancia: float) -> void:
    _dist_acumulada += absf(distancia)
    while _dist_acumulada >= 20.0:
        _dist_acumulada -= 20.0
        _treinar("Velocidade", 1)

func velocidade_jogador() -> float:
    return 9.0 + float(nivel_skill("Velocidade") - 1) * 0.15

func _recalcular_maximos() -> void:
    var n := int(jogador["nivel"])
    var hp_ant := int(jogador["hp_max"])
    var mp_ant := int(jogador["mp_max"])
    var mult_hp := 1.0
    var mult_mp := 1.0
    if VOCACOES.has(vocacao):
        mult_hp = float(VOCACOES[vocacao][2])
        mult_mp = float(VOCACOES[vocacao][3])
    jogador["hp_max"] = int(round(float(150 + (n - 1) * 15) * mult_hp))
    jogador["mp_max"] = int(round(float(50 + (n - 1) * 10) * mult_mp))
    jogador["hp"] = clampi(int(jogador["hp"]) + int(jogador["hp_max"]) - hp_ant,
        1, int(jogador["hp_max"]))
    jogador["mp"] = clampi(int(jogador["mp"]) + int(jogador["mp_max"]) - mp_ant,
        0, int(jogador["mp_max"]))

func ganhar_xp_jogador(qtd: int) -> void:
    if qtd <= 0:
        return
    jogador["xp"] = int(jogador["xp"]) + qtd
    var novo := nivel_jogador_por_xp(int(jogador["xp"]))
    if novo > int(jogador["nivel"]):
        jogador["nivel"] = novo
        _recalcular_maximos()
        nivel_subiu.emit(novo)

func _mudar_ouro(delta: int) -> void:
    jogador["ouro"] = maxi(0, int(jogador["ouro"]) + delta)
    ouro_mudou.emit(int(jogador["ouro"]))

# ---------------- container / mochila ----------------
func peso_maximo() -> float:
    var extra := 0.0
    var mb := String(equipamento.get("mochila", ""))
    if CONTAINERS.has(mb):
        extra = float(CONTAINERS[mb][1])
    return PESO_BASE + extra

func slots_maximos() -> int:
    var mb := String(equipamento.get("mochila", ""))
    if CONTAINERS.has(mb):
        return maxi(capacidade, int(CONTAINERS[mb][0]))
    return capacidade

func slots_usados() -> int:
    return mochila.size()

func _peso_slots(slots: Array) -> float:
    var total := 0.0
    for s in slots:
        var d := item_def(String(s.get("id", "")))
        if not d.is_empty():
            total += float(d["peso"]) * int(s.get("qtd", 0))
        if s.has("conteudo"):
            total += _peso_slots(s["conteudo"])
    return total

func peso_total() -> float:
    var total := _peso_slots(mochila)
    for slot in equipamento.keys():
        var id := String(equipamento[slot])
        if ITENS.has(id):
            total += float(item_def(id)["peso"])
    return total

func _contar_slots(slots: Array, id: String) -> int:
    var t := 0
    for s in slots:
        if String(s.get("id", "")) == id:
            t += int(s.get("qtd", 0))
        if s.has("conteudo"):
            t += _contar_slots(s["conteudo"], id)
    return t

func mochila_contar(id: String) -> int:
    return _contar_slots(mochila, id)

## Adiciona respeitando empilhamento, slots e peso. Devolve quanto coube.
func mochila_adicionar_parcial(id: String, qtd: int) -> int:
    if not ITENS.has(id) or qtd <= 0:
        return 0
    if id == "moeda":  # moeda vira ouro direto, nao ocupa slot
        _mudar_ouro(qtd)
        return qtd
    var d := item_def(id)
    var empilha := int(d["empilha"])
    var peso_un := float(d["peso"])
    var restante := qtd
    for s in mochila:
        if restante <= 0:
            break
        if String(s.get("id", "")) == id and not s.has("conteudo") \
                and int(s["qtd"]) < empilha:
            var cabe := mini(restante, empilha - int(s["qtd"]))
            if peso_un > 0.0:
                cabe = mini(cabe, int((peso_maximo() - peso_total()) / peso_un))
            if cabe > 0:
                s["qtd"] = int(s["qtd"]) + cabe
                restante -= cabe
    while restante > 0 and mochila.size() < slots_maximos():
        var n := mini(restante, empilha)
        if peso_un > 0.0:
            n = mini(n, int((peso_maximo() - peso_total()) / peso_un))
        if n <= 0:
            break
        var slot := {"id": id, "qtd": n}
        if String(d["tipo"]) == "container":
            slot["qtd"] = 1
            slot["conteudo"] = []
            n = 1
        mochila.append(slot)
        restante -= n
    var entrou := qtd - restante
    if entrou > 0:
        item_obtido.emit(id, entrou)
    return entrou

func mochila_adicionar(id: String, qtd: int) -> bool:
    # tudo-ou-nada: confere antes pra nao entrar metade sem querer
    if not ITENS.has(id) or qtd <= 0:
        return false
    if id == "moeda":
        return mochila_adicionar_parcial(id, qtd) == qtd
    var d := item_def(id)
    if peso_total() + float(d["peso"]) * qtd > peso_maximo() + 0.001:
        return false
    var livre := 0
    for s in mochila:
        if String(s.get("id", "")) == id and not s.has("conteudo"):
            livre += int(d["empilha"]) - int(s["qtd"])
    livre += (slots_maximos() - mochila.size()) * int(d["empilha"])
    if String(d["tipo"]) == "container":
        livre = slots_maximos() - mochila.size()
    if livre < qtd:
        return false
    return mochila_adicionar_parcial(id, qtd) == qtd

func _remover_slots(slots: Array, id: String, qtd: int) -> int:
    var restante := qtd
    var i := slots.size() - 1
    while i >= 0 and restante > 0:
        var s: Dictionary = slots[i]
        if s.has("conteudo"):
            restante -= _remover_slots(s["conteudo"], id, restante)
        if restante > 0 and String(s.get("id", "")) == id and not s.has("conteudo"):
            var tira := mini(restante, int(s["qtd"]))
            s["qtd"] = int(s["qtd"]) - tira
            restante -= tira
            if int(s["qtd"]) <= 0:
                slots.remove_at(i)
        i -= 1
    return qtd - restante

func mochila_remover(id: String, qtd: int) -> bool:
    if qtd <= 0 or mochila_contar(id) < qtd:
        return false
    return _remover_slots(mochila, id, qtd) == qtd

## Indice do slot de um container na mochila (-1 se nao tem).
## Use isto em vez de guardar indice: remover item desloca os slots.
func indice_container(item_id: String) -> int:
    for i in mochila.size():
        if String(mochila[i].get("id", "")) == item_id and mochila[i].has("conteudo"):
            return i
    return -1

## Guarda item dentro da sacola/mochila que esta no slot dado da mochila.
## Pegue o slot com indice_container() na hora de usar.
func guardar_na_sacola(slot_sacola: int, id: String, qtd: int) -> bool:
    if slot_sacola < 0 or slot_sacola >= mochila.size() or not ITENS.has(id):
        return false
    var sacola: Dictionary = mochila[slot_sacola]
    if not sacola.has("conteudo") or not CONTAINERS.has(String(sacola["id"])):
        return false
    if mochila_contar(id) < qtd:
        return false
    var limites: Array = CONTAINERS[String(sacola["id"])]
    var conteudo: Array = sacola["conteudo"]
    if _peso_slots(conteudo) + float(item_def(id)["peso"]) * qtd > float(limites[1]):
        return false
    var livre := 0
    for s in conteudo:
        if String(s.get("id", "")) == id:
            livre += int(item_def(id)["empilha"]) - int(s["qtd"])
    livre += (int(limites[0]) - conteudo.size()) * int(item_def(id)["empilha"])
    if livre < qtd or not mochila_remover(id, qtd):
        return false
    var restante := qtd
    for s in conteudo:
        if restante <= 0:
            break
        if String(s.get("id", "")) == id:
            var cabe := mini(restante, int(item_def(id)["empilha"]) - int(s["qtd"]))
            s["qtd"] = int(s["qtd"]) + cabe
            restante -= cabe
    while restante > 0:
        var n := mini(restante, int(item_def(id)["empilha"]))
        conteudo.append({"id": id, "qtd": n})
        restante -= n
    return true

func retirar_da_sacola(slot_sacola: int, id: String, qtd: int) -> bool:
    if slot_sacola < 0 or slot_sacola >= mochila.size():
        return false
    var sacola: Dictionary = mochila[slot_sacola]
    if not sacola.has("conteudo"):
        return false
    var conteudo: Array = sacola["conteudo"]
    if _contar_slots(conteudo, id) < qtd:
        return false
    # tira da sacola, tenta por na mochila; se nao couber, devolve
    _remover_slots(conteudo, id, qtd)
    if mochila_adicionar(id, qtd):
        return true
    conteudo.append({"id": id, "qtd": qtd})
    return false

func resumo_mochila() -> String:
    if mochila.is_empty():
        return "Mochila vazia"
    var partes: Array[String] = []
    for s in mochila:
        var linha := "%s x%d" % [nome_item(String(s["id"])), int(s["qtd"])]
        if s.has("conteudo") and not (s["conteudo"] as Array).is_empty():
            linha += " (%d dentro)" % (s["conteudo"] as Array).size()
        partes.append(linha)
    partes.append("Peso %.1f/%.0f kg · %d/%d slots" % [peso_total(),
        peso_maximo(), slots_usados(), slots_maximos()])
    return "\n".join(partes.slice(0, 7))

# ---------------- equipamento / consumivel ----------------
func ataque_total() -> int:
    var arma := String(equipamento.get("arma", ""))
    return int(item_def(arma).get("ataque", 5)) if ITENS.has(arma) else 5

func defesa_total() -> int:
    var total := 0
    for slot in ["armadura", "escudo"]:
        var id := String(equipamento.get(slot, ""))
        if ITENS.has(id):
            total += int(item_def(id)["defesa"])
    return total

func _slot_do_item(id: String) -> String:
    var tipo := String(item_def(id).get("tipo", ""))
    if tipo.begins_with("arma_"):
        return "arma"
    if tipo == "armadura":
        return "armadura"
    if tipo == "escudo":
        return "escudo"
    if tipo == "container" and id == "mochila_grande":
        return "mochila"
    return ""

func equipar(id: String) -> bool:
    var slot := _slot_do_item(id)
    if slot == "" or mochila_contar(id) < 1:
        return false
    var antigo := String(equipamento.get(slot, ""))
    if not mochila_remover(id, 1):
        return false
    equipamento[slot] = id
    if antigo != "" and ITENS.has(antigo):
        mochila_adicionar_parcial(antigo, 1)
    return true

func usar_item(id: String) -> Dictionary:
    var d := item_def(id)
    if d.is_empty() or mochila_contar(id) < 1:
        return {"ok": false, "motivo": "sem_item"}
    var tipo := String(d["tipo"])
    if tipo == "consumivel":
        if int(d["cura"]) > 0 and int(jogador["hp"]) >= int(jogador["hp_max"]):
            return {"ok": false, "motivo": "hp_cheio"}
        if int(d["mana"]) > 0 and int(jogador["mp"]) >= int(jogador["mp_max"]):
            return {"ok": false, "motivo": "mp_cheio"}
        mochila_remover(id, 1)
        jogador["hp"] = mini(int(jogador["hp_max"]), int(jogador["hp"]) + int(d["cura"]))
        jogador["mp"] = mini(int(jogador["mp_max"]), int(jogador["mp"]) + int(d["mana"]))
        return {"ok": true, "cura": int(d["cura"]), "mana": int(d["mana"])}
    if tipo == "comida":
        # comida cura na hora (v10.2: Felipe nao conseguia se curar)
        var cura_comida := 60 if id == "carne_assada" else 25
        if int(jogador["hp"]) >= int(jogador["hp_max"]):
            return {"ok": false, "motivo": "hp_cheio"}
        mochila_remover(id, 1)
        jogador["hp"] = mini(int(jogador["hp_max"]),
            int(jogador["hp"]) + cura_comida)
        _saciedade = 120.0 if id == "carne_assada" else 60.0
        return {"ok": true, "cura": cura_comida, "saciedade_s": _saciedade}
    return {"ok": false, "motivo": "nao_usavel"}

# ---------------- trade ----------------
static func preco_compra(id: String) -> int:  # jogador comprando (base)
    return int(ITENS[id][1]) if ITENS.has(id) else 0

static func preco_venda(id: String) -> int:  # jogador vendendo (base 60%)
    return maxi(1, int(ITENS[id][1]) * 6 / 10) if ITENS.has(id) else 0

func preco_compra_npc(npc_id: String, item_id: String) -> int:
    var npc := npc_def(npc_id)
    if npc.is_empty() or not ITENS.has(item_id):
        return 0
    return maxi(1, int(round(float(preco_compra(item_id)) * float(npc["mult_compra"]))))

func preco_venda_npc(npc_id: String, item_id: String) -> int:
    var npc := npc_def(npc_id)
    if npc.is_empty() or not ITENS.has(item_id):
        return 0
    if not (npc["compra_tipos"] as Array).has(String(item_def(item_id)["tipo"])):
        return 0
    return maxi(1, int(round(float(preco_venda(item_id)) * float(npc["mult_venda"]))))

func catalogo_npc(npc_id: String) -> Array:
    var npc := npc_def(npc_id)
    var saida: Array = []
    if npc.is_empty():
        return saida
    for item_id in npc["vende"]:
        var def := item_def(String(item_id))
        saida.append({"id": String(item_id), "nome": nome_item(String(item_id)),
            "preco": preco_compra_npc(npc_id, String(item_id)),
            "peso": float(def["peso"]), "tipo": String(def["tipo"]),
            "preco_venda": preco_venda_npc(npc_id, String(item_id)),
            "tenho": mochila_contar(String(item_id))})
    return saida

func comprar(npc_id: String, item_id: String, qtd: int) -> Dictionary:
    var npc := npc_def(npc_id)
    if npc.is_empty() or qtd <= 0:
        return {"ok": false, "motivo": "npc_invalido"}
    if not (npc["vende"] as Array).has(item_id):
        return {"ok": false, "motivo": "npc_nao_vende"}
    var total := preco_compra_npc(npc_id, item_id) * qtd
    if int(jogador["ouro"]) < total:
        return {"ok": false, "motivo": "sem_ouro", "total": total}
    if not mochila_adicionar(item_id, qtd):
        return {"ok": false, "motivo": "sem_espaco_ou_peso", "total": total}
    _mudar_ouro(-total)
    return {"ok": true, "total": total, "ouro": int(jogador["ouro"])}

func vender(npc_id: String, item_id: String, qtd: int) -> Dictionary:
    if qtd <= 0 or mochila_contar(item_id) < qtd:
        return {"ok": false, "motivo": "sem_item"}
    var unit := preco_venda_npc(npc_id, item_id)
    if unit <= 0:
        return {"ok": false, "motivo": "npc_nao_compra"}
    if not mochila_remover(item_id, qtd):
        return {"ok": false, "motivo": "sem_item"}
    var total := unit * qtd
    _mudar_ouro(total)
    return {"ok": true, "total": total, "ouro": int(jogador["ouro"])}

## Vende todo o loot (pro NPC dado, ou generico 60%). Ouro ja creditado.
func vender_loot(npc_id := "") -> int:
    var ids: Array = []
    for s in mochila:
        var id := String(s.get("id", ""))
        if String(item_def(id).get("tipo", "")) == "loot" and not ids.has(id):
            ids.append(id)
    var ouro := 0
    for id in ids:
        var q := mochila_contar(String(id))
        if npc_id != "":
            var r := vender(npc_id, String(id), q)
            if bool(r.get("ok", false)):
                ouro += int(r["total"])
        elif q > 0 and mochila_remover(String(id), q):
            ouro += preco_venda(String(id)) * q
    if npc_id == "" and ouro > 0:
        _mudar_ouro(ouro)
    return ouro

# ---------------- loot / corpo ----------------
## Rola loot; subsolo abaixo do z7 paga bonus de moeda. [[item_id, qtd]]
func rolar_loot(monstro_id: String, andar: int) -> Array:
    var id := String(ALIAS_MONSTRO.get(monstro_id, monstro_id))
    var saida: Array = []
    if not LOOT.has(id):
        return saida
    var bonus := 1.0 + maxf(0.0, float(andar - 7)) * 0.12
    for linha in LOOT[id]:
        if rng.randf() * 100.0 <= float(linha[1]):
            var q := rng.randi_range(int(linha[2]), int(linha[3]))
            if String(linha[0]) == "moeda":
                q = maxi(1, int(float(q) * bonus))
            saida.append([String(linha[0]), q])
    return saida

## Pega o loot do corpo idx respeitando peso/slots. Devolve o que sobrou.
func pegar_loot_corpo(idx: int) -> Array:
    if idx < 0 or idx >= corpos.size():
        return []
    var corpo: Dictionary = corpos[idx]
    var resto: Array = []
    for item in corpo["itens"]:
        var id := String(item[0])
        var q := int(item[1])
        var entrou := mochila_adicionar_parcial(id, q)
        if entrou < q:
            resto.append([id, q - entrou])
    corpo["itens"] = resto
    if resto.is_empty():
        corpos.remove_at(idx)
    return resto

# ---------------- spawn / instancias ----------------
func spawn_monstro(monstro_id: String, pos: Vector2, andar: int) -> int:
    var d := monstro_def(monstro_id)
    if d.is_empty():
        return -1
    var uid := _proximo_uid
    _proximo_uid += 1
    monstros_ativos.append({
        "uid": uid, "id": String(d["id"]), "nome": String(d["nome"]),
        "hunt": String(d["hunt"]), "hp": int(d["hp"]), "hp_max": int(d["hp"]),
        "pos": pos, "casa": pos, "andar": andar, "estado": "ocioso",
        "aggro": false, "ajuda_chamada": false, "cd_ataque": 0.0,
        "cd_magia": rng.randf_range(1.0, 3.0), "cd_patrulha": rng.randf_range(0.0, 3.0),
        "destino": pos, "respawn": 0.0, "boss": bool(d["boss"]),
        "cor": d["cor"], "escala": float(d["escala"]), "xp": int(d["xp"])})
    return uid

## Povoa uma hunt em anel ao redor do centro (main valida tile andavel
## via pode_andar_cb; posicao invalida e pulada). Devolve Array[uid].
func povoar_hunt(hunt_id: String, centro: Vector2, raio: float,
        por_monstro := 3) -> Array:
    var h := hunt_def(hunt_id)
    var uids: Array = []
    if h.is_empty():
        return uids
    var andar := int(h["andar_min"])
    for monstro_id in h["monstros"]:
        for i in por_monstro:
            for tentativa in 12:
                var ang := rng.randf_range(0.0, TAU)
                var dist := rng.randf_range(raio * 0.35, raio)
                var pos := centro + Vector2(cos(ang), sin(ang)) * dist
                if _andavel(pos, andar):
                    uids.append(spawn_monstro(String(monstro_id), pos, andar))
                    break
    return uids

func monstro_por_uid(uid: int) -> Dictionary:
    for m in monstros_ativos:
        if int(m["uid"]) == uid:
            return m
    return {}

func definir_alvo(uid: int) -> void:
    alvo_uid = uid

func _andavel(pos: Vector2, andar: int) -> bool:
    if pode_andar_cb.is_valid():
        return bool(pode_andar_cb.call(int(pos.x), int(pos.y), andar))
    return true

func _mover_monstro(m: Dictionary, direcao: Vector2, velocidade: float,
        delta: float) -> void:
    if direcao.length() < 0.01:
        return
    var passo := direcao.normalized() * velocidade * delta
    var pos: Vector2 = m["pos"]
    var andar := int(m["andar"])
    for candidato in [pos + passo, pos + Vector2(passo.x, 0.0),
            pos + Vector2(0.0, passo.y)]:
        if _andavel(candidato, andar):
            m["pos"] = candidato
            return

# ---------------- combate ----------------
func _skill_da_arma() -> String:
    var arma := String(equipamento.get("arma", ""))
    match String(item_def(arma).get("tipo", "")):
        "arma_machado":
            return "Machado"
        "arma_clava":
            return "Clava"
        "arma_distancia":
            return "Distancia"
        "arma_magia":
            return "Magia"
        _:
            return "Espada"

func alcance_arma() -> float:
    match _skill_da_arma():
        "Distancia":
            return ALCANCE_DISTANCIA
        "Magia":
            return ALCANCE_ARMA_MAGIA
        _:
            return ALCANCE_MELEE

## Dano bruto do jogador (antes da defesa do monstro), estilo classico:
## ataque da arma escalado pela skill, rolagem 50%-100%, critico 5% x1.5.
func rolar_dano_jogador() -> Dictionary:
    var skill := nivel_skill(_skill_da_arma())
    var maximo := float(ataque_total()) * (1.0 + float(skill - 1) * 0.045) \
        + float(int(jogador["nivel"])) * 0.6
    var dano := maximo * rng.randf_range(0.5, 1.0)
    var critico := rng.randf() < 0.05
    if critico:
        dano *= 1.5
    return {"dano": int(round(dano)), "critico": critico}

func _aplicar_dano_monstro(m: Dictionary, bruto: int, tipo: String,
        eventos: Array) -> int:
    var d := monstro_def(String(m["id"]))
    var reducao := 0
    if tipo == "fisico":
        reducao = int(round(float(int(d["defesa"])) * rng.randf_range(0.5, 1.0)))
    var dano := maxi(0, bruto - reducao)
    m["hp"] = maxi(0, int(m["hp"]) - dano)
    m["aggro"] = true
    monstro_ferido.emit(int(m["uid"]), dano, int(m["hp"]))
    eventos.append({"tipo": "monstro_ferido", "uid": int(m["uid"]),
        "id": String(m["id"]), "dano": dano, "hp": int(m["hp"]),
        "dano_tipo": tipo})
    _chamar_ajuda(m, eventos)
    if int(m["hp"]) <= 0 and String(m["estado"]) != "morto":
        _matar_monstro(m, eventos)
    return dano

func _chamar_ajuda(m: Dictionary, eventos: Array) -> void:
    var d := monstro_def(String(m["id"]))
    var raio := float(d["ajuda_raio"])
    if raio <= 0.0 or bool(m["ajuda_chamada"]):
        return
    m["ajuda_chamada"] = true
    var vieram := 0
    for outro in monstros_ativos:
        if outro == m or String(outro["estado"]) == "morto":
            continue
        if String(outro["hunt"]) == String(m["hunt"]) \
                and int(outro["andar"]) == int(m["andar"]) \
                and (outro["pos"] as Vector2).distance_to(m["pos"]) <= raio:
            outro["aggro"] = true
            vieram += 1
    if vieram > 0:
        eventos.append({"tipo": "ajuda_chamada", "uid": int(m["uid"]),
            "id": String(m["id"]), "aliados": vieram})

func _matar_monstro(m: Dictionary, eventos: Array) -> void:
    m["estado"] = "morto"
    m["aggro"] = false
    m["respawn"] = RESPAWN_BOSS if bool(m["boss"]) else RESPAWN_PADRAO
    jogador["kills"] = int(jogador["kills"]) + 1
    var xp := int(m["xp"])
    ganhar_xp_jogador(xp)
    var loot := rolar_loot(String(m["id"]), int(m["andar"]))
    if not loot.is_empty():
        corpos.append({"pos": m["pos"], "andar": int(m["andar"]),
            "itens": loot, "expira": CORPO_EXPIRA, "de": String(m["id"])})
        loot_no_corpo.emit(corpos.size() - 1)
    _registrar_morte_quest(String(m["id"]))
    monstro_morreu.emit(int(m["uid"]), String(m["id"]), xp)
    eventos.append({"tipo": "monstro_morreu", "uid": int(m["uid"]),
        "id": String(m["id"]), "nome": String(m["nome"]), "xp": xp,
        "loot": loot, "pos": m["pos"], "andar": int(m["andar"])})
    if alvo_uid == int(m["uid"]):
        alvo_uid = -1

## Golpe do jogador no alvo (respeita cooldown/municao/alcance).
func atacar_alvo() -> Dictionary:
    var eventos: Array = []
    var r := _atacar_alvo(eventos)
    r["eventos"] = eventos
    return r

func _atacar_alvo(eventos: Array) -> Dictionary:
    var m := monstro_por_uid(alvo_uid)
    if m.is_empty() or String(m["estado"]) == "morto":
        return {"ok": false, "motivo": "sem_alvo"}
    if int(m["andar"]) != int(jogador["andar"]):
        return {"ok": false, "motivo": "outro_andar"}
    if _cd_ataque > 0.0:
        return {"ok": false, "motivo": "cooldown", "restante": _cd_ataque}
    var dist := (jogador["pos"] as Vector2).distance_to(m["pos"])
    if dist > alcance_arma():
        return {"ok": false, "motivo": "longe", "distancia": dist}
    if _skill_da_arma() == "Distancia":
        if mochila_contar("flecha") < 1:
            return {"ok": false, "motivo": "sem_flecha"}
        mochila_remover("flecha", 1)
    _cd_ataque = CD_ATAQUE_JOGADOR
    _treinar(_skill_da_arma(), 3)
    var rolagem := rolar_dano_jogador()
    var tipo := "magia" if _skill_da_arma() == "Magia" else "fisico"
    var dano := _aplicar_dano_monstro(m, int(rolagem["dano"]), tipo, eventos)
    return {"ok": true, "dano": dano, "critico": bool(rolagem["critico"]),
        "uid": int(m["uid"])}

func usar_magia(magia_id: String, uid_alvo := -1) -> Dictionary:
    var eventos: Array = []
    var r := _usar_magia(magia_id, uid_alvo, eventos)
    r["eventos"] = eventos
    return r

func _usar_magia(magia_id: String, uid_alvo: int, eventos: Array) -> Dictionary:
    var d := magia_def(magia_id)
    if d.is_empty():
        return {"ok": false, "motivo": "magia_invalida"}
    if vocacao != "" and not magias_da_vocacao().has(magia_id) \
            and magia_id != "toque_restaurador":
        return {"ok": false, "motivo": "magia_de_outra_vocacao"}
    if int(jogador["nivel"]) < int(d["nivel_min"]):
        return {"ok": false, "motivo": "nivel_baixo", "nivel_min": int(d["nivel_min"])}
    if float(_cds_magia.get(magia_id, 0.0)) > 0.0:
        return {"ok": false, "motivo": "cooldown"}
    if int(jogador["mp"]) < int(d["mana"]):
        return {"ok": false, "motivo": "sem_mana"}
    var alvos: Array = []
    if String(d["tipo"]) != "cura":
        if float(d["area"]) > 0.0:
            var centro: Vector2 = jogador["pos"]
            if uid_alvo >= 0 and not monstro_por_uid(uid_alvo).is_empty():
                centro = monstro_por_uid(uid_alvo)["pos"]
            for m in monstros_ativos:
                if String(m["estado"]) != "morto" \
                        and int(m["andar"]) == int(jogador["andar"]) \
                        and (m["pos"] as Vector2).distance_to(centro) <= float(d["area"]):
                    alvos.append(m)
        else:
            var m := monstro_por_uid(uid_alvo if uid_alvo >= 0 else alvo_uid)
            if m.is_empty() or String(m["estado"]) == "morto":
                return {"ok": false, "motivo": "sem_alvo"}
            if (jogador["pos"] as Vector2).distance_to(m["pos"]) > float(d["alcance"]):
                return {"ok": false, "motivo": "longe"}
            alvos.append(m)
        if alvos.is_empty():
            return {"ok": false, "motivo": "sem_alvo"}
    jogador["mp"] = int(jogador["mp"]) - int(d["mana"])
    _cds_magia[magia_id] = float(d["cooldown"])
    _treinar("Magia", 5)
    magia_lancada.emit(magia_id, uid_alvo)
    eventos.append({"tipo": "magia_lancada", "magia": magia_id, "uid_alvo": uid_alvo})
    if String(d["tipo"]) == "cura":
        var escala := 1.0 + float(nivel_skill("Magia") - 1) * 0.04
        var cura := int(round(float(int(d["cura"])) * escala))
        jogador["hp"] = mini(int(jogador["hp_max"]), int(jogador["hp"]) + cura)
        return {"ok": true, "cura": cura}
    var total := 0
    for m in alvos:
        var bruto := rng.randi_range(int(d["dano_min"]), int(d["dano_max"]))
        bruto = int(round(float(bruto) * (1.0 + float(nivel_skill("Magia") - 1) * 0.04)))
        total += _aplicar_dano_monstro(m, bruto, String(d["tipo"]), eventos)
    return {"ok": true, "dano_total": total, "alvos": alvos.size()}

## Dano no jogador: armadura+escudo reduzem; escudo treina ao apanhar.
func _ferir_jogador(bruto: int, fonte_id: String, tipo: String,
        eventos: Array) -> int:
    var reducao := 0
    if tipo == "fisico":
        reducao = int(round(float(defesa_total()) * rng.randf_range(0.4, 0.9)))
        if String(equipamento.get("escudo", "")) != "":
            _treinar("Escudo", 2)
    else:
        reducao = int(round(float(defesa_total()) * 0.25))
    var dano := maxi(0, bruto - reducao)
    jogador["hp"] = maxi(0, int(jogador["hp"]) - dano)
    jogador_ferido.emit(dano, fonte_id, tipo)
    eventos.append({"tipo": "jogador_ferido", "dano": dano, "fonte": fonte_id,
        "dano_tipo": tipo, "hp": int(jogador["hp"])})
    if tipo == "veneno" and dano > 0:
        _efeitos.append({"tipo": "veneno", "dano_tick": maxi(1, dano / 4),
            "restante": 6.0, "tick_cd": 2.0, "fonte": fonte_id})
    if int(jogador["hp"]) <= 0:
        _morrer_jogador(eventos)
    return dano

func _morrer_jogador(eventos: Array) -> void:
    # penalidade classica suavizada (offline): 5% do xp do nivel + 10% ouro
    var xp_nivel := int(jogador["xp"]) - xp_total_para_nivel_jogador(int(jogador["nivel"]))
    var perda_xp := int(float(maxi(0, xp_nivel)) * 0.05)
    var perda_ouro := int(float(int(jogador["ouro"])) * 0.10)
    jogador["xp"] = maxi(0, int(jogador["xp"]) - perda_xp)
    jogador["nivel"] = nivel_jogador_por_xp(int(jogador["xp"]))
    _mudar_ouro(-perda_ouro)
    jogador["mortes"] = int(jogador["mortes"]) + 1
    _efeitos.clear()
    _recalcular_maximos()
    jogador["hp"] = int(jogador["hp_max"])
    jogador["mp"] = int(jogador["mp_max"])
    for m in monstros_ativos:
        m["aggro"] = false
    alvo_uid = -1
    jogador_morreu.emit(perda_xp, perda_ouro)
    eventos.append({"tipo": "jogador_morreu", "perda_xp": perda_xp,
        "perda_ouro": perda_ouro})  # main teleporta pro templo/spawn

# ---------------- IA + tick ----------------
## Avanca o mundo: regen, veneno, cooldowns, IA, combate automatico.
## Devolve eventos do tick (mesmo conteudo dos sinais, p/ main sem conectar).
func atualizar(delta: float) -> Array:
    var eventos: Array = []
    if delta <= 0.0:
        return eventos
    _tempo += delta
    _cd_ataque = maxf(0.0, _cd_ataque - delta)
    for id in _cds_magia.keys():
        _cds_magia[id] = maxf(0.0, float(_cds_magia[id]) - delta)
    # regen (comida acelera, estilo classico)
    _saciedade = maxf(0.0, _saciedade - delta)
    var mult := 2.5 if _saciedade > 0.0 else 1.0
    jogador["hp"] = mini(int(jogador["hp_max"]), int(jogador["hp"])
        + int(round(delta * mult * (1.0 + float(int(jogador["nivel"])) * 0.2))))
    jogador["mp"] = mini(int(jogador["mp_max"]), int(jogador["mp"])
        + int(round(delta * mult * (1.5 + float(int(jogador["nivel"])) * 0.25))))
    # efeitos (veneno)
    var i := _efeitos.size() - 1
    while i >= 0:
        var e: Dictionary = _efeitos[i]
        e["restante"] = float(e["restante"]) - delta
        e["tick_cd"] = float(e["tick_cd"]) - delta
        if float(e["tick_cd"]) <= 0.0 and float(e["restante"]) > 0.0:
            e["tick_cd"] = 2.0
            jogador["hp"] = maxi(0, int(jogador["hp"]) - int(e["dano_tick"]))
            eventos.append({"tipo": "jogador_ferido", "dano": int(e["dano_tick"]),
                "fonte": String(e["fonte"]), "dano_tipo": "veneno_tick",
                "hp": int(jogador["hp"])})
            if int(jogador["hp"]) <= 0:
                _morrer_jogador(eventos)
                break
        if float(e["restante"]) <= 0.0:
            _efeitos.remove_at(i)
        i -= 1
    # corpos expiram
    var c := corpos.size() - 1
    while c >= 0:
        corpos[c]["expira"] = float(corpos[c]["expira"]) - delta
        if float(corpos[c]["expira"]) <= 0.0:
            corpos.remove_at(c)
        c -= 1
    # monstros
    for m in monstros_ativos:
        _tick_monstro(m, delta, eventos)
    # ataque automatico do jogador no alvo marcado
    if alvo_uid >= 0 and _cd_ataque <= 0.0:
        _atacar_alvo(eventos)
    return eventos

func _tick_monstro(m: Dictionary, delta: float, eventos: Array) -> void:
    var d := monstro_def(String(m["id"]))
    if String(m["estado"]) == "morto":
        m["respawn"] = float(m["respawn"]) - delta
        if float(m["respawn"]) <= 0.0:
            m["hp"] = int(m["hp_max"])
            m["pos"] = m["casa"]
            m["estado"] = "ocioso"
            m["aggro"] = false
            m["ajuda_chamada"] = false
            eventos.append({"tipo": "monstro_respawn", "uid": int(m["uid"]),
                "id": String(m["id"])})
        return
    m["cd_ataque"] = maxf(0.0, float(m["cd_ataque"]) - delta)
    m["cd_magia"] = maxf(0.0, float(m["cd_magia"]) - delta)
    var pos: Vector2 = m["pos"]
    var pos_jog: Vector2 = jogador["pos"]
    var mesmo_andar := int(m["andar"]) == int(jogador["andar"])
    var dist := pos.distance_to(pos_jog) if mesmo_andar else 9999.0
    if mesmo_andar and dist <= float(d["visao"]):
        if not bool(m["aggro"]):
            m["aggro"] = true
            _chamar_ajuda(m, eventos)
    # leash: longe demais de casa, volta e cura (nao persegue o mapa todo)
    if pos.distance_to(m["casa"]) > 45.0:
        m["aggro"] = false
        m["estado"] = "voltando"
    if String(m["estado"]) == "voltando":
        if pos.distance_to(m["casa"]) < 1.0:
            m["estado"] = "ocioso"
            m["hp"] = int(m["hp_max"])
            m["ajuda_chamada"] = false
        else:
            _mover_monstro(m, (m["casa"] as Vector2) - pos,
                float(d["velocidade"]), delta)
        return
    if not bool(m["aggro"]) or not mesmo_andar:
        m["estado"] = "ocioso"
        m["cd_patrulha"] = float(m["cd_patrulha"]) - delta
        if float(m["cd_patrulha"]) <= 0.0:
            m["cd_patrulha"] = rng.randf_range(2.0, 5.0)
            var ang := rng.randf_range(0.0, TAU)
            m["destino"] = (m["casa"] as Vector2) \
                + Vector2(cos(ang), sin(ang)) * rng.randf_range(0.0, 6.0)
        if pos.distance_to(m["destino"]) > 0.5:
            _mover_monstro(m, (m["destino"] as Vector2) - pos,
                float(d["velocidade"]) * 0.4, delta)
        return
    # fugir com HP baixo (boss nunca: foge_abaixo=0)
    var frac := float(int(m["hp"])) / float(maxi(1, int(m["hp_max"])))
    if float(d["foge_abaixo"]) > 0.0 and frac <= float(d["foge_abaixo"]):
        m["estado"] = "fugindo"
        _mover_monstro(m, pos - pos_jog, float(d["velocidade"]) * 1.05, delta)
        _tentar_magia_monstro(m, d, dist, eventos)
        return
    # magia a distancia (bruxa/xama/lich/dragao sopro...)
    var eh_mago := String(d["magia_tipo"]) != "" and float(d["magia_alcance"]) > 2.5
    if eh_mago and dist < 3.0:
        m["estado"] = "recua_pra_magia"
        _mover_monstro(m, pos - pos_jog, float(d["velocidade"]) * 0.9, delta)
    elif dist > float(d["alcance"]):
        m["estado"] = "perseguindo"
        _mover_monstro(m, pos_jog - pos, float(d["velocidade"]), delta)
    else:
        m["estado"] = "atacando"
        if float(m["cd_ataque"]) <= 0.0:
            m["cd_ataque"] = float(d["cadencia"])
            var bruto := rng.randi_range(int(d["dano_min"]), int(d["dano_max"]))
            _ferir_jogador(bruto, String(m["id"]), "fisico", eventos)
    _tentar_magia_monstro(m, d, dist, eventos)

func _tentar_magia_monstro(m: Dictionary, d: Dictionary, dist: float,
        eventos: Array) -> void:
    if String(d["magia_tipo"]) == "" or float(m["cd_magia"]) > 0.0:
        return
    if dist > float(d["magia_alcance"]):
        return
    m["cd_magia"] = rng.randf_range(3.0, 5.0)
    if rng.randf() * 100.0 > float(int(d["magia_chance"])):
        return
    var bruto := rng.randi_range(int(float(int(d["magia_dano"])) * 0.5),
        int(d["magia_dano"]))
    eventos.append({"tipo": "monstro_magia", "uid": int(m["uid"]),
        "id": String(m["id"]), "magia_tipo": String(d["magia_tipo"])})
    _ferir_jogador(bruto, String(m["id"]), String(d["magia_tipo"]), eventos)

# ---------------- quests ----------------
func estado_quest(id: String) -> String:
    if quests_feitas.has(id):
        return "entregue"
    return String(quests_estado.get(id, {}).get("estado", "disponivel"))

func progresso_quest(id: String) -> int:
    var q := quest_def(id)
    if q.is_empty():
        return 0
    if String(q["tipo"]) == "coletar":
        return mini(mochila_contar(String(q["alvo"])), int(q["qtd"]))
    return mini(int(quests_estado.get(id, {}).get("progresso", 0)), int(q["qtd"]))

func aceitar_quest(id: String) -> Dictionary:
    var q := quest_def(id)
    if q.is_empty():
        return {"ok": false, "motivo": "quest_invalida"}
    if estado_quest(id) != "disponivel":
        return {"ok": false, "motivo": "ja_" + estado_quest(id)}
    if String(q["pre_req"]) != "" and not quests_feitas.has(String(q["pre_req"])):
        return {"ok": false, "motivo": "pre_requisito", "pre_req": String(q["pre_req"])}
    if int(jogador["nivel"]) < int(q["nivel_min"]):
        return {"ok": false, "motivo": "nivel_baixo", "nivel_min": int(q["nivel_min"])}
    quests_estado[id] = {"estado": "ativa", "progresso": 0}
    quest_aceita.emit(id)
    return {"ok": true, "titulo": String(q["titulo"])}

func _registrar_morte_quest(monstro_id: String) -> void:
    for id in quests_estado.keys():
        var q := quest_def(String(id))
        if String(q.get("tipo", "")) == "matar" \
                and String(q["alvo"]) == monstro_id \
                and String(quests_estado[id]["estado"]) == "ativa":
            quests_estado[id]["progresso"] = \
                int(quests_estado[id].get("progresso", 0)) + 1

func entregar_quest(id: String) -> Dictionary:
    var q := quest_def(id)
    if q.is_empty() or estado_quest(id) != "ativa":
        return {"ok": false, "motivo": "nao_ativa"}
    if progresso_quest(id) < int(q["qtd"]):
        return {"ok": false, "motivo": "incompleta",
            "progresso": progresso_quest(id), "qtd": int(q["qtd"])}
    if String(q["tipo"]) == "coletar" \
            and not mochila_remover(String(q["alvo"]), int(q["qtd"])):
        return {"ok": false, "motivo": "sem_item"}
    quests_estado[id] = {"estado": "entregue",
        "progresso": int(q["qtd"])}
    if not quests_feitas.has(id):
        quests_feitas.append(id)
    _mudar_ouro(int(q["ouro"]))
    ganhar_xp_jogador(int(q["xp"]))
    if String(q["item_recompensa"]) != "":
        mochila_adicionar_parcial(String(q["item_recompensa"]), int(q["qtd_item"]))
    quest_completada.emit(id, String(q["titulo"]), int(q["ouro"]), int(q["xp"]))
    return {"ok": true, "titulo": String(q["titulo"]), "ouro": int(q["ouro"]),
        "xp": int(q["xp"]), "item": String(q["item_recompensa"])}

## Compat 2048: entrega todas as ativas prontas. Ouro/XP ja creditados.
func entregar_quests() -> Array:
    var feitas: Array = []
    for q in QUESTS:
        var id := String(q[0])
        if estado_quest(id) == "ativa":
            var r := entregar_quest(id)
            if bool(r.get("ok", false)):
                feitas.append([String(r["titulo"]), int(r["ouro"]), int(r["xp"])])
    return feitas

func quest_atual() -> String:
    for q in QUESTS:
        var id := String(q[0])
        if estado_quest(id) == "ativa":
            var d := quest_def(id)
            var alvo_nome := nome_item(String(d["alvo"])) \
                if String(d["tipo"]) == "coletar" \
                else String(monstro_def(String(d["alvo"])).get("nome", d["alvo"]))
            return "%s (%s)\n%s x%d (%d/%d)" % [String(d["titulo"]),
                String(d["cidade"]), alvo_nome, int(d["qtd"]),
                progresso_quest(id), int(d["qtd"])]
    for q in QUESTS:
        var id := String(q[0])
        if estado_quest(id) == "disponivel" \
                and int(jogador["nivel"]) >= int(quest_def(id)["nivel_min"]):
            var d := quest_def(id)
            return "Nova quest em %s:\n%s" % [String(d["cidade"]), String(d["titulo"])]
    return "Todas as quests entregues!"

# ---------------- save offline ----------------
func serializar() -> Dictionary:
    return {
        "versao": VERSAO_SAVE,
        "jogador": {"nome": String(jogador["nome"]), "nivel": int(jogador["nivel"]),
            "xp": int(jogador["xp"]), "hp": int(jogador["hp"]),
            "mp": int(jogador["mp"]), "ouro": int(jogador["ouro"]),
            "x": (jogador["pos"] as Vector2).x, "z": (jogador["pos"] as Vector2).y,
            "andar": int(jogador["andar"]), "mortes": int(jogador["mortes"]),
            "kills": int(jogador["kills"])},
        "mochila": mochila.duplicate(true),
        "equipamento": equipamento.duplicate(),
        "skill_xp": skill_xp.duplicate(),
        "quests_estado": quests_estado.duplicate(true),
        "quests_feitas": quests_feitas.duplicate(),
        "vocacao": vocacao, "casa": casa.duplicate(true),
        "guild": guild.duplicate(true), "party": party.duplicate(),
    }

func desserializar(dados: Dictionary) -> bool:
    if dados.is_empty():
        return false
    var j: Dictionary = dados.get("jogador", {})
    if not j.is_empty():
        jogador["nome"] = String(j.get("nome", jogador["nome"]))
        jogador["xp"] = int(j.get("xp", 0))
        jogador["nivel"] = nivel_jogador_por_xp(int(jogador["xp"]))
        jogador["ouro"] = int(j.get("ouro", 100))
        jogador["pos"] = Vector2(float(j.get("x", 1024.0)), float(j.get("z", 1040.0)))
        jogador["andar"] = clampi(int(j.get("andar", 7)), 0, 15)
        jogador["mortes"] = int(j.get("mortes", 0))
        jogador["kills"] = int(j.get("kills", 0))
        _recalcular_maximos()
        jogador["hp"] = clampi(int(j.get("hp", jogador["hp_max"])), 1,
            int(jogador["hp_max"]))
        jogador["mp"] = clampi(int(j.get("mp", jogador["mp_max"])), 0,
            int(jogador["mp_max"]))
    if dados.get("mochila") is Array:
        mochila = (dados["mochila"] as Array).duplicate(true)
    if dados.get("equipamento") is Dictionary:
        for slot in (dados["equipamento"] as Dictionary).keys():
            equipamento[String(slot)] = String(dados["equipamento"][slot])
    if dados.get("skill_xp") is Array \
            and (dados["skill_xp"] as Array).size() == SKILLS.size():
        skill_xp = []
        for v in dados["skill_xp"]:
            skill_xp.append(int(v))
    if dados.get("quests_estado") is Dictionary:
        quests_estado = (dados["quests_estado"] as Dictionary).duplicate(true)
    if dados.get("quests_feitas") is Array:
        quests_feitas = (dados["quests_feitas"] as Array).duplicate()
    vocacao = String(dados.get("vocacao", ""))
    if dados.get("casa") is Dictionary:
        casa = (dados["casa"] as Dictionary).duplicate(true)
    if dados.get("guild") is Dictionary:
        guild = (dados["guild"] as Dictionary).duplicate(true)
    if dados.get("party") is Array:
        party = (dados["party"] as Array).duplicate()
    jogador["vocacao"] = vocacao
    _recalcular_maximos()
    return true

func salvar(caminho := SAVE_PATH) -> bool:
    var f := FileAccess.open(caminho, FileAccess.WRITE)
    if not f:
        return false
    f.store_string(JSON.stringify(serializar()))
    return true

func carregar(caminho := SAVE_PATH) -> bool:
    if not FileAccess.file_exists(caminho):
        return false
    var dados: Variant = JSON.parse_string(FileAccess.get_file_as_string(caminho))
    return desserializar(dados) if dados is Dictionary else false


# ---------------- vocacao / casa / guild / party (offline) ----------------
static func vocacao_def(id: String) -> Dictionary:
    if not VOCACOES.has(id):
        return {}
    var r: Array = VOCACOES[id]
    return {"id": id, "nome": String(r[0]), "descricao": String(r[1]),
        "mult_hp": float(r[2]), "mult_mp": float(r[3]),
        "arma_inicial": String(r[4]), "magias": (r[5] as Array).duplicate()}

func escolher_vocacao(id: String) -> Dictionary:
    if not VOCACOES.has(id):
        return {"ok": false, "motivo": "vocacao_invalida"}
    if vocacao != "":
        return {"ok": false, "motivo": "ja_escolheu", "vocacao": vocacao}
    vocacao = id
    jogador["vocacao"] = id
    _recalcular_maximos()
    jogador["hp"] = int(jogador["hp_max"])
    jogador["mp"] = int(jogador["mp_max"])
    var arma := String(VOCACOES[id][4])
    if mochila_adicionar_parcial(arma, 1) > 0:
        equipar(arma)
    if id == "arqueiro":
        mochila_adicionar_parcial("flecha", 50)
    return {"ok": true, "vocacao": id, "nome": String(VOCACOES[id][0])}

func magias_da_vocacao() -> Array:
    if VOCACOES.has(vocacao):
        return (VOCACOES[vocacao][5] as Array).duplicate()
    return ["chama_miragem", "lanca_gelo", "toque_restaurador"]

func cooldown_magia(id: String) -> float:
    return maxf(0.0, float(_cds_magia.get(id, 0.0)))

# casa do jogador: comprar, decorar, bau (container proprio)
func comprar_casa() -> Dictionary:
    if bool(casa.get("propria", false)):
        return {"ok": false, "motivo": "ja_tem_casa"}
    if int(jogador["ouro"]) < CASA_PRECO:
        return {"ok": false, "motivo": "sem_ouro", "preco": CASA_PRECO}
    _mudar_ouro(-CASA_PRECO)
    casa["propria"] = true
    return {"ok": true, "preco": CASA_PRECO}

func comprar_movel(id: String) -> Dictionary:
    if not bool(casa.get("propria", false)):
        return {"ok": false, "motivo": "sem_casa"}
    if not MOVEIS_CASA.has(id):
        return {"ok": false, "motivo": "movel_invalido"}
    if (casa["moveis"] as Array).has(id):
        return {"ok": false, "motivo": "ja_tem"}
    var preco := int(MOVEIS_CASA[id][1])
    if int(jogador["ouro"]) < preco:
        return {"ok": false, "motivo": "sem_ouro", "preco": preco}
    _mudar_ouro(-preco)
    (casa["moveis"] as Array).append(id)
    return {"ok": true, "preco": preco}

func bau_guardar(item_id: String, qtd: int) -> bool:
    if not bool(casa.get("propria", false)) or qtd <= 0:
        return false
    if not mochila_remover(item_id, qtd):
        return false
    for s in casa["bau"]:
        if String(s.get("id", "")) == item_id:
            s["qtd"] = int(s["qtd"]) + qtd
            return true
    (casa["bau"] as Array).append({"id": item_id, "qtd": qtd})
    return true

func bau_retirar(item_id: String, qtd: int) -> bool:
    if not bool(casa.get("propria", false)) or qtd <= 0:
        return false
    for s in casa["bau"]:
        if String(s.get("id", "")) == item_id and int(s["qtd"]) >= qtd:
            if not mochila_adicionar(item_id, qtd):
                return false
            s["qtd"] = int(s["qtd"]) - qtd
            if int(s["qtd"]) <= 0:
                (casa["bau"] as Array).erase(s)
            return true
    return false

func descansar_casa() -> Dictionary:
    if not bool(casa.get("propria", false)):
        return {"ok": false, "motivo": "sem_casa"}
    jogador["hp"] = int(jogador["hp_max"])
    jogador["mp"] = int(jogador["mp_max"])
    return {"ok": true}

# guild offline: fundar, contribuir ouro -> nivel/bonus de XP de quest
func fundar_guild() -> Dictionary:
    if String(guild.get("nome", "")) != "":
        return {"ok": false, "motivo": "ja_tem_guild"}
    if int(jogador["ouro"]) < 1000:
        return {"ok": false, "motivo": "sem_ouro", "preco": 1000}
    _mudar_ouro(-1000)
    guild = {"nome": GUILD_NOME, "nivel": 1, "contribuicao": 1000}
    return {"ok": true, "nome": GUILD_NOME}

func contribuir_guild(qtd: int) -> Dictionary:
    if String(guild.get("nome", "")) == "" or qtd <= 0:
        return {"ok": false, "motivo": "sem_guild"}
    if int(jogador["ouro"]) < qtd:
        return {"ok": false, "motivo": "sem_ouro"}
    _mudar_ouro(-qtd)
    guild["contribuicao"] = int(guild["contribuicao"]) + qtd
    guild["nivel"] = 1 + int(guild["contribuicao"]) / 5000
    return {"ok": true, "nivel": int(guild["nivel"])}

# party offline: companheiros NPC que seguem e batem junto (main desenha)
func recrutar_companheiro(id: String) -> Dictionary:
    if not COMPANHEIROS.has(id):
        return {"ok": false, "motivo": "companheiro_invalido"}
    if party.has(id):
        return {"ok": false, "motivo": "ja_na_party"}
    if party.size() >= 3:
        return {"ok": false, "motivo": "party_cheia"}
    party.append(id)
    return {"ok": true, "nome": String(COMPANHEIROS[id][0])}

func dispensar_companheiro(id: String) -> bool:
    if party.has(id):
        party.erase(id)
        return true
    return false

func dano_party() -> int:
    var total := 0
    for id in party:
        if COMPANHEIROS.has(String(id)):
            total += int(COMPANHEIROS[String(id)][4])
    return total
