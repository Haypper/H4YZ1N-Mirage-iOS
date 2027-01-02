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
    "trofeu_boss": ["Trofeu de Boss", 2500, 20, 1.5, "quest", 0, 0, 0, 0],
    "medalha_arena": ["Medalha da Arena", 1000, 50, 0.3, "quest", 0, 0, 0, 0],
    "racao_montaria": ["Racao de Montaria", 60, 50, 0.5, "comida", 0, 0, 0, 0],
    "chave_dungeon": ["Chave de Dungeon", 400, 20, 0.2, "quest", 0, 0, 0, 0],
}
# container -> [slots, peso_max kg]
const CONTAINERS := {"sacola": [8, 25.0], "mochila_grande": [24, 90.0]}
# ---------------- catalogo grande gerado (v15, deterministico) ----------------
# 1.978 itens gerados por formula (sem listar um a um): nome PT-BR original
# base + material/meio + epiteto, stats/preco/peso escalando pelo indice.
# ID estavel parseavel: cat_<prefixo>_<indice 000..qtd-1> (ex cat_arma_000).
# categoria -> [qtd, prefixo_id, pool_meio, bases[[nome, tipo], ...],
#   preco0, preco_faixa, peso0, peso_faixa, empilha,
#   atk0, atk_faixa, def0, def_faixa, cura0, cura_faixa, mana0, mana_faixa]
const CAT_EPITETOS := ["do Vale", "da Miragem", "do Fundo", "da Caverna",
    "do Rio", "da Serra", "do Porto", "da Neve", "do Pantano", "do Vulcao",
    "das Dunas", "do Lago", "da Floresta", "da Capital", "das Minas",
    "do Abismo", "dos Tumulos", "da Aurora", "do Crepusculo", "da Vigia",
    "da Costa", "do Campo", "das Colinas", "do Norte"]
const CAT_MEIOS := {
    "mineral": ["Ferro", "Aco", "Bronze", "Cobre", "Prata", "Ouro", "Cristal",
        "Obsidiana", "Osso", "Gelo", "Fogo", "Sombra", "Luz", "Pedra", "Marfim",
        "Ametista", "Esmeralda", "Rubi", "Madeira", "Couro"],
    "tecido": ["Linho", "La", "Couro", "Seda", "Veludo", "Algodao", "Pele",
        "Escama", "Malha", "Cristal", "Osso", "Madeira", "Ferro", "Aco", "Prata",
        "Ouro", "Sombra", "Gelo", "Fogo", "Pluma"],
    "criatura": ["Lobo", "Urso", "Aranha", "Dragao", "Goblin", "Orc", "Troll",
        "Vampiro", "Fantasma", "Cristal", "Gelo", "Fogo", "Pantano", "Neve",
        "Deserto", "Caverna", "Rio", "Serra", "Vulcao", "Lago"],
    "comida": ["Cogumelo", "Erva", "Mel", "Queijo", "Peixe", "Carne", "Fruta",
        "Raiz", "Flor", "Noz", "Grao", "Leite", "Ovo", "Pimenta", "Sal",
        "Acucar", "Milho", "Batata", "Tomate", "Cebola"],
    "bebida": ["Laranja", "Uva", "Maca", "Limao", "Hortela", "Morango",
        "Abacaxi", "Manga", "Pera", "Pessego", "Mel", "Canela", "Gengibre",
        "Erva", "Flor", "Raiz", "Coco", "Banana", "Maracuja", "Goiaba"],
    "papel": ["Couro", "Linho", "Madeira", "Cristal", "Sombra", "Luz", "Fogo",
        "Gelo", "Pedra", "Osso", "Prata", "Ouro", "Cobre", "Ferro", "Aco",
        "Veludo", "Seda", "Marfim", "Ametista", "Rubi"],
    "geral": ["Ferro", "Madeira", "Couro", "Cristal", "Pedra", "Osso", "Prata",
        "Ouro", "Cobre", "Bronze", "Aco", "Sombra", "Luz", "Gelo", "Fogo",
        "Marfim", "Ametista", "Esmeralda", "Rubi", "Veludo"],
}
const CATALOGO := {
    "armas": [536, "arma", "mineral",
        [["Espada", "arma_espada"], ["Lamina", "arma_espada"],
         ["Sabre", "arma_espada"], ["Adaga", "arma_espada"],
         ["Espadao", "arma_espada"], ["Machado", "arma_machado"],
         ["Machadinha", "arma_machado"], ["Machado Duplo", "arma_machado"],
         ["Foice", "arma_machado"], ["Alabarda", "arma_machado"],
         ["Clava", "arma_clava"], ["Maca", "arma_clava"],
         ["Martelo", "arma_clava"], ["Mangual", "arma_clava"],
         ["Porrete", "arma_clava"], ["Arco", "arma_distancia"],
         ["Arco Longo", "arma_distancia"], ["Besta", "arma_distancia"],
         ["Funda", "arma_distancia"], ["Zarabatana", "arma_distancia"],
         ["Cajado", "arma_magia"], ["Varinha", "arma_magia"],
         ["Cetro", "arma_magia"], ["Orbe", "arma_magia"]],
        80, 17920, 0.8, 5.2, 1, 8, 87, 0, 6, 0, 0, 0, 0],
    "armaduras": [166, "armadura", "tecido",
        [["Armadura", "armadura"], ["Cota", "armadura"], ["Peitoral", "armadura"],
         ["Tunica", "armadura"], ["Manto", "armadura"], ["Couraca", "armadura"],
         ["Gibao", "armadura"], ["Veste", "armadura"], ["Colete", "armadura"],
         ["Casaco", "armadura"], ["Armadura Leve", "armadura"],
         ["Armadura Pesada", "armadura"], ["Peitoral Largo", "armadura"],
         ["Manto Longo", "armadura"]],
        60, 14940, 2.0, 14.0, 1, 0, 0, 2, 40, 0, 0, 0, 0],
    "capacetes": [144, "capacete", "mineral",
        [["Elmo", "capacete"], ["Capacete", "capacete"], ["Capuz", "capacete"],
         ["Coroa", "capacete"], ["Tiara", "capacete"], ["Mascara", "capacete"],
         ["Chapeu", "capacete"], ["Diadema", "capacete"], ["Bandana", "capacete"],
         ["Casco", "capacete"], ["Gorro", "capacete"], ["Elmo Fechado", "capacete"]],
        40, 7960, 0.5, 3.5, 1, 0, 0, 1, 21, 0, 0, 0, 0],
    "escudos_livros": [117, "escudo_livro", "mineral",
        [["Escudo", "escudo"], ["Broquel", "escudo"], ["Escudo Torre", "escudo"],
         ["Escudo Redondo", "escudo"], ["Escudo Largo", "escudo"],
         ["Pavese", "escudo"], ["Livro Arcano", "livro_magia"],
         ["Tomo", "livro_magia"], ["Grimorio", "livro_magia"],
         ["Codice", "livro_magia"], ["Manual Arcano", "livro_magia"],
         ["Livro Runico", "livro_magia"]],
        50, 9950, 0.8, 7.2, 1, 2, 38, 2, 28, 0, 0, 0, 0],
    "botas": [69, "bota", "tecido",
        [["Botas", "bota"], ["Botina", "bota"], ["Coturno", "bota"],
         ["Sandalia", "bota"], ["Sapato", "bota"], ["Bota Alta", "bota"],
         ["Bota Curta", "bota"], ["Botas Leves", "bota"],
         ["Botas Pesadas", "bota"], ["Sandalia Alta", "bota"]],
        30, 4970, 0.4, 2.6, 1, 0, 0, 1, 13, 0, 0, 0, 0],
    "calcas": [68, "calca", "tecido",
        [["Calca", "calca"], ["Calcao", "calca"], ["Calca Larga", "calca"],
         ["Calca Justa", "calca"], ["Calca Curta", "calca"],
         ["Calca Longa", "calca"], ["Saia Longa", "calca"],
         ["Saia Curta", "calca"], ["Calca Reforcada", "calca"],
         ["Saia Reforcada", "calca"]],
        30, 5970, 0.5, 3.5, 1, 0, 0, 1, 15, 0, 0, 0, 0],
    "aneis": [58, "anel", "mineral",
        [["Anel", "anel"], ["Alianca", "anel"], ["Sinete", "anel"],
         ["Anel Largo", "anel"], ["Anel Fino", "anel"], ["Anel Duplo", "anel"],
         ["Aro", "anel"], ["Anel Alto", "anel"]],
        100, 11900, 0.05, 0.45, 1, 0, 18, 0, 10, 0, 0, 0, 0],
    "produtos_criatura": [120, "produto_criatura", "criatura",
        [["Pele", "loot"], ["Presa", "loot"], ["Garra", "loot"],
         ["Chifre", "loot"], ["Escama", "loot"], ["Pena", "loot"],
         ["Osso", "loot"], ["Olho", "loot"], ["Asa", "loot"], ["Cauda", "loot"],
         ["Veneno", "loot"], ["Teia", "loot"], ["Couro", "loot"],
         ["Dente", "loot"], ["Pelagem", "loot"], ["Pluma", "loot"]],
        10, 2490, 0.1, 1.9, 50, 0, 0, 0, 0, 0, 0, 0, 0],
    "comidas": [80, "comida", "comida",
        [["Sopa", "comida"], ["Assado", "comida"], ["Torta", "comida"],
         ["Bolo", "comida"], ["Pao", "comida"], ["Queijo", "comida"],
         ["Ensopado", "comida"], ["Salada", "comida"], ["Doce", "comida"],
         ["Biscoito", "comida"], ["Carne", "comida"], ["Peixe", "comida"],
         ["Fruta", "comida"], ["Mingau", "comida"], ["Pastel", "comida"],
         ["Farofa", "comida"]],
        5, 395, 0.2, 0.8, 50, 0, 0, 0, 0, 15, 305, 0, 40],
    "bebidas": [60, "bebida", "bebida",
        [["Suco", "bebida"], ["Cha", "bebida"], ["Cafe", "bebida"],
         ["Refresco", "bebida"], ["Tonico", "bebida"], ["Elixir", "bebida"],
         ["Caldo", "bebida"], ["Garapa", "bebida"], ["Licor", "bebida"],
         ["Infusao", "bebida"], ["Hidromel", "bebida"], ["Vinho", "bebida"],
         ["Cerveja", "bebida"], ["Leite", "bebida"]],
        5, 345, 0.2, 0.8, 50, 0, 0, 0, 0, 0, 80, 10, 250],
    "ferramentas": [80, "ferramenta", "mineral",
        [["Picareta", "ferramenta"], ["Pa", "ferramenta"],
         ["Enxada", "ferramenta"], ["Martelo", "ferramenta"],
         ["Alicate", "ferramenta"], ["Serra", "ferramenta"],
         ["Tesoura", "ferramenta"], ["Rede", "ferramenta"],
         ["Armadilha", "ferramenta"], ["Lamparina", "ferramenta"],
         ["Balde", "ferramenta"], ["Faca", "ferramenta"],
         ["Machado Lenheiro", "ferramenta"], ["Vara Longa", "ferramenta"],
         ["Corda Grossa", "ferramenta"], ["Foice Curta", "ferramenta"]],
        30, 2970, 0.5, 4.5, 10, 0, 0, 0, 0, 0, 0, 0, 0],
    "chaves": [60, "chave", "mineral",
        [["Chave", "chave"], ["Chave Grande", "chave"],
         ["Chave Pequena", "chave"], ["Chave Dupla", "chave"],
         ["Chave Mestra", "chave"], ["Chave Antiga", "chave"],
         ["Chave Nova", "chave"], ["Chave Longa", "chave"],
         ["Chave Curta", "chave"], ["Chave Redonda", "chave"]],
        50, 4950, 0.1, 0.9, 20, 0, 0, 0, 0, 0, 0, 0, 0],
    "itens_quest": [80, "item_quest", "geral",
        [["Fragmento", "quest"], ["Reliquia", "quest"], ["Amuleto", "quest"],
         ["Selo", "quest"], ["Estandarte", "quest"], ["Coroa Partida", "quest"],
         ["Totem", "quest"], ["Idolo", "quest"], ["Pedra Angular", "quest"],
         ["Medalhao", "quest"], ["Urna", "quest"],
         ["Chifre Cerimonial", "quest"], ["Espelho Antigo", "quest"],
         ["Mapa Rasgado", "quest"]],
        100, 9900, 0.3, 4.7, 10, 0, 0, 0, 0, 0, 0, 0, 0],
    "decoracao": [100, "decoracao", "geral",
        [["Tapete", "decoracao"], ["Mesa", "decoracao"],
         ["Cadeira", "decoracao"], ["Estante", "decoracao"],
         ["Quadro", "decoracao"], ["Vaso", "decoracao"],
         ["Estatua", "decoracao"], ["Bau", "decoracao"], ["Cama", "decoracao"],
         ["Almofada", "decoracao"], ["Cortina", "decoracao"],
         ["Espelho", "decoracao"], ["Relogio", "decoracao"],
         ["Trofeu", "decoracao"], ["Banco", "decoracao"],
         ["Prateleira", "decoracao"]],
        100, 7900, 1.0, 19.0, 5, 0, 0, 0, 0, 0, 0, 0, 0],
    "addons": [60, "addon", "tecido",
        [["Capa", "addon"], ["Cachecol", "addon"], ["Oculos", "addon"],
         ["Ombreira", "addon"], ["Aura", "addon"], ["Mascara Festiva", "addon"],
         ["Chapeu Festivo", "addon"], ["Luvas Festivas", "addon"],
         ["Capa Curta", "addon"], ["Capa Longa", "addon"],
         ["Coroa Floral", "addon"], ["Asa Cosmetica", "addon"],
         ["Rabo Cosmetico", "addon"], ["Chifre Decorativo", "addon"]],
        200, 11800, 0.2, 1.8, 1, 0, 0, 0, 0, 0, 0, 0, 0],
    "imbuements": [80, "imbuement", "mineral",
        [["Imbuicao", "imbuement"], ["Essencia", "imbuement"],
         ["Runa", "imbuement"], ["Cristal Arcano", "imbuement"],
         ["Oleo Arcano", "imbuement"], ["Po Arcano", "imbuement"],
         ["Fragmento Poderoso", "imbuement"], ["Selo Forjado", "imbuement"],
         ["Gema Arcana", "imbuement"], ["Nucleo Arcano", "imbuement"]],
        150, 8850, 0.1, 0.9, 20, 2, 28, 0, 0, 0, 0, 0, 0],
    "livros_papeis": [100, "livro_papel", "papel",
        [["Livro", "livro"], ["Cronica", "livro"], ["Tratado", "livro"],
         ["Diario", "livro"], ["Romance", "livro"], ["Bestiario", "livro"],
         ["Atlas", "livro"], ["Pergaminho", "papel"], ["Carta", "papel"],
         ["Mapa", "papel"], ["Receita", "papel"], ["Bilhete", "papel"],
         ["Pagina", "papel"], ["Folha", "papel"]],
        20, 1980, 0.2, 1.8, 20, 0, 0, 0, 0, 0, 0, 0, 0],
}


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
    # v18 bosses por andar (fases em _aplicar_dano_monstro)
    "rei_rato": ["Rei Rato das Cavernas", "cavernas", 8, 8, 1800, 22, 62, 14, 3500, 3.8, 12.0, 2.0, 1.8, 0.0, 0.0, "veneno", 55, 4.0, 40, "6e6255", 1.9, true],
    "rainha_aranha": ["Rainha Aranha", "cavernas", 9, 9, 2600, 30, 84, 18, 6000, 3.6, 13.0, 2.1, 1.8, 0.0, 0.0, "veneno", 90, 5.0, 45, "3a2456", 2.2, true],
    "senhor_orc": ["Senhor da Guerra Orc", "masmorras", 10, 10, 4200, 42, 118, 26, 11000, 3.4, 13.0, 2.2, 1.9, 0.0, 0.0, "raio", 130, 7.0, 45, "3f6e2e", 2.3, true],
    "minotauro_rei": ["Rei Minotauro", "masmorras", 11, 11, 5800, 52, 145, 32, 16000, 3.5, 13.0, 2.3, 2.0, 0.0, 0.0, "", 0, 0.0, 0, "7a4a28", 2.5, true],
    "vampiro_lorde": ["Lorde Vampiro", "catacumbas", 12, 12, 7500, 60, 170, 36, 24000, 3.9, 14.0, 2.2, 1.8, 0.0, 0.0, "sombra", 210, 7.5, 55, "6e1428", 2.2, true],
    "coracao_cristal": ["Coracao de Cristal Vivo", "cristal", 13, 13, 9800, 70, 200, 48, 34000, 2.8, 14.0, 2.4, 2.2, 0.0, 0.0, "cristal", 280, 8.0, 55, "5fc4d4", 2.7, true],
    "senhor_lava": ["Senhor da Lava", "lava", 14, 14, 12500, 84, 250, 52, 48000, 3.4, 14.0, 2.5, 2.0, 0.0, 0.0, "sopro_fogo", 380, 8.5, 55, "b82e10", 2.8, true],
    "lobo_alfa": ["Lobo Alfa da Capital", "floresta", 7, 7, 900, 18, 48, 10, 1800, 4.0, 12.0, 2.0, 1.7, 0.0, 0.0, "", 0, 0.0, 0, "5a5e66", 1.7, true],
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
    "rei_rato": [["trofeu_boss", 100, 1, 1], ["moeda", 100, 800, 1800], ["chave_dungeon", 60, 1, 1]],
    "rainha_aranha": [["trofeu_boss", 100, 1, 1], ["teia", 100, 5, 10], ["moeda", 100, 1400, 3000]],
    "senhor_orc": [["trofeu_boss", 100, 1, 1], ["machado_guerra", 35, 1, 1], ["moeda", 100, 2500, 5000]],
    "minotauro_rei": [["trofeu_boss", 100, 1, 1], ["chifre_minotauro", 100, 2, 4], ["moeda", 100, 4000, 8000]],
    "vampiro_lorde": [["trofeu_boss", 100, 1, 1], ["presa_vampiro", 100, 3, 6], ["gema_sombria", 70, 1, 2], ["moeda", 100, 6000, 12000]],
    "coracao_cristal": [["trofeu_boss", 100, 1, 1], ["cristal_miragem", 100, 4, 8], ["lamina_cristal", 30, 1, 1], ["moeda", 100, 9000, 18000]],
    "senhor_lava": [["trofeu_boss", 100, 1, 1], ["coracao_lava", 100, 1, 2], ["moeda", 100, 12000, 24000]],
    "lobo_alfa": [["trofeu_boss", 100, 1, 1], ["pele_lobo", 100, 5, 10], ["moeda", 100, 400, 1000]],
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
    # cidades subterraneas z8-z15 (v15): 3 NPCs por cidade
    "ferreiro_cavernas": ["Dario da Picareta", "Cidade das Cavernas", "Ferreiro",
        ["loot", "arma_espada", "arma_machado", "arma_clava", "arma_distancia", "arma_magia", "armadura", "capacete", "escudo", "livro_magia", "bota", "calca", "anel", "ferramenta", "imbuement"], 1.1, 1.0,
        ["espada_curta", "escudo_madeira", "pocao_vida", "cat_arma_053", "cat_capacete_014"],
        "Aqui embaixo aco bom vale mais que ouro. Traga minerio e saia armado."],
    "mercadora_cavernas": ["Lina do Tunel", "Cidade das Cavernas", "Mercadora",
        ["loot", "comida", "bebida", "ferramenta", "chave", "decoracao", "addon", "livro", "papel", "anel", "capacete", "bota", "calca", "quest"], 1.1, 1.0,
        ["pao", "pocao_vida", "sacola", "cat_comida_008", "cat_chave_006"],
        "Tunel escuro, balcao claro: preco justo e comida quente pra quem desce."],
    "guarda_cavernas": ["Guarda Breno", "Cidade das Cavernas", "Guarda",
        ["loot", "arma_espada", "arma_machado", "arma_clava", "armadura", "capacete", "escudo", "calca", "bota"], 1.05, 1.05,
        ["espada_curta", "escudo_madeira", "pocao_vida", "cat_calca_007"],
        "Esqueleto nao passa da minha esquina. Capacete e escudo, sempre."],
    "mineiro_pedra_funda": ["Seu Orlando", "Vila da Pedra Funda", "Mineiro",
        ["loot", "ferramenta", "capacete", "bota", "chave"], 1.2, 1.0,
        ["sacola", "pocao_vida", "cat_ferramenta_016", "cat_produto_criatura_024"],
        "Pedra funda guarda ferro e goblin. Ferramenta boa eu compro e vendo."],
    "mercadora_pedra_funda": ["Tais da Pedra", "Vila da Pedra Funda", "Mercadora",
        ["loot", "comida", "bebida", "ferramenta", "chave", "decoracao", "addon", "livro", "papel", "anel", "capacete", "bota", "calca", "quest"], 1.15, 1.0,
        ["pocao_vida", "pocao_mana", "pao", "cat_bota_014", "cat_decoracao_020"],
        "Bota gasta rapido na pedra. Troca aqui antes de furar o pe."],
    "alquimista_pedra_funda": ["Nilo do Frasco Fundo", "Vila da Pedra Funda", "Alquimista",
        ["loot", "bebida", "comida", "imbuement", "livro", "papel", "anel", "livro_magia"], 1.15, 1.05,
        ["pocao_mana", "pocao_vida", "cat_bebida_012", "cat_imbuement_016"],
        "Olho de aranha e teia grossa viram remedio no meu frasco. Traga com cuidado."],
    "ferreira_masmorras": ["Rute Bigorna Funda", "Cidade das Masmorras", "Ferreira",
        ["loot", "arma_espada", "arma_machado", "arma_clava", "arma_distancia", "arma_magia", "armadura", "capacete", "escudo", "livro_magia", "bota", "calca", "anel", "ferramenta", "imbuement"], 1.2, 1.05,
        ["espada_longa", "cota_malha", "pocao_vida_grande", "cat_arma_160", "cat_armadura_050"],
        "Orc respeita armadura bem feita. A minha aguenta troll e cavaleiro morto."],
    "guarda_masmorras": ["Capitao Ivo das Grades", "Cidade das Masmorras", "Capitao da Guarda",
        ["loot", "arma_espada", "arma_machado", "arma_clava", "armadura", "capacete", "escudo", "calca", "bota"], 1.1, 1.05,
        ["espada_longa", "escudo_ferro", "pocao_vida", "cat_escudo_livro_035", "cat_capacete_043"],
        "Grade fechada, rua segura. Machado orc quebrado eu compro como prova."],
    "sacerdote_masmorras": ["Padre Tomas do Subsolo", "Cidade das Masmorras", "Sacerdote",
        ["loot", "livro", "papel", "bebida", "comida", "addon"], 1.0, 1.0,
        ["pocao_vida", "pocao_mana", "cat_livro_papel_030", "cat_bebida_018"],
        "Quem desce sem preparo volta em oracao. Leve pocao e um livro pra alma."],
    "mercador_porto_sem_sol": ["Caio Sem Sol", "Porto Sem Sol", "Mercador",
        ["loot", "comida", "bebida", "ferramenta", "chave", "decoracao", "addon", "livro", "papel", "anel", "capacete", "bota", "calca", "quest"], 1.2, 1.05,
        ["sacola", "carne_assada", "pocao_vida", "cat_chave_024", "cat_decoracao_040"],
        "Porto sem sol, preco com luz: chave, decoracao e loot giram rapido aqui."],
    "marinheira_porto_sem_sol": ["Velha Marta da Mare Negra", "Porto Sem Sol", "Marinheira",
        ["loot", "ferramenta", "chave", "comida", "bebida", "decoracao"], 1.15, 1.0,
        ["pao", "pocao_vida", "sacola", "cat_ferramenta_032", "cat_comida_032"],
        "Mare negra nao perdoa corda podre. Ferramenta boa salva barco e gente."],
    "taverneiro_porto_sem_sol": ["Seu Hugo da Caneca", "Porto Sem Sol", "Taverneiro",
        ["loot", "comida", "bebida", "decoracao"], 1.1, 0.95,
        ["pao", "carne_assada", "pocao_mana", "cat_bebida_024", "cat_comida_036"],
        "Caneca cheia e sopa quente: o resto do subsolo que espere la fora."],
    "coveiro_tumulos": ["Seu Abel Coveiro", "Cidade dos Tumulos", "Coveiro",
        ["loot", "livro", "papel", "decoracao", "addon", "chave"], 1.15, 1.0,
        ["pocao_vida", "sacola", "cat_livro_papel_050", "cat_chave_030"],
        "Tumulo quieto e cidade viva. Ectoplasma eu compro, fantasma eu dispenso."],
    "alquimista_tumulos": ["Vera do Ectoplasma", "Cidade dos Tumulos", "Alquimista",
        ["loot", "bebida", "comida", "imbuement", "livro", "papel", "anel", "livro_magia"], 1.25, 1.05,
        ["pocao_mana_grande", "pocao_vida_grande", "cat_imbuement_040", "cat_anel_029"],
        "Presa de vampiro e gema sombria: ingrediente raro, preco raro."],
    "guarda_tumulos": ["Guarda Selma", "Cidade dos Tumulos", "Guarda",
        ["loot", "arma_espada", "arma_machado", "arma_clava", "armadura", "capacete", "escudo", "calca", "bota"], 1.15, 1.05,
        ["espada_longa", "escudo_ferro", "pocao_vida_grande", "cat_armadura_083", "cat_capacete_072"],
        "Morto que anda nao entra. Armadura e capacete bons eu vendo aqui."],
    "maga_cristal": ["Luna do Cristal", "Vila de Cristal", "Maga",
        ["loot", "livro_magia", "livro", "papel", "anel", "imbuement", "arma_magia"], 1.2, 1.1,
        ["cajado_miragem", "pocao_mana_grande", "cat_escudo_livro_076", "cat_anel_038"],
        "Cristal guarda magia antiga. Livro arcano e anel bom voce acha comigo."],
    "ferreiro_cristal": ["Enzo Lapidado", "Vila de Cristal", "Ferreiro",
        ["loot", "arma_espada", "arma_machado", "arma_clava", "arma_distancia", "arma_magia", "armadura", "capacete", "escudo", "livro_magia", "bota", "calca", "anel", "ferramenta", "imbuement"], 1.25, 1.05,
        ["lamina_cristal", "pocao_vida_grande", "cat_arma_348", "cat_armadura_108"],
        "Lamina de cristal corta gelo e orgulho. Traga cristal da gruta que eu pago."],
    "mercadora_cristal": ["Iris da Gruta", "Vila de Cristal", "Mercadora",
        ["loot", "comida", "bebida", "ferramenta", "chave", "decoracao", "addon", "livro", "papel", "anel", "capacete", "bota", "calca", "quest"], 1.2, 1.05,
        ["mochila_grande", "pocao_vida_grande", "cat_addon_039", "cat_decoracao_065"],
        "Gruta bonita, bolso cheio: addon e decoracao de cristal vendem bem."],
    "ferreiro_abismo": ["Breno da Forja Negra", "Forja do Abismo", "Ferreiro",
        ["loot", "arma_espada", "arma_machado", "arma_clava", "arma_distancia", "arma_magia", "armadura", "capacete", "escudo", "livro_magia", "bota", "calca", "anel", "ferramenta", "imbuement"], 1.3, 1.1,
        ["armadura_placas", "espada_longa", "pocao_vida_grande", "cat_arma_402", "cat_capacete_108"],
        "Forja do abismo nao esfria nunca. Chifre de demonio vira cabo de lamina."],
    "mineira_abismo": ["Dora do Magma", "Forja do Abismo", "Mineira",
        ["loot", "ferramenta", "capacete", "bota", "chave", "imbuement"], 1.3, 1.05,
        ["pocao_vida_grande", "sacola", "cat_ferramenta_060", "cat_produto_criatura_090"],
        "Magma de um lado, minerio do outro. Picareta boa decide quem volta."],
    "encantador_abismo": ["Silas das Runas", "Forja do Abismo", "Encantador",
        ["loot", "imbuement", "anel", "livro_magia", "livro", "addon", "arma_magia"], 1.3, 1.1,
        ["pocao_mana_grande", "cat_imbuement_060", "cat_anel_044"],
        "Imbuicao boa faz lamina cantar. Traga essencia que eu deixo sua arma viva."],
    "mercador_fundo": ["Otavio do Fundo", "Capital do Fundo", "Mercador",
        ["loot", "comida", "bebida", "ferramenta", "chave", "decoracao", "addon", "livro", "papel", "anel", "capacete", "bota", "calca", "quest"], 1.4, 1.1,
        ["mochila_grande", "pocao_vida_grande", "pocao_mana_grande", "cat_item_quest_068", "cat_decoracao_085"],
        "No fundo tudo e raro e tudo tem preco. Reliquia e decoracao eu compro bem."],
    "ferreira_fundo": ["Marta do Ultimo Aco", "Capital do Fundo", "Ferreira",
        ["loot", "arma_espada", "arma_machado", "arma_clava", "arma_distancia", "arma_magia", "armadura", "capacete", "escudo", "livro_magia", "bota", "calca", "anel", "ferramenta", "imbuement"], 1.4, 1.1,
        ["lamina_cristal", "armadura_placas", "escudo_ferro", "cat_arma_455", "cat_armadura_141"],
        "Ultimo aco, ultima forja antes do Guardiao. Equipe-se como quem vai voltar."],
    "capita_fundo": ["Capita Aurora do Fundo", "Capital do Fundo", "Capita da Guarda",
        ["loot", "arma_espada", "arma_machado", "arma_clava", "armadura", "capacete", "escudo", "calca", "bota", "anel", "livro_magia"], 1.3, 1.1,
        ["espada_longa", "cota_malha", "pocao_vida_grande", "cat_escudo_livro_099", "cat_anel_049"],
        "A Capital do Fundo nao cai enquanto eu estiver de pe. Traga prova dos bosses."],
}
const CIDADES := ["Capital Miragem", "Cidade da Neve", "Cidade da Floresta",
    "Vila do Porto", "Forja do Vulcao", "Oasis do Sul", "Porto do Pantano",
    "Vila das Colinas", "Cidade do Rio", "Porto da Costa", "Vila do Campo",
    "Cidade das Minas", "Vila do Norte", "Cidade da Praia", "Vila da Serra",
    "Cidade do Lago", "Cidade das Dunas", "Porto do Sul",
    "Cidade das Cavernas", "Vila da Pedra Funda", "Cidade das Masmorras",
    "Porto Sem Sol", "Cidade dos Tumulos", "Vila de Cristal",
    "Forja do Abismo", "Capital do Fundo"]
# cidade -> andar (superficie z7; subterraneas z8-z15) p/ tier de loja/quest
const CIDADE_ANDAR := {"Capital Miragem": 7, "Cidade da Neve": 7,
    "Cidade da Floresta": 7, "Vila do Porto": 7, "Forja do Vulcao": 7,
    "Oasis do Sul": 7, "Porto do Pantano": 7, "Vila das Colinas": 7,
    "Cidade do Rio": 7, "Porto da Costa": 7, "Vila do Campo": 7,
    "Cidade das Minas": 7, "Vila do Norte": 7, "Cidade da Praia": 7,
    "Vila da Serra": 7, "Cidade do Lago": 7, "Cidade das Dunas": 7,
    "Porto do Sul": 7, "Cidade das Cavernas": 8, "Vila da Pedra Funda": 9,
    "Cidade das Masmorras": 10, "Porto Sem Sol": 11, "Cidade dos Tumulos": 12,
    "Vila de Cristal": 13, "Forja do Abismo": 14, "Capital do Fundo": 15}
const CIDADES_SUBTERRANEAS := [["Cidade das Cavernas", 8],
    ["Vila da Pedra Funda", 9], ["Cidade das Masmorras", 10],
    ["Porto Sem Sol", 11], ["Cidade dos Tumulos", 12], ["Vila de Cristal", 13],
    ["Forja do Abismo", 14], ["Capital do Fundo", 15]]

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
    # subterraneas z8-z15 (v15): 2 por cidade, nivel_min 6 -> 70
    ["q_sub8_asas", "Asas da Cidade das Cavernas", "Cidade das Cavernas", "mercadora_cavernas",
     "Lina remenda rede e vela com asa de morcego das cavernas rasas. Cace morcegos no z8 e entregue na Cidade das Cavernas.",
     "coletar", "asa_morcego", 10, 600, 550, "cat_comida_008", 3, 6, ""],
    ["q_sub8_esqueletos", "Esqueletos na Esquina", "Cidade das Cavernas", "guarda_cavernas",
     "O Guarda Breno quer a esquina da Cidade das Cavernas livre de esqueletos que descem das galerias do z8.",
     "matar", "esqueleto", 8, 700, 650, "cat_capacete_014", 1, 8, ""],
    ["q_sub9_ferro", "Ferro da Pedra Funda", "Vila da Pedra Funda", "mineiro_pedra_funda",
     "Seu Orlando paga bem por minerio de ferro dos goblins mineiros do z9, perto da Vila da Pedra Funda.",
     "coletar", "minerio_ferro", 12, 1200, 1100, "cat_ferramenta_016", 1, 12, ""],
    ["q_sub9_aranhas", "Aranhas da Galeria Funda", "Vila da Pedra Funda", "alquimista_pedra_funda",
     "Aranha de caverna tomou a galeria do z9 e Nilo precisa do caminho livre pra colher ingrediente.",
     "matar", "aranha_caverna", 6, 1500, 1400, "cat_bebida_012", 3, 16, ""],
    ["q_sub10_machados", "Machados Orc Quebrados", "Cidade das Masmorras", "ferreira_masmorras",
     "Rute derrete machado orc quebrado pra reforjar a guarda da Cidade das Masmorras, no z10.",
     "coletar", "machado_quebrado", 6, 3500, 3200, "cat_arma_160", 1, 22, ""],
    ["q_sub10_trolls", "Trolls na Muralha", "Cidade das Masmorras", "guarda_masmorras",
     "Trolls do z10 estao batendo na muralha da Cidade das Masmorras. O Capitao Ivo pede que voce quebre o cerco.",
     "matar", "troll", 5, 4200, 3900, "cat_armadura_050", 1, 26, ""],
    ["q_sub11_chifres", "Chifres do Porto Sem Sol", "Porto Sem Sol", "mercador_porto_sem_sol",
     "Caio vende chifre de minotauro do z11 pra caravana que sobe. Traga chifres inteiros pro Porto Sem Sol.",
     "coletar", "chifre_minotauro", 4, 6000, 5500, "cat_chave_024", 1, 30, ""],
    ["q_sub11_cavaleiros", "Cavaleiros Mortos do Cais", "Porto Sem Sol", "marinheira_porto_sem_sol",
     "Cavaleiro morto-vivo do z11 rondando o cais do Porto Sem Sol espanta barco e gente. Marta quer o cais livre.",
     "matar", "cavaleiro_morto_vivo", 5, 7000, 6500, "cat_escudo_livro_047", 1, 34, ""],
    ["q_sub12_ectoplasma", "Ectoplasma pros Tumulos", "Cidade dos Tumulos", "coveiro_tumulos",
     "Seu Abel usa ectoplasma frio do z12 pra selar tumulo que nao quer ficar fechado na Cidade dos Tumulos.",
     "coletar", "ectoplasma", 8, 9000, 8500, "cat_livro_papel_050", 1, 38, ""],
    ["q_sub12_vampiros", "Vampiros da Cidade dos Tumulos", "Cidade dos Tumulos", "alquimista_tumulos",
     "Vampiros do z12 estao cacando perto da Cidade dos Tumulos. Vera paga por presa e por rua segura de novo.",
     "matar", "vampiro", 5, 11000, 10000, "cat_anel_029", 1, 42, ""],
    ["q_sub13_cristal", "Cristal da Vila de Cristal", "Vila de Cristal", "maga_cristal",
     "Luna precisa de cristal da miragem do z13 pra manter a luz da Vila de Cristal acesa na gruta.",
     "coletar", "cristal_miragem", 6, 16000, 15000, "cat_escudo_livro_076", 1, 48, ""],
    ["q_sub13_dragao", "Dragao Jovem na Gruta", "Vila de Cristal", "ferreiro_cristal",
     "Dragao jovem do z13 fez ninho perto da Vila de Cristal. Enzo quer a gruta livre pra minerar em paz.",
     "matar", "dragao_jovem", 3, 20000, 18500, "cat_arma_348", 1, 52, ""],
    ["q_sub14_chifres", "Chifres pra Imbuicao", "Forja do Abismo", "encantador_abismo",
     "Silas mói chifre de demonio do z14 pra imbuicao forte na Forja do Abismo. Traga chifres inteiros.",
     "coletar", "chifre_demonio", 6, 28000, 26000, "cat_imbuement_060", 2, 58, ""],
    ["q_sub14_dragao_lava", "Dragao de Lava no Abismo", "Forja do Abismo", "ferreiro_abismo",
     "Dragao de lava do z14 ameaca a Forja do Abismo. Breno pede que voce enfrente a fera antes da proxima fornada.",
     "matar", "dragao_lava", 2, 34000, 32000, "cat_capacete_108", 1, 62, ""],
    ["q_sub15_escamas", "Escamas do Anciao", "Capital do Fundo", "mercador_fundo",
     "Otavio paga fortuna por escama do Dragao Anciao do z15, reliquia maior da Capital do Fundo.",
     "coletar", "escama_anciao", 2, 50000, 45000, "cat_decoracao_085", 1, 68, ""],
    ["q_sub15_guardiao", "O Guardiao Visto do Fundo", "Capital do Fundo", "capita_fundo",
     "A Capita Aurora guarda a Capital do Fundo do Guardiao da Miragem, no z15. Derrote ele e volte com a prova.",
     "matar", "guardiao_miragem", 1, 70000, 60000, "cat_arma_455", 1, 70, ""],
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
# v18 montarias: id -> [nome, preco, bonus_velocidade(0.3=+30%), nivel_min, cor_hex, descricao]
const MONTARIAS := {
    "cavalo": ["Cavalo da Capital", 800, 0.35, 1, "8a5a35", "Rapido e fiel nas estradas."],
    "lobo_montaria": ["Lobo de Guerra", 2500, 0.45, 8, "6e7278", "Fareja hunt de longe."],
    "veado": ["Veado da Floresta", 4000, 0.55, 12, "a87a4a", "Salta raizes sem perder passo."],
    "urso": ["Urso da Neve", 7000, 0.50, 18, "e8ecec", "Lento pra cansar, impossivel de derrubar."],
    "lagarto": ["Lagarto do Vulcao", 12000, 0.65, 25, "c94f26", "Anda sobre pedra quente rindo."],
    "dragao_filhote": ["Dragao Filhote da Miragem", 30000, 0.85, 40, "2e6e8a", "O mais rapido do reino. Nao voa ainda."],
}
# v18 dungeons: id -> [nome, andar, nivel_rec, boss_id, [ondas[[monstro,qtd]...]], ouro, xp]
# entrada perto da cidade subterranea do andar; arena reservada em (120,120)
const DUNGEONS := {
    "dg_cavernas": ["Toca do Rei Rato", 8, 6, "rei_rato", [[["rato", 4], ["morcego", 2]], [["esqueleto", 3], ["goblin_mineiro", 2]]], 600, 1200],
    "dg_aranha": ["Teia da Rainha", 9, 12, "rainha_aranha", [[["aranha_caverna", 4]], [["esqueleto", 3], ["aranha_caverna", 3]]], 1100, 2400],
    "dg_orc": ["Fortaleza Orc", 10, 20, "senhor_orc", [[["orc_guerreiro", 4]], [["orc_xama", 2], ["troll", 2]]], 2000, 4500],
    "dg_minotauro": ["Labirinto do Rei", 11, 28, "minotauro_rei", [[["minotauro", 3]], [["cavaleiro_morto_vivo", 3], ["troll", 2]]], 3200, 7000],
    "dg_vampiro": ["Cripta do Lorde", 12, 36, "vampiro_lorde", [[["zumbi", 4], ["fantasma", 2]], [["vampiro", 3], ["lich_menor", 1]]], 5000, 11000],
    "dg_cristal": ["Coracao da Gruta", 13, 46, "coracao_cristal", [[["golem_cristal", 3]], [["elemental_gelo", 3], ["dragao_jovem", 1]]], 8000, 17000],
    "dg_lava": ["Forja do Senhor da Lava", 14, 58, "senhor_lava", [[["demonio_fogo", 3]], [["elemental_maior", 2], ["dragao_lava", 1]]], 12000, 26000],
    "dg_fundo": ["Trono da Miragem", 15, 72, "guardiao_miragem", [[["dragao_lava", 2], ["demonio_fogo", 3]], [["dragao_anciao", 1]]], 20000, 45000],
}
# v18 PvP offline (arena): rivais por faixa de ranking
# [nome, vocacao, nivel_base, hp_mult, dano_min, dano_max, defesa, alcance, magia_tipo, magia_dano, cor]
const RIVAIS_PVP := [
    ["Rui Punho Leve", "cavaleiro", 5, 1.0, 8, 20, 4, 1.9, "", 0, "c9a86a"],
    ["Nina Flecha Certa", "arqueiro", 12, 1.1, 14, 34, 6, 6.5, "", 0, "7ab86a"],
    ["Caio Chama Curta", "mago", 20, 1.0, 10, 26, 8, 6.0, "fogo", 70, "e07a3a"],
    ["Marta Escudo Vivo", "cavaleiro", 30, 1.6, 24, 58, 18, 1.9, "", 0, "8a9ab8"],
    ["Sibila Sombra", "mago", 42, 1.2, 20, 48, 14, 6.5, "sombra", 150, "7a5aa8"],
    ["Ivo Lenda da Arena", "cavaleiro", 60, 2.0, 40, 95, 30, 2.0, "raio", 180, "d9b84a"],
]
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
    "escudo": "escudo_madeira", "mochila": "", "capacete": "",
    "calca": "", "bota": "", "anel": ""}
var equipamento_conteudo: Array = []  # v17.1: conteudo da mochila equipada
var skill_xp: Array = [0, 0, 0, 0, 0, 0, 0]
var quests_estado := {}       # id -> {estado, progresso}
var quests_feitas: Array = [] # ids entregues (compat sistemas2048)
var vocacao := ""             # cavaleiro|arqueiro|mago|druida ("" = nao escolheu)
var casa := {"propria": false, "moveis": [], "bau": []}  # casa do jogador
var guild := {"nome": "", "nivel": 0, "contribuicao": 0}
var party: Array = []         # ids de COMPANHEIROS (NPCs offline)
var monstros_ativos: Array = []
var corpos: Array = []        # [{pos:Vector2, andar, itens:[[id,qtd]], expira}]
var itens_chao: Array = []    # v17 drop: [{id,qtd,pos, andar,expira,armado}]
var alvo_uid := -1
var _proximo_uid := 1
var _cd_ataque := 0.0
var _cds_magia := {}
var _efeitos: Array = []      # [{tipo, dano_tick, restante, tick_cd, fonte}]
var _saciedade := 0.0         # segundos de regen de comida
var _dist_acumulada := 0.0
var _tempo := 0.0
var _cd_ferramenta := 0.0
var _livros_lidos: Array = []  # ids de livro ja lidos (xp so na 1a leitura)
# v18 montaria/dungeon/pvp/boss
var montarias_possuidas: Array = []
var montaria_ativa := ""
var montado := false
var montaria_stamina := 100.0
var dungeon_atual := {}  # {id, onda, uids:[], fase: onda|boss|bau|fim}
var dungeons_feitas: Array = []
var pvp := {"pontos": 0, "vitorias": 0, "derrotas": 0, "sequencia": 0}
var pvp_atual := {}  # {uid, nome, rival_idx}
var bosses_derrotados: Array = []

func _init() -> void:
    rng.seed = 2027
    jogador = {"nome": "H4YZ1N", "nivel": 1, "xp": 0, "hp": 150, "hp_max": 150,
        "mp": 50, "mp_max": 50, "ouro": 100, "pos": Vector2(1024, 1040),
        "andar": 7, "mortes": 0, "kills": 0, "vocacao": "",
        "addon": "", "imbuement": {}}
    mochila_adicionar("pocao_vida", 3)
    mochila_adicionar("pao", 2)

func definir_seed(s: int) -> void:
    rng.seed = s

func definir_posicao_jogador(pos: Vector2, andar: int) -> void:
    jogador["pos"] = pos
    jogador["andar"] = andar

# ---------------- catalogos ----------------
## Contagem EXATA de itens gerados por categoria (total 1.978).
static func catalogo_contagem() -> Dictionary:
    var saida := {}
    for categoria in CATALOGO.keys():
        saida[String(categoria)] = int(CATALOGO[categoria][0])
    return saida

static func catalogo_id(categoria: String, indice: int) -> String:
    if not CATALOGO.has(categoria):
        return ""
    var qtd := int(CATALOGO[categoria][0])
    if indice < 0 or indice >= qtd:
        return ""
    return "cat_%s_%03d" % [String(CATALOGO[categoria][1]), indice]

## Linha crua [nome, preco, empilha, peso, tipo, ataque, defesa, cura, mana]
## de item fixo OU gerado; [] se nao existe. Todo acesso a item passa aqui.
static func _item_raw(id: String) -> Array:
    if ITENS.has(id):
        return ITENS[id]
    if not id.begins_with("cat_"):
        return []
    var resto := id.substr(4)
    var corte := resto.rfind("_")
    if corte <= 0:
        return []
    var prefixo := resto.substr(0, corte)
    var idx_txt := resto.substr(corte + 1)
    if not idx_txt.is_valid_int() or idx_txt.length() != 3:
        return []
    var indice := int(idx_txt)
    for categoria in CATALOGO.keys():
        var cfg: Array = CATALOGO[categoria]
        if String(cfg[1]) != prefixo:
            continue
        var qtd := int(cfg[0])
        if indice < 0 or indice >= qtd or "%03d" % indice != idx_txt:
            return []
        var bases: Array = cfg[3]
        var meios: Array = CAT_MEIOS[String(cfg[2])]
        var total_comb := bases.size() * meios.size() * CAT_EPITETOS.size()
        # permutacao deterministica (101 coprimo do total): nome unico na
        # categoria e base/material/epiteto variando em toda a faixa
        var p := (indice * 101 + 37) % total_comb
        var base: Array = bases[p % bases.size()]
        var meio := String(meios[(p / bases.size()) % meios.size()])
        var epiteto := String(CAT_EPITETOS[(p / (bases.size() * meios.size()))
            % CAT_EPITETOS.size()])
        var frac := float(indice) / float(maxi(1, qtd - 1))
        return ["%s de %s %s" % [String(base[0]), meio, epiteto],
            int(cfg[4]) + int(round(pow(frac, 1.5) * float(cfg[5]))),
            int(cfg[8]),
            snappedf(float(cfg[6]) + frac * float(cfg[7]), 0.01),
            String(base[1]),
            int(cfg[9]) + int(round(frac * float(cfg[10]))),
            int(cfg[11]) + int(round(frac * float(cfg[12]))),
            int(cfg[13]) + int(round(frac * float(cfg[14]))),
            int(cfg[15]) + int(round(frac * float(cfg[16])))]
    return []

static func item_existe(id: String) -> bool:
    return not _item_raw(id).is_empty()

static func item_categoria(id: String) -> String:
    if ITENS.has(id) or not id.begins_with("cat_"):
        return ""
    var resto := id.substr(4)
    var corte := resto.rfind("_")
    if corte <= 0:
        return ""
    var prefixo := resto.substr(0, corte)
    for categoria in CATALOGO.keys():
        if String(CATALOGO[categoria][1]) == prefixo:
            return String(categoria)
    return ""

static func item_tier(id: String) -> int:  # 0..9 pelo indice; fixo = 0
    var categoria := item_categoria(id)
    if categoria == "":
        return 0
    var qtd := int(CATALOGO[categoria][0])
    var indice := int(id.substr(id.rfind("_") + 1))
    return clampi(int(float(indice) / float(maxi(1, qtd - 1)) * 9.999), 0, 9)

static func item_def(id: String) -> Dictionary:
    var r := _item_raw(id)
    if r.is_empty():
        return {}
    var tipo := String(r[4])
    var tier := item_tier(id)
    return {"id": id, "nome": String(r[0]), "preco": int(r[1]),
        "empilha": int(r[2]), "peso": float(r[3]), "tipo": tipo,
        "ataque": int(r[5]), "defesa": int(r[6]), "cura": int(r[7]),
        "mana": int(r[8]), "categoria": item_categoria(id), "tier": tier,
        "gerado": id.begins_with("cat_"),
        "xp": (5 + tier * 5) if tipo == "livro" else
            ((3 + tier * 3) if tipo == "papel" else 0),
        "buff_ataque": int(r[5]) if tipo == "imbuement" else 0,
        "duracao": (120.0 + float(tier) * 30.0) if tipo == "imbuement" else 0.0}

static func nome_item(id: String) -> String:
    var r := _item_raw(id)
    return String(r[0]) if not r.is_empty() else id

## v17: nome amigavel do tipo p/ inspecao (segurar o item).
static func tipo_item_nome(tipo: String) -> String:
    match tipo:
        "moeda": return "Moeda"
        "consumivel": return "Consumivel"
        "comida": return "Comida"
        "bebida": return "Bebida"
        "arma_espada": return "Arma de espada"
        "arma_machado": return "Arma de machado"
        "arma_clava": return "Arma de clava"
        "arma_distancia": return "Arma de distancia"
        "arma_magia": return "Arma de magia"
        "municao": return "Municao"
        "armadura": return "Armadura"
        "escudo": return "Escudo"
        "livro_magia": return "Livro de magia (equipa no escudo)"
        "capacete": return "Capacete"
        "calca": return "Calca"
        "bota": return "Bota"
        "anel": return "Anel"
        "container": return "Container"
        "loot": return "Produto de criatura / loot"
        "quest": return "Item de quest"
        "ferramenta": return "Ferramenta"
        "chave": return "Chave"
        "decoracao": return "Decoracao de casa"
        "addon": return "Addon (visual)"
        "imbuement": return "Imbuement"
        "livro": return "Livro"
        "papel": return "Papel / pergaminho"
    return tipo.capitalize()

## v17: descricao completa do item p/ janela de inspecao (segurar).
## Tudo sai dos dados reais do item; nada de texto generico sem numero.
static func descricao_item(id: String) -> String:
    var d := item_def(id)
    if d.is_empty():
        return "Item desconhecido."
    var tipo := String(d["tipo"])
    var linhas: Array[String] = []
    var cab := tipo_item_nome(tipo)
    if String(d["categoria"]) != "":
        cab += " · " + String(d["categoria"]).replace("_", " ")
    if int(d["tier"]) > 0:
        cab += " · tier %d/9" % int(d["tier"])
    linhas.append(cab)
    if int(d["ataque"]) > 0:
        linhas.append("Ataque: %d" % int(d["ataque"]))
    if int(d["defesa"]) > 0:
        linhas.append("Defesa: %d" % int(d["defesa"]))
    if int(d["cura"]) > 0:
        linhas.append("Cura: %d de vida" % int(d["cura"]))
    elif tipo == "comida":
        linhas.append("Cura: %d de vida" % (60 if id == "carne_assada" else 25))
    if int(d["mana"]) > 0:
        linhas.append("Mana: +%d" % int(d["mana"]))
    if tipo == "imbuement":
        linhas.append("Buff: +%d de ataque por %.0f s" % [
            int(d["buff_ataque"]), float(d["duracao"])])
    if int(d["xp"]) > 0:
        linhas.append("XP ao ler: %d" % int(d["xp"]))
    if CONTAINERS.has(id):
        linhas.append("Guarda %d slots · ate %.0f kg dentro" % [
            int(CONTAINERS[id][0]), float(CONTAINERS[id][1])])
    linhas.append("Peso: %.2f kg" % float(d["peso"]))
    if int(d["empilha"]) > 1:
        linhas.append("Empilha ate %d no mesmo slot" % int(d["empilha"]))
    linhas.append("Preco base: %d ouro · venda base: %d ouro" % [
        int(d["preco"]), preco_venda(id)])
    match tipo:
        "consumivel", "comida", "bebida":
            linhas.append("Uso: toque no item na mochila p/ usar/comer/beber.")
        "loot":
            linhas.append("Uso: venda num comerciante ou guarde p/ quest.")
        "quest":
            linhas.append("Uso: item de quest — guarde e entregue ao NPC.")
        "ferramenta":
            linhas.append("Uso: toque p/ coletar material (descanso de 5 s).")
        "chave":
            linhas.append("Uso: toque p/ abrir um bau esquecido (ouro + item).")
        "decoracao":
            linhas.append("Uso: toque tendo casa propria p/ decorar.")
        "addon":
            linhas.append("Uso: toque p/ vestir o visual (troca o atual).")
        "imbuement":
            linhas.append("Uso: toque p/ imbuir a arma pelo tempo do buff.")
        "livro":
            linhas.append("Uso: toque p/ ler (XP so na primeira leitura).")
        "papel":
            linhas.append("Uso: toque p/ ler (consome e da XP).")
        "municao":
            linhas.append("Uso: municao de arma de distancia.")
        "moeda":
            linhas.append("Uso: vira ouro direto ao pegar.")
        _:
            if tipo.begins_with("arma") or tipo in ["armadura", "escudo",
                    "livro_magia", "capacete", "calca", "bota", "anel",
                    "container"]:
                linhas.append("Uso: toque p/ abrir · botao Equipar veste · arrastar ou botao Dropar joga no chao.")
    linhas.append("Segure e arraste p/ o chao p/ dropar.")
    return "\n".join(linhas)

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

static func _hash_texto(txt: String) -> int:
    var h := 5381
    for i in txt.length():
        h = ((h * 33) + txt.unicode_at(i)) & 0x7fffffff
    return h

static func _categorias_npc(profissao: String) -> Array:
    var pr := profissao.to_lower()
    if pr.contains("ferreir"):
        return ["armas", "armaduras", "capacetes", "escudos_livros", "botas",
            "calcas", "ferramentas", "imbuements"]
    if pr.contains("alquimist") or pr.contains("encantador") \
            or pr.contains("maga") or pr.contains("vidente"):
        return ["bebidas", "imbuements", "aneis", "livros_papeis",
            "produtos_criatura", "comidas", "escudos_livros"]
    if pr.contains("mineir") or pr.contains("mina"):
        return ["ferramentas", "produtos_criatura", "capacetes", "botas",
            "chaves", "comidas"]
    if pr.contains("cacad") or pr.contains("arqueir") or pr.contains("guia") \
            or pr.contains("lenhador"):
        return ["armas", "botas", "ferramentas", "produtos_criatura",
            "comidas", "calcas"]
    if pr.contains("taverneiro") or pr.contains("fazendeir") \
            or pr.contains("pescad"):
        return ["comidas", "bebidas", "ferramentas", "decoracao",
            "produtos_criatura"]
    if pr.contains("banqueiro") or pr.contains("prefeit"):
        return ["aneis", "decoracao", "livros_papeis", "addons", "chaves",
            "itens_quest"]
    if pr.contains("marinheir"):
        return ["ferramentas", "comidas", "bebidas", "chaves", "decoracao",
            "produtos_criatura"]
    if pr.contains("sacerdote") or pr.contains("coveiro") or pr.contains("ancia"):
        return ["bebidas", "comidas", "livros_papeis", "addons", "aneis",
            "imbuements"]
    if pr.contains("guarda") or pr.contains("capita"):
        return ["armas", "armaduras", "capacetes", "escudos_livros", "calcas",
            "botas"]
    return ["comidas", "bebidas", "ferramentas", "chaves", "decoracao",
        "addons", "aneis", "capacetes", "botas", "calcas", "livros_papeis",
        "itens_quest"]

## ~24 itens gerados rotativos deterministicos por NPC: categoria pela
## profissao, tier pelo andar da cidade (subterranea vende tier maior).
static func _vende_gerados_npc(npc_id: String, profissao: String,
        cidade: String) -> Array:
    var andar := int(CIDADE_ANDAR.get(cidade, 7))
    var frac_base := clampf(float(andar - 7) / 8.0, 0.0, 1.0) * 0.82
    var categorias := _categorias_npc(profissao)
    var saida: Array = []
    for i in 24:
        var categoria := String(categorias[i % categorias.size()])
        var qtd := int(CATALOGO[categoria][0])
        var pseudo := float(_hash_texto(npc_id + "|" + categoria + "|"
            + str(i)) % 1000) / 1000.0
        var frac := clampf(frac_base + pseudo * 0.16, 0.0, 1.0)
        var indice := clampi(int(round(frac * float(qtd - 1))), 0, qtd - 1)
        var item_id := catalogo_id(categoria, indice)
        var guarda := 0
        while saida.has(item_id) and guarda < qtd:
            indice = (indice + 1) % qtd
            item_id = catalogo_id(categoria, indice)
            guarda += 1
        saida.append(item_id)
    return saida

static func npc_def(id: String) -> Dictionary:
    if not NPCS.has(id):
        return {}
    var r: Array = NPCS[id]
    var vende: Array = (r[6] as Array).duplicate()
    if not vende.is_empty():  # quem nao vende nada (Ancia) segue sem loja
        for gerado in _vende_gerados_npc(id, String(r[2]), String(r[1])):
            if not vende.has(gerado):
                vende.append(gerado)
    var compra: Array = (r[3] as Array).duplicate()
    if not compra.is_empty():
        # NPC compra de volta os tipos que ele mesmo vende (incl. gerados)
        for item_id in vende:
            var tipo := String(item_def(String(item_id)).get("tipo", ""))
            if tipo != "" and not compra.has(tipo):
                compra.append(tipo)
    var andar := int(CIDADE_ANDAR.get(String(r[1]), 7))
    return {"id": id, "nome": String(r[0]), "cidade": String(r[1]),
        "profissao": String(r[2]), "compra_tipos": compra,
        "mult_venda": float(r[4]), "mult_compra": float(r[5]),
        "vende": vende, "fala": String(r[7]), "andar": andar,
        "subterranea": andar > 7}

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
    if montado:
        montaria_stamina = clampf(montaria_stamina - absf(distancia) * 0.55, 0.0, 100.0)
    _dist_acumulada += absf(distancia)
    while _dist_acumulada >= 20.0:
        _dist_acumulada -= 20.0
        _treinar("Velocidade", 1)

func velocidade_jogador() -> float:
    var base := 9.0 + float(nivel_skill("Velocidade") - 1) * 0.15
    if montado and MONTARIAS.has(montaria_ativa) and montaria_stamina > 0.0:
        base *= 1.0 + float(MONTARIAS[montaria_ativa][2])
    return base

func bonus_montaria() -> float:
    if montado and MONTARIAS.has(montaria_ativa):
        return float(MONTARIAS[montaria_ativa][2])
    return 0.0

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
        if item_existe(id):
            total += float(item_def(id)["peso"])
    total += _peso_slots(equipamento_conteudo)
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
    return _contar_slots(mochila, id) \
        + _contar_slots(equipamento_conteudo, id)

## Adiciona respeitando empilhamento, slots e peso. Devolve quanto coube.
func mochila_adicionar_parcial(id: String, qtd: int) -> int:
    if not item_existe(id) or qtd <= 0:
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
    if not item_existe(id) or qtd <= 0:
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
    var tirado := _remover_slots(mochila, id, qtd)
    if tirado < qtd:
        tirado += _remover_slots(equipamento_conteudo, id, qtd - tirado)
    return tirado == qtd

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
    if slot_sacola < 0 or slot_sacola >= mochila.size() or not item_existe(id):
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

## v17.1: extrai o slot inteiro (com conteudo) da mochila. Era o bug:
## _remover_slots pula slot com "conteudo", entao container nunca
## equipava nem dropava (mochila_remover devolvia false).
func extrair_slot_mochila(id: String) -> Dictionary:
    for i in mochila.size():
        if String(mochila[i].get("id", "")) == id:
            var slot: Dictionary = mochila[i]
            mochila.remove_at(i)
            return slot
    return {}

## Devolve slot inteiro p/ mochila sem perder conteudo (desequipar/trocar).
func devolver_slot_mochila(slot: Dictionary) -> void:
    if not slot.is_empty():
        mochila.append(slot)

## Guarda item do topo da mochila dentro de um conteudo (container
## aberto, esteja ele na mochila ou equipado). excluir_idx = slot do
## proprio container na mochila (nao guardar ele dentro dele mesmo).
func guardar_em_conteudo(conteudo: Array, container_id: String,
        id: String, qtd: int, excluir_idx := -1) -> bool:
    if not CONTAINERS.has(container_id) or not item_existe(id) or qtd <= 0:
        return false
    if String(item_def(id)["tipo"]) == "container":
        return false  # container dentro de container nao
    var limites: Array = CONTAINERS[container_id]
    if _peso_slots(conteudo) + float(item_def(id)["peso"]) * qtd \
            > float(limites[1]):
        return false
    var livre := 0
    for sl in conteudo:
        if String(sl.get("id", "")) == id:
            livre += int(item_def(id)["empilha"]) - int(sl["qtd"])
    livre += (int(limites[0]) - conteudo.size()) \
        * int(item_def(id)["empilha"])
    if livre < qtd:
        return false
    # tira so do topo da mochila (nao de dentro de outro container)
    var restante := qtd
    var i := mochila.size() - 1
    while i >= 0 and restante > 0:
        if i != excluir_idx and not mochila[i].has("conteudo") \
                and String(mochila[i].get("id", "")) == id:
            var tira := mini(restante, int(mochila[i]["qtd"]))
            mochila[i]["qtd"] = int(mochila[i]["qtd"]) - tira
            restante -= tira
            if int(mochila[i]["qtd"]) <= 0:
                mochila.remove_at(i)
        i -= 1
    if restante > 0:
        mochila_adicionar_parcial(id, qtd - restante)  # devolve o que tirou
        return false
    restante = qtd
    for sl in conteudo:
        if restante <= 0:
            break
        if String(sl.get("id", "")) == id:
            var cabe := mini(restante,
                int(item_def(id)["empilha"]) - int(sl["qtd"]))
            sl["qtd"] = int(sl["qtd"]) + cabe
            restante -= cabe
    while restante > 0:
        var n := mini(restante, int(item_def(id)["empilha"]))
        conteudo.append({"id": id, "qtd": n})
        restante -= n
    return true

## Retira item de um conteudo aberto p/ topo da mochila.
func retirar_de_conteudo(conteudo: Array, id: String, qtd: int) -> bool:
    if _contar_slots(conteudo, id) < qtd:
        return false
    var removido := _remover_slots(conteudo, id, qtd)
    if removido <= 0:
        return false
    if mochila_adicionar(id, removido):
        return true
    conteudo.append({"id": id, "qtd": removido})  # nao coube: devolve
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
    var total := int(item_def(arma).get("ataque", 5)) if item_existe(arma) else 5
    var anel := String(equipamento.get("anel", ""))
    if item_existe(anel):
        total += int(item_def(anel)["ataque"])
    var imb: Dictionary = jogador.get("imbuement", {})
    if not imb.is_empty() and float(imb.get("restante", 0.0)) > 0.0:
        total += int(imb.get("ataque", 0))
    return total

func defesa_total() -> int:
    var total := 0
    for slot in ["armadura", "escudo", "capacete", "calca", "bota", "anel"]:
        var id := String(equipamento.get(slot, ""))
        if item_existe(id):
            total += int(item_def(id)["defesa"])
    return total

func _slot_do_item(id: String) -> String:
    var tipo := String(item_def(id).get("tipo", ""))
    if tipo.begins_with("arma_"):
        return "arma"
    if tipo == "armadura":
        return "armadura"
    if tipo == "escudo" or tipo == "livro_magia":
        return "escudo"
    if tipo in ["capacete", "calca", "bota", "anel"]:
        return tipo
    if tipo == "container":
        return "mochila"  # sacola e mochila grande equipam no slot mochila
    return ""

func equipar(id: String) -> bool:
    var slot := _slot_do_item(id)
    if slot == "" or mochila_contar(id) < 1:
        return false
    var antigo := String(equipamento.get(slot, ""))
    if slot == "mochila":
        # container: extrai slot inteiro (com conteudo), nao mochila_remover
        var extraido := extrair_slot_mochila(id)
        if extraido.is_empty():
            return false
        if antigo != "" and item_existe(antigo):
            devolver_slot_mochila({"id": antigo, "qtd": 1,
                "conteudo": equipamento_conteudo})
        equipamento[slot] = id
        equipamento_conteudo = extraido.get("conteudo", [])
        return true
    if not mochila_remover(id, 1):
        return false
    equipamento[slot] = id
    if antigo != "" and item_existe(antigo):
        mochila_adicionar_parcial(antigo, 1)
    return true

## Desequipa a mochila/sacola equipada de volta p/ grade (com conteudo).
func desequipar_mochila() -> bool:
    var atual := String(equipamento.get("mochila", ""))
    if atual == "":
        return false
    equipamento["mochila"] = ""
    devolver_slot_mochila({"id": atual, "qtd": 1,
        "conteudo": equipamento_conteudo})
    equipamento_conteudo = []
    return true

func _item_gerado_andar(categoria: String, andar: int) -> String:
    var qtd := int(CATALOGO[categoria][0])
    var frac_base := clampf(float(andar - 7) / 8.0, 0.0, 1.0) * 0.75
    var frac := clampf(frac_base + rng.randf() * 0.25, 0.0, 1.0)
    return catalogo_id(categoria,
        clampi(int(round(frac * float(qtd - 1))), 0, qtd - 1))

func usar_item(id: String) -> Dictionary:
    var d := item_def(id)
    if d.is_empty() or mochila_contar(id) < 1:
        return {"ok": false, "motivo": "sem_item", "msg": "Voce nao tem esse item."}
    var tipo := String(d["tipo"])
    var nome := String(d["nome"])
    if _slot_do_item(id) != "":
        if equipar(id):
            return {"ok": true, "equipado": id, "msg": "Equipou " + nome + "."}
        return {"ok": false, "motivo": "nao_equipou", "msg": "Nao deu pra equipar."}
    if id == "racao_montaria":
        if montaria_ativa == "":
            return {"ok": false, "motivo": "sem_montaria", "msg": "Sem montaria ativa pra alimentar."}
        mochila_remover(id, 1)
        montaria_stamina = 100.0
        return {"ok": true, "msg": "Montaria alimentada: stamina cheia."}
    if tipo == "consumivel" or tipo == "comida" or tipo == "bebida":
        var cura := int(d["cura"])
        var mana := int(d["mana"])
        if tipo == "comida" and cura <= 0:  # pao/carne fixos
            cura = 60 if id == "carne_assada" else 25
        var precisa_hp := cura > 0 and int(jogador["hp"]) < int(jogador["hp_max"])
        var precisa_mp := mana > 0 and int(jogador["mp"]) < int(jogador["mp_max"])
        if not precisa_hp and not precisa_mp:
            return {"ok": false, "motivo": "hp_cheio" if cura > 0 else "mp_cheio",
                "msg": "Voce ja esta cheio."}
        mochila_remover(id, 1)
        jogador["hp"] = mini(int(jogador["hp_max"]), int(jogador["hp"]) + cura)
        jogador["mp"] = mini(int(jogador["mp_max"]), int(jogador["mp"]) + mana)
        if tipo == "comida":
            _saciedade = 60.0 + float(int(d["tier"])) * 15.0
        return {"ok": true, "cura": cura, "mana": mana,
            "saciedade_s": _saciedade, "msg": "Usou " + nome + "."}
    if tipo == "ferramenta":
        if _cd_ferramenta > 0.0:
            return {"ok": false, "motivo": "cooldown",
                "restante": _cd_ferramenta,
                "msg": "Ferramenta descansando: %.0fs." % ceilf(_cd_ferramenta)}
        var ganho := _item_gerado_andar("produtos_criatura",
            int(jogador["andar"]))
        if mochila_adicionar_parcial(ganho, 1) < 1:
            return {"ok": false, "motivo": "sem_espaco_ou_peso",
                "msg": "Mochila cheia: nao coube o material."}
        _cd_ferramenta = 5.0
        return {"ok": true, "item_ganho": ganho, "qtd": 1,
            "msg": "Com %s voce rendeu %s." % [nome, nome_item(ganho)]}
    if tipo == "chave":
        mochila_remover(id, 1)
        var ouro := maxi(20, int(d["preco"]) * 3 / 4)
        _mudar_ouro(ouro)
        var achado := _item_gerado_andar("produtos_criatura",
            int(jogador["andar"]))
        var entrou := mochila_adicionar_parcial(achado, 1)
        return {"ok": true, "ouro": ouro,
            "item_ganho": achado if entrou > 0 else "",
            "msg": "A chave abriu um bau esquecido: +%d de ouro%s." % [ouro,
                (" e " + nome_item(achado)) if entrou > 0 else ""]}
    if tipo == "decoracao":
        if not bool(casa.get("propria", false)):
            return {"ok": false, "motivo": "sem_casa",
                "msg": "Sem casa propria nao da pra decorar. Compre uma casa primeiro."}
        mochila_remover(id, 1)
        (casa["moveis"] as Array).append(id)
        return {"ok": true, "movel": id,
            "msg": nome + " agora decora sua casa."}
    if tipo == "addon":
        var anterior := String(jogador.get("addon", ""))
        mochila_remover(id, 1)
        jogador["addon"] = id
        if anterior != "" and anterior != id:
            mochila_adicionar_parcial(anterior, 1)
        return {"ok": true, "addon": id, "msg": "Addon equipado: " + nome + "."}
    if tipo == "imbuement":
        mochila_remover(id, 1)
        jogador["imbuement"] = {"id": id, "ataque": int(d["buff_ataque"]),
            "restante": float(d["duracao"])}
        return {"ok": true, "buff_ataque": int(d["buff_ataque"]),
            "restante": float(d["duracao"]),
            "msg": "%s imbuida: +%d de ataque por %.0fs." % [nome,
                int(d["buff_ataque"]), float(d["duracao"])]}
    if tipo == "livro":
        if _livros_lidos.has(id):
            return {"ok": true, "xp": 0,
                "msg": "Voce rele " + nome + ". Nada de novo dessa vez."}
        _livros_lidos.append(id)
        ganhar_xp_jogador(int(d["xp"]))
        return {"ok": true, "xp": int(d["xp"]),
            "msg": "Leu %s: +%d de XP." % [nome, int(d["xp"])]}
    if tipo == "papel":
        mochila_remover(id, 1)
        ganhar_xp_jogador(int(d["xp"]))
        return {"ok": true, "xp": int(d["xp"]),
            "msg": "Leu %s: +%d de XP." % [nome, int(d["xp"])]}
    return {"ok": false, "motivo": "nao_usavel",
        "msg": nome + " nao se usa assim."}

# ---------------- trade ----------------
static func preco_compra(id: String) -> int:  # jogador comprando (base)
    var r := _item_raw(id)
    return int(r[1]) if not r.is_empty() else 0

static func preco_venda(id: String) -> int:  # jogador vendendo (base 60%)
    var r := _item_raw(id)
    return maxi(1, int(r[1]) * 6 / 10) if not r.is_empty() else 0

func preco_compra_npc(npc_id: String, item_id: String) -> int:
    var npc := npc_def(npc_id)
    if npc.is_empty() or not item_existe(item_id):
        return 0
    return maxi(1, int(round(float(preco_compra(item_id)) * float(npc["mult_compra"]))))

func preco_venda_npc(npc_id: String, item_id: String) -> int:
    var npc := npc_def(npc_id)
    if npc.is_empty() or not item_existe(item_id):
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
            "ataque": int(def["ataque"]), "defesa": int(def["defesa"]),
            "cura": int(def["cura"]), "mana": int(def["mana"]),
            "categoria": String(def["categoria"]), "tier": int(def["tier"]),
            "gerado": bool(def["gerado"]),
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
    # v15: produto de criatura gerado (comum) e equipamento gerado (raro),
    # tier pelo andar: subsolo fundo dropa item de tier maior
    if rng.randf() < 0.35:
        saida.append([_item_gerado_andar("produtos_criatura", andar),
            rng.randi_range(1, 2)])
    var chance_equip := 0.02 + maxf(0.0, float(andar - 7)) * 0.006
    if bool(monstro_def(id).get("boss", false)):
        chance_equip += 0.04
    if rng.randf() < chance_equip:
        var categorias_equip := ["armas", "armaduras", "capacetes",
            "escudos_livros", "botas", "calcas", "aneis"]
        saida.append([_item_gerado_andar(
            String(categorias_equip[rng.randi_range(0,
                categorias_equip.size() - 1)]), andar), 1])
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

# ---------------- v17: dropar / pegar do chao ----------------
## Solta item da mochila (origem="mochila") ou equipado (origem=slot,
## ex "arma") no chao. Fica em itens_chao, visivel e salvo. NAO volta
## sozinho: so pega de novo depois de se afastar (armado) e encostar,
## ou tocando nele de perto. Expira em 30 min de jogo.
func dropar_item(id: String, qtd: int, pos: Vector2, andar: int,
        origem := "mochila") -> Dictionary:
    if not item_existe(id) or qtd <= 0:
        return {"ok": false, "motivo": "item_invalido"}
    var conteudo_drop: Array = []
    var tem_conteudo := false
    if origem == "mochila":
        if String(item_def(id)["tipo"]) == "container":
            var extraido := extrair_slot_mochila(id)
            if extraido.is_empty():
                return {"ok": false, "motivo": "sem_item"}
            conteudo_drop = extraido.get("conteudo", [])
            tem_conteudo = true
            qtd = 1
        elif mochila_contar(id) < qtd or not mochila_remover(id, qtd):
            return {"ok": false, "motivo": "sem_item"}
    else:
        var slot_eq := "mochila" if origem == "mochila_eq" else origem
        if String(equipamento.get(slot_eq, "")) != id:
            return {"ok": false, "motivo": "nao_equipado"}
        equipamento[slot_eq] = ""
        qtd = 1
        if origem == "mochila_eq" or String(item_def(id)["tipo"]) == "container":
            conteudo_drop = equipamento_conteudo
            equipamento_conteudo = []
            tem_conteudo = true
    for it in itens_chao:
        if not tem_conteudo and not it.has("conteudo") \
                and String(it["id"]) == id and int(it["andar"]) == andar \
                and (it["pos"] as Vector2).distance_to(pos) < 0.6:
            it["qtd"] = int(it["qtd"]) + qtd
            it["expira"] = 1800.0
            it["armado"] = false
            return {"ok": true, "id": id, "qtd": qtd, "pos": it["pos"]}
    var novo_chao := {"id": id, "qtd": qtd, "pos": pos, "andar": andar,
        "expira": 1800.0, "armado": false}
    if tem_conteudo:
        novo_chao["conteudo"] = conteudo_drop
    itens_chao.append(novo_chao)
    while itens_chao.size() > 300:
        itens_chao.remove_at(0)
    return {"ok": true, "id": id, "qtd": qtd, "pos": pos}

## Pega o item do chao idx (peso/slots mandam). Devolve quanto entrou.
func pegar_item_chao(idx: int) -> Dictionary:
    if idx < 0 or idx >= itens_chao.size():
        return {"ok": false, "motivo": "sem_item", "entrou": 0}
    var it: Dictionary = itens_chao[idx]
    if it.has("conteudo"):
        if mochila.size() >= slots_maximos() \
                or peso_total() + float(item_def(String(it["id"]))["peso"]) \
                    + _peso_slots(it["conteudo"]) > peso_maximo() + 0.001:
            return {"ok": false, "motivo": "sem_espaco_ou_peso",
                "entrou": 0, "id": String(it["id"])}
        devolver_slot_mochila({"id": String(it["id"]), "qtd": 1,
            "conteudo": it["conteudo"]})
        itens_chao.remove_at(idx)
        return {"ok": true, "id": String(it["id"]), "entrou": 1}
    var entrou := mochila_adicionar_parcial(String(it["id"]), int(it["qtd"]))
    if entrou <= 0:
        return {"ok": false, "motivo": "sem_espaco_ou_peso", "entrou": 0,
            "id": String(it["id"])}
    it["qtd"] = int(it["qtd"]) - entrou
    if int(it["qtd"]) <= 0:
        itens_chao.remove_at(idx)
    return {"ok": true, "id": String(it["id"]), "entrou": entrou}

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
        "cor": d["cor"], "escala": float(d["escala"]), "xp": int(d["xp"]),
        "fase_boss": 1, "dungeon": "", "pvp": false, "sem_respawn": false,
        "aggro_avisado": false})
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
        var def_base := int(m.get("pvp_defesa", int(d["defesa"]))) if bool(m.get("pvp", false)) else int(d["defesa"])
        reducao = int(round(float(def_base) * rng.randf_range(0.5, 1.0)))
    var dano := maxi(0, bruto - reducao)
    m["hp"] = maxi(0, int(m["hp"]) - dano)
    m["aggro"] = true
    monstro_ferido.emit(int(m["uid"]), dano, int(m["hp"]))
    eventos.append({"tipo": "monstro_ferido", "uid": int(m["uid"]),
        "id": String(m["id"]), "dano": dano, "hp": int(m["hp"]),
        "dano_tipo": tipo})
    _chamar_ajuda(m, eventos)
    # v18 fase de boss: 50% enfurece+invoca, 25% especial
    if bool(m.get("boss", false)) and int(m["hp"]) > 0:
        var frac_b := float(int(m["hp"])) / float(maxi(1, int(m["hp_max"])))
        var fase_alvo := 3 if frac_b <= 0.25 else (2 if frac_b <= 0.5 else 1)
        if fase_alvo > int(m.get("fase_boss", 1)):
            m["fase_boss"] = fase_alvo
            eventos.append({"tipo": "boss_fase", "uid": int(m["uid"]),
                "id": String(m["id"]), "nome": String(m["nome"]),
                "fase": fase_alvo, "pos": m["pos"], "andar": int(m["andar"])})
            if fase_alvo == 2:
                var d_b := monstro_def(String(m["id"]))
                var lacaios: Array = HUNTS.get(String(d_b["hunt"]), ["", 7, 7, 1, "", []])[5]
                for li in mini(2, lacaios.size()):
                    var uid_l := spawn_monstro(String(lacaios[li]),
                        (m["pos"] as Vector2) + Vector2(2.5 if li == 0 else -2.5, 1.5),
                        int(m["andar"]))
                    var lac := monstro_por_uid(uid_l)
                    if not lac.is_empty():
                        lac["aggro"] = true
                        lac["dungeon"] = String(m.get("dungeon", ""))
                        lac["sem_respawn"] = true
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
    m["respawn"] = 999999.0 if bool(m.get("sem_respawn", false)) else (RESPAWN_BOSS if bool(m["boss"]) else RESPAWN_PADRAO)
    if bool(m.get("boss", false)) and not bosses_derrotados.has(String(m["id"])):
        bosses_derrotados.append(String(m["id"]))
    if bool(m.get("boss", false)):
        eventos.append({"tipo": "boss_morreu", "uid": int(m["uid"]),
            "id": String(m["id"]), "nome": String(m["nome"]),
            "pos": m["pos"], "andar": int(m["andar"])})
    if bool(m.get("pvp", false)):
        _pvp_vitoria(m, eventos)
    jogador["kills"] = int(jogador["kills"]) + 1
    var xp := int(m["xp"])
    ganhar_xp_jogador(xp)
    var loot := rolar_loot(String(m["id"]), int(m["andar"]))
    # corpo sempre existe (mesmo sem loot): classico do genero e o teste
    # de integracao nao depende da sorte da rolagem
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
    if bool(rolagem["critico"]):
        eventos.append({"tipo": "critico", "uid": int(m["uid"]), "dano": dano})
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
    if montado and dano > 0 and rng.randf() < 0.18:
        montado = false
        eventos.append({"tipo": "desmontou", "motivo": "dano"})
    if int(jogador["hp"]) <= 0:
        if not pvp_atual.is_empty():
            _pvp_derrota(eventos)
        else:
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
    _cd_ferramenta = maxf(0.0, _cd_ferramenta - delta)
    var imb: Dictionary = jogador.get("imbuement", {})
    if not imb.is_empty():
        imb["restante"] = float(imb.get("restante", 0.0)) - delta
        if float(imb["restante"]) <= 0.0:
            jogador["imbuement"] = {}
            eventos.append({"tipo": "imbuement_fim", "id": String(imb.get("id", ""))})
        else:
            jogador["imbuement"] = imb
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
    # v17: itens dropados expiram e "armam" p/ pegar so depois que o
    # jogador se afasta (senao dropava e pegava de volta no mesmo passo)
    var gi := itens_chao.size() - 1
    while gi >= 0:
        var git: Dictionary = itens_chao[gi]
        git["expira"] = float(git.get("expira", 1800.0)) - delta
        if float(git["expira"]) <= 0.0:
            itens_chao.remove_at(gi)
        elif not bool(git.get("armado", false)) \
                and int(git["andar"]) == int(jogador["andar"]) \
                and (git["pos"] as Vector2).distance_to(jogador["pos"]) > 1.8:
            git["armado"] = true
        gi -= 1
    # v18 stamina da montaria: galopar cansa, parado recupera
    if montado:
        if montaria_stamina <= 0.0:
            montado = false
            eventos.append({"tipo": "desmontou", "motivo": "cansada"})
    else:
        montaria_stamina = clampf(montaria_stamina + delta * 4.0, 0.0, 100.0)
    _tick_dungeon(eventos)
    # monstros
    for m in monstros_ativos:
        _tick_monstro(m, delta, eventos)
    # ataque automatico do jogador no alvo marcado
    if alvo_uid >= 0 and _cd_ataque <= 0.0:
        _atacar_alvo(eventos)
    return eventos

func _tick_monstro(m: Dictionary, delta: float, eventos: Array) -> void:
    var d := monstro_def(String(m["id"]))
    if bool(m.get("pvp", false)):
        var pd: Array = m.get("pvp_dano", [8, 20])
        d["dano_min"] = int(pd[0]); d["dano_max"] = int(pd[1])
        d["alcance"] = float(m.get("pvp_alcance", 1.9))
        d["magia_tipo"] = String(m.get("pvp_magia", ""))
        d["magia_dano"] = int(m.get("pvp_magia_dano", 0))
        d["magia_alcance"] = 7.0; d["magia_chance"] = 45
        d["velocidade"] = 3.9; d["visao"] = 30.0; d["foge_abaixo"] = 0.0
        if bool(m.get("pvp_pocao", false)) and String(m["estado"]) != "morto" \
                and float(int(m["hp"])) < float(int(m["hp_max"])) * 0.35:
            m["pvp_pocao"] = false
            m["hp"] = mini(int(m["hp_max"]), int(m["hp"]) + int(float(int(m["hp_max"])) * 0.35))
            eventos.append({"tipo": "pvp_pocao", "uid": int(m["uid"]),
                "nome": String(m["nome"])})
    if bool(m.get("boss", false)) and int(m.get("fase_boss", 1)) >= 2:
        d["velocidade"] = float(d["velocidade"]) * (1.25 if int(m["fase_boss"]) == 2 else 1.45)
        d["dano_max"] = int(round(float(int(d["dano_max"])) * (1.2 if int(m["fase_boss"]) == 2 else 1.4)))
        d["cadencia"] = float(d["cadencia"]) * 0.8
    if String(m["estado"]) == "morto":
        m["respawn"] = float(m["respawn"]) - delta
        if float(m["respawn"]) <= 0.0:
            m["hp"] = int(m["hp_max"])
            m["pos"] = m["casa"]
            m["estado"] = "ocioso"
            m["aggro"] = false
            m["ajuda_chamada"] = false
            m["fase_boss"] = 1
            m["aggro_avisado"] = false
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
            if bool(m.get("boss", false)) and not bool(m.get("aggro_avisado", false)):
                m["aggro_avisado"] = true
                eventos.append({"tipo": "boss_aggro", "uid": int(m["uid"]),
                    "id": String(m["id"]), "nome": String(m["nome"]),
                    "pos": m["pos"], "andar": int(m["andar"])})
    # leash: longe demais de casa, volta e cura (nao persegue o mapa todo)
    # dungeon/pvp: arena fechada, sem leash
    if String(m.get("dungeon", "")) == "" and not bool(m.get("pvp", false)) and pos.distance_to(m["casa"]) > 45.0:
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
            "kills": int(jogador["kills"]),
            "addon": String(jogador.get("addon", "")),
            "imbuement": (jogador.get("imbuement", {}) as Dictionary).duplicate()},
        "addon": String(jogador.get("addon", "")),
        "imbuement": (jogador.get("imbuement", {}) as Dictionary).duplicate(),
        "livros_lidos": _livros_lidos.duplicate(),
        "mochila": mochila.duplicate(true),
        "equipamento": equipamento.duplicate(),
        "equipamento_conteudo": equipamento_conteudo.duplicate(true),
        "skill_xp": skill_xp.duplicate(),
        "quests_estado": quests_estado.duplicate(true),
        "quests_feitas": quests_feitas.duplicate(),
        "vocacao": vocacao, "casa": casa.duplicate(true),
        "guild": guild.duplicate(true), "party": party.duplicate(),
        "itens_chao": _itens_chao_serializar(),
        "montarias_possuidas": montarias_possuidas.duplicate(),
        "montaria_ativa": montaria_ativa, "montado": montado,
        "montaria_stamina": montaria_stamina,
        "dungeons_feitas": dungeons_feitas.duplicate(),
        "pvp": pvp.duplicate(), "bosses_derrotados": bosses_derrotados.duplicate(),
    }

func _itens_chao_serializar() -> Array:
    var saida: Array = []
    for it in itens_chao:
        var linha := {"id": String(it["id"]), "qtd": int(it["qtd"]),
            "x": (it["pos"] as Vector2).x, "y": (it["pos"] as Vector2).y,
            "andar": int(it["andar"]), "expira": float(it.get("expira", 1800.0))}
        if it.has("conteudo"):
            linha["conteudo"] = (it["conteudo"] as Array).duplicate(true)
        saida.append(linha)
    return saida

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
    # save antigo sem slots novos: reseta p/ padrao e mescla o que veio
    equipamento = {"arma": "espada_curta", "armadura": "tunica",
        "escudo": "escudo_madeira", "mochila": "", "capacete": "",
        "calca": "", "bota": "", "anel": ""}
    if dados.get("equipamento") is Dictionary:
        for slot in (dados["equipamento"] as Dictionary).keys():
            if equipamento.has(String(slot)):
                equipamento[String(slot)] = String(dados["equipamento"][slot])
    equipamento_conteudo = (dados["equipamento_conteudo"] as Array) \
        .duplicate(true) if dados.get("equipamento_conteudo") is Array else []
    jogador["addon"] = String(dados.get("addon", j.get("addon", "")))
    var imb_salvo: Variant = dados.get("imbuement", j.get("imbuement", {}))
    jogador["imbuement"] = (imb_salvo as Dictionary).duplicate() \
        if imb_salvo is Dictionary else {}
    if dados.get("livros_lidos") is Array:
        _livros_lidos = (dados["livros_lidos"] as Array).duplicate()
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
    itens_chao = []
    if dados.get("itens_chao") is Array:
        for it in dados["itens_chao"]:
            if it is Dictionary and item_existe(String(it.get("id", ""))) \
                    and int(it.get("qtd", 0)) > 0:
                var item_chao := {"id": String(it["id"]),
                    "qtd": int(it["qtd"]),
                    "pos": Vector2(float(it.get("x", 512.5)),
                        float(it.get("y", 528.5))),
                    "andar": clampi(int(it.get("andar", 7)), 0, 15),
                    "expira": float(it.get("expira", 1800.0)),
                    "armado": true}
                if it.get("conteudo") is Array:
                    item_chao["conteudo"] = (it["conteudo"] as Array) \
                        .duplicate(true)
                itens_chao.append(item_chao)
    if dados.get("montarias_possuidas") is Array:
        montarias_possuidas = (dados["montarias_possuidas"] as Array).filter(func(x): return MONTARIAS.has(String(x)))
    montaria_ativa = String(dados.get("montaria_ativa", ""))
    if not montarias_possuidas.has(montaria_ativa):
        montaria_ativa = String(montarias_possuidas[0]) if not montarias_possuidas.is_empty() else ""
    montado = bool(dados.get("montado", false)) and montaria_ativa != ""
    montaria_stamina = clampf(float(dados.get("montaria_stamina", 100.0)), 0.0, 100.0)
    if dados.get("dungeons_feitas") is Array:
        dungeons_feitas = (dados["dungeons_feitas"] as Array).duplicate()
    if dados.get("pvp") is Dictionary:
        for k in pvp.keys():
            pvp[k] = int((dados["pvp"] as Dictionary).get(k, pvp[k]))
    if dados.get("bosses_derrotados") is Array:
        bosses_derrotados = (dados["bosses_derrotados"] as Array).duplicate()
    dungeon_atual = {}
    pvp_atual = {}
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


# ---------------- v18: montarias / dungeons / PvP arena ----------------
static func montaria_def(id: String) -> Dictionary:
    if not MONTARIAS.has(id):
        return {}
    var r: Array = MONTARIAS[id]
    return {"id": id, "nome": String(r[0]), "preco": int(r[1]),
        "bonus": float(r[2]), "nivel_min": int(r[3]),
        "cor": Color.html(String(r[4])), "descricao": String(r[5])}

func comprar_montaria(id: String) -> Dictionary:
    var d := montaria_def(id)
    if d.is_empty():
        return {"ok": false, "motivo": "montaria_invalida"}
    if montarias_possuidas.has(id):
        montaria_ativa = id
        return {"ok": true, "ja_tinha": true, "nome": String(d["nome"])}
    if int(jogador["nivel"]) < int(d["nivel_min"]):
        return {"ok": false, "motivo": "nivel_baixo", "nivel_min": int(d["nivel_min"])}
    if int(jogador["ouro"]) < int(d["preco"]):
        return {"ok": false, "motivo": "sem_ouro", "preco": int(d["preco"])}
    _mudar_ouro(-int(d["preco"]))
    montarias_possuidas.append(id)
    montaria_ativa = id
    montaria_stamina = 100.0
    return {"ok": true, "nome": String(d["nome"]), "preco": int(d["preco"])}

func selecionar_montaria(id: String) -> Dictionary:
    if not montarias_possuidas.has(id):
        return {"ok": false, "motivo": "nao_possui"}
    montaria_ativa = id
    return {"ok": true, "nome": String(montaria_def(id)["nome"])}

func alternar_montaria() -> Dictionary:
    if montaria_ativa == "":
        return {"ok": false, "motivo": "sem_montaria",
            "msg": "Sem montaria. Compre no Menu > Montarias."}
    if montado:
        montado = false
        return {"ok": true, "montado": false, "nome": String(montaria_def(montaria_ativa)["nome"])}
    if montaria_stamina <= 5.0:
        return {"ok": false, "motivo": "cansada",
            "msg": "Montaria cansada: espere ou use Racao de Montaria."}
    montado = true
    return {"ok": true, "montado": true, "nome": String(montaria_def(montaria_ativa)["nome"]),
        "bonus": bonus_montaria()}

static func dungeon_def(id: String) -> Dictionary:
    if not DUNGEONS.has(id):
        return {}
    var r: Array = DUNGEONS[id]
    return {"id": id, "nome": String(r[0]), "andar": int(r[1]),
        "nivel_rec": int(r[2]), "boss": String(r[3]),
        "ondas": (r[4] as Array).duplicate(true), "ouro": int(r[5]), "xp": int(r[6])}

func dungeon_do_andar(andar: int) -> String:
    for id in DUNGEONS.keys():
        if int(DUNGEONS[id][1]) == andar:
            return String(id)
    return ""

## Comeca dungeon na arena (centro dado pelo main/mapa). Ondas -> boss -> bau.
func iniciar_dungeon(id: String, centro: Vector2) -> Dictionary:
    var d := dungeon_def(id)
    if d.is_empty():
        return {"ok": false, "motivo": "dungeon_invalida"}
    if not dungeon_atual.is_empty():
        return {"ok": false, "motivo": "ja_em_dungeon"}
    dungeon_atual = {"id": id, "onda": -1, "uids": [], "fase": "onda",
        "centro": centro, "andar": int(d["andar"])}
    montado = false
    var eventos: Array = []
    _dungeon_proxima_onda(eventos)
    return {"ok": true, "nome": String(d["nome"]), "eventos": eventos,
        "nivel_rec": int(d["nivel_rec"])}

func _dungeon_spawn(monstro_id: String, centro: Vector2, andar: int, boss := false) -> int:
    var ang := rng.randf_range(0.0, TAU)
    var dist := 3.0 if boss else rng.randf_range(5.0, 10.0)
    var pos := centro + Vector2(cos(ang), sin(ang)) * dist
    var uid := spawn_monstro(monstro_id, pos, andar)
    var m := monstro_por_uid(uid)
    if not m.is_empty():
        m["dungeon"] = String(dungeon_atual.get("id", ""))
        m["sem_respawn"] = true
        m["aggro"] = true
        m["casa"] = centro
    return uid

func _dungeon_proxima_onda(eventos: Array) -> void:
    var d := dungeon_def(String(dungeon_atual["id"]))
    var onda := int(dungeon_atual["onda"]) + 1
    dungeon_atual["onda"] = onda
    dungeon_atual["uids"] = []
    var centro: Vector2 = dungeon_atual["centro"]
    var andar := int(dungeon_atual["andar"])
    if onda < (d["ondas"] as Array).size():
        dungeon_atual["fase"] = "onda"
        for grupo in d["ondas"][onda]:
            for i in int(grupo[1]):
                (dungeon_atual["uids"] as Array).append(
                    _dungeon_spawn(String(grupo[0]), centro, andar))
        eventos.append({"tipo": "dungeon_onda", "id": String(d["id"]),
            "nome": String(d["nome"]), "onda": onda + 1,
            "total_ondas": (d["ondas"] as Array).size() + 1})
    elif onda == (d["ondas"] as Array).size():
        dungeon_atual["fase"] = "boss"
        (dungeon_atual["uids"] as Array).append(
            _dungeon_spawn(String(d["boss"]), centro, andar, true))
        eventos.append({"tipo": "dungeon_boss", "id": String(d["id"]),
            "nome": String(d["nome"]), "boss": String(d["boss"])})
    else:
        dungeon_atual["fase"] = "bau"
        eventos.append({"tipo": "dungeon_bau", "id": String(d["id"]),
            "nome": String(d["nome"])})

func _tick_dungeon(eventos: Array) -> void:
    if dungeon_atual.is_empty() or String(dungeon_atual.get("fase", "")) in ["bau", "fim"]:
        return
    var vivos := 0
    for uid in dungeon_atual.get("uids", []):
        var m := monstro_por_uid(int(uid))
        if not m.is_empty() and String(m["estado"]) != "morto":
            vivos += 1
    # lacaios invocados pelo boss tambem contam
    for m in monstros_ativos:
        if String(m.get("dungeon", "")) == String(dungeon_atual["id"]) \
                and String(m["estado"]) != "morto" \
                and not (dungeon_atual["uids"] as Array).has(int(m["uid"])):
            vivos += 1
    dungeon_atual["vivos"] = vivos
    if vivos <= 0:
        _dungeon_proxima_onda(eventos)

## Abre o bau final: ouro/xp/item. Main chama ao encostar no bau.
func abrir_bau_dungeon() -> Dictionary:
    if dungeon_atual.is_empty() or String(dungeon_atual.get("fase", "")) != "bau":
        return {"ok": false, "motivo": "sem_bau"}
    var d := dungeon_def(String(dungeon_atual["id"]))
    var primeira := not dungeons_feitas.has(String(d["id"]))
    var ouro := int(d["ouro"]) if primeira else int(d["ouro"]) / 3
    var xp := int(d["xp"]) if primeira else int(d["xp"]) / 3
    _mudar_ouro(ouro)
    ganhar_xp_jogador(xp)
    var item := _item_gerado_andar("armas", int(d["andar"]))
    var entrou := mochila_adicionar_parcial(item, 1)
    mochila_adicionar_parcial("chave_dungeon", 1)
    if primeira:
        dungeons_feitas.append(String(d["id"]))
    dungeon_atual["fase"] = "fim"
    return {"ok": true, "nome": String(d["nome"]), "ouro": ouro, "xp": xp,
        "item": item if entrou > 0 else "", "primeira": primeira}

func sair_dungeon() -> void:
    # limpa monstros da dungeon vivos (desistiu/saiu pelo portal)
    for m in monstros_ativos:
        if String(m.get("dungeon", "")) == String(dungeon_atual.get("id", "x")) \
                and String(m["estado"]) != "morto":
            m["estado"] = "morto"
            m["respawn"] = 999999.0
            m["aggro"] = false
    dungeon_atual = {}

func titulo_pvp() -> String:
    var pts := int(pvp["pontos"])
    if pts >= 500: return "Lenda da Arena"
    if pts >= 300: return "Campeao da Miragem"
    if pts >= 180: return "Gladiador"
    if pts >= 90: return "Duelista"
    if pts >= 35: return "Lutador"
    return "Novato da Arena"

func rival_pvp_atual() -> Dictionary:
    var idx := clampi(int(pvp["pontos"]) / 60, 0, RIVAIS_PVP.size() - 1)
    var r: Array = RIVAIS_PVP[idx]
    return {"idx": idx, "nome": String(r[0]), "vocacao": String(r[1]),
        "nivel": int(r[2])}

## PvP offline: rival NPC com stats de jogador (vocacao/magia/pocao).
## Usa instancia de monstro p/ reusar combate/alvo/HUD, flag pvp.
func iniciar_pvp(centro: Vector2, andar: int) -> Dictionary:
    if not pvp_atual.is_empty():
        return {"ok": false, "motivo": "ja_em_duelo"}
    var info := rival_pvp_atual()
    var r: Array = RIVAIS_PVP[int(info["idx"])]
    # base: bandido (humano) reescrito com stats do rival
    var uid := spawn_monstro("bandido", centro + Vector2(4, 0), andar)
    var m := monstro_por_uid(uid)
    var nivel_r := maxi(int(r[2]), int(jogador["nivel"]) - 2)
    m["nome"] = String(r[0]) + " (Lv." + str(nivel_r) + ")"
    m["hp_max"] = int(round(float(150 + (nivel_r - 1) * 15) * float(r[3])))
    m["hp"] = int(m["hp_max"])
    m["xp"] = 200 + nivel_r * 60
    m["pvp"] = true
    m["sem_respawn"] = true
    m["aggro"] = true
    m["casa"] = centro
    m["escala"] = 1.05
    m["cor"] = Color.html(String(r[10]))
    m["pvp_dano"] = [int(r[4]), int(r[5])]
    m["pvp_defesa"] = int(r[6])
    m["pvp_alcance"] = float(r[7])
    m["pvp_magia"] = String(r[8])
    m["pvp_magia_dano"] = int(r[9])
    m["pvp_pocao"] = true
    montado = false
    pvp_atual = {"uid": uid, "nome": String(r[0]), "rival_idx": int(info["idx"])}
    return {"ok": true, "uid": uid, "nome": String(r[0]),
        "vocacao": String(r[1]), "nivel": nivel_r, "titulo": titulo_pvp()}

func _pvp_vitoria(m: Dictionary, eventos: Array) -> void:
    var ganho := 18 + int(pvp_atual.get("rival_idx", 0)) * 6 + int(pvp["sequencia"]) * 2
    pvp["pontos"] = int(pvp["pontos"]) + ganho
    pvp["vitorias"] = int(pvp["vitorias"]) + 1
    pvp["sequencia"] = int(pvp["sequencia"]) + 1
    var ouro := 150 + int(pvp["pontos"])
    _mudar_ouro(ouro)
    mochila_adicionar_parcial("medalha_arena", 1)
    eventos.append({"tipo": "pvp_vitoria", "nome": String(pvp_atual.get("nome", "")),
        "pontos": ganho, "total_pontos": int(pvp["pontos"]), "ouro": ouro,
        "titulo": titulo_pvp(), "sequencia": int(pvp["sequencia"])})
    pvp_atual = {}

func _pvp_derrota(eventos: Array) -> void:
    var perda := mini(12, int(pvp["pontos"]))
    pvp["pontos"] = maxi(0, int(pvp["pontos"]) - perda)
    pvp["derrotas"] = int(pvp["derrotas"]) + 1
    pvp["sequencia"] = 0
    # arena: sem penalidade de morte, volta com vida cheia (main teleporta)
    jogador["hp"] = int(jogador["hp_max"])
    jogador["mp"] = int(jogador["mp_max"])
    _efeitos.clear()
    for m in monstros_ativos:
        m["aggro"] = false
        if bool(m.get("pvp", false)):
            m["estado"] = "morto"
            m["respawn"] = 999999.0
    alvo_uid = -1
    eventos.append({"tipo": "pvp_derrota", "nome": String(pvp_atual.get("nome", "")),
        "pontos": -perda, "total_pontos": int(pvp["pontos"]),
        "titulo": titulo_pvp()})
    pvp_atual = {}

func sair_pvp() -> void:
    for m in monstros_ativos:
        if bool(m.get("pvp", false)) and String(m["estado"]) != "morto":
            m["estado"] = "morto"
            m["respawn"] = 999999.0
            m["aggro"] = false
    pvp_atual = {}
