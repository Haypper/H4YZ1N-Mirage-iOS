class_name Sistemas2048
extends RefCounted
## H4 Miragem — sistemas refeitos do zero (ideias genericas de MMORPG,
## codigo/nomes/itens proprios; nada da CipSoft). 100% offline, sem servidor.
## Itens+loot, container (mochila), trade, quests, skills. © H4YZ1N.

# id -> [nome, preco base, empilha max]
const ITENS := {
	"pocao_vida": ["Pocao de Vida", 50, 100],
	"pocao_mana": ["Pocao de Mana", 60, 100],
	"moeda": ["Moeda de Ouro", 1, 100000],
	"cristal_miragem": ["Cristal da Miragem", 450, 20],
	"pele_lobo": ["Pele de Lobo", 25, 50],
	"presa": ["Presa Curva", 40, 50],
	"osso": ["Osso Antigo", 15, 50],
	"gelatina": ["Gelatina Viva", 10, 50],
	"escama_dragao": ["Escama do Dragao da Miragem", 2000, 5],
	"minerio_neve": ["Minerio da Neve", 180, 50],
	"madeira_antiga": ["Madeira Antiga", 90, 50],
	"erva_pantano": ["Erva do Pantano", 70, 50],
	"areia_dourada": ["Areia Dourada", 55, 50],
	"pedra_vulcao": ["Pedra do Vulcao", 220, 50],
}
# criatura -> [[item, chance %, min, max], ...]
const LOOT := {
	"Slime": [["gelatina", 70, 1, 2], ["moeda", 50, 1, 8]],
	"Esqueleto": [["osso", 80, 1, 2], ["moeda", 60, 5, 25]],
	"Orc": [["moeda", 90, 10, 60], ["pocao_vida", 20, 1, 1]],
	"Aranha": [["presa", 55, 1, 2], ["erva_pantano", 25, 1, 1]],
	"Lobo": [["pele_lobo", 75, 1, 1], ["presa", 30, 1, 1]],
	"Fantasma": [["cristal_miragem", 15, 1, 1], ["moeda", 70, 20, 90]],
	"Escorpiao": [["areia_dourada", 60, 1, 3], ["presa", 40, 1, 1]],
	"Dragao da Miragem": [["escama_dragao", 100, 1, 3],
		["cristal_miragem", 100, 2, 5], ["moeda", 100, 500, 1500]],
}
const QUESTS := [
	["q_slimes", "Gelatina pra Ancia", "gelatina", 5, 120, 80],
	["q_lobos", "Peles do Norte", "pele_lobo", 8, 300, 220],
	["q_neve", "Minerio da Neve", "minerio_neve", 4, 700, 500],
	["q_pantano", "Ervas do Pantano", "erva_pantano", 10, 650, 480],
	["q_vulcao", "Pedra do Vulcao", "pedra_vulcao", 3, 1100, 900],
	["q_cristal", "Cristais da Gruta", "cristal_miragem", 2, 2500, 2000],
	["q_dragao", "O Dragao da Miragem", "escama_dragao", 1, 8000, 6000],
]
const SKILLS := ["Espada", "Machado", "Clava", "Distancia", "Escudo",
	"Magia", "Velocidade"]

var rng := RandomNumberGenerator.new()
var mochila: Array = []  # [{id, qtd}], capacidade 20 slots
var capacidade := 20
var quests_feitas: Array = []
var skill_xp: Array = [0, 0, 0, 0, 0, 0, 0]

func _init() -> void:
	rng.seed = 2027

static func nome_item(id: String) -> String:
	return String(ITENS[id][0]) if ITENS.has(id) else id

## Rola loot da criatura; subsolo (andar > 7) paga bonus de moedas.
## Devolve [[item_id, qtd], ...].
func rolar_loot(criatura: String, andar: int) -> Array:
	var saida: Array = []
	if not LOOT.has(criatura):
		return saida
	var bonus := 1.0 + maxf(0.0, float(andar - 7)) * 0.15
	for linha in LOOT[criatura]:
		if rng.randf() * 100.0 <= float(linha[1]):
			var q := rng.randi_range(int(linha[2]), int(linha[3]))
			if String(linha[0]) == "moeda":
				q = int(float(q) * bonus)
			saida.append([String(linha[0]), q])
	return saida

func mochila_adicionar(id: String, qtd: int) -> bool:
	if not ITENS.has(id):
		return false
	var empilha := int(ITENS[id][2])
	for s in mochila:
		if String(s["id"]) == id and int(s["qtd"]) < empilha:
			var cabe: int = mini(qtd, empilha - int(s["qtd"]))
			s["qtd"] = int(s["qtd"]) + cabe
			qtd -= cabe
			if qtd == 0:
				return true
	while qtd > 0:
		if mochila.size() >= capacidade:
			return false
		var n: int = mini(qtd, empilha)
		mochila.append({"id": id, "qtd": n})
		qtd -= n
	return true

func mochila_contar(id: String) -> int:
	var t := 0
	for s in mochila:
		if String(s["id"]) == id:
			t += int(s["qtd"])
	return t

func mochila_remover(id: String, qtd: int) -> bool:
	if mochila_contar(id) < qtd:
		return false
	var i := mochila.size() - 1
	while i >= 0 and qtd > 0:
		if String(mochila[i]["id"]) == id:
			var tira: int = mini(qtd, int(mochila[i]["qtd"]))
			mochila[i]["qtd"] = int(mochila[i]["qtd"]) - tira
			qtd -= tira
			if int(mochila[i]["qtd"]) == 0:
				mochila.remove_at(i)
		i -= 1
	return true

## Trade: jogador compra por 100% do preco base, vende por 60%.
static func preco_compra(id: String) -> int:
	return int(ITENS[id][1]) if ITENS.has(id) else 0

static func preco_venda(id: String) -> int:
	return maxi(1, int(ITENS[id][1]) * 6 / 10) if ITENS.has(id) else 0

## Vende todo o loot vendavel (menos pocao/moeda). Devolve ouro ganho.
func vender_loot() -> int:
	var ouro := 0
	var ids: Array = []
	for s in mochila:
		if not ids.has(String(s["id"])):
			ids.append(String(s["id"]))
	for id in ids:
		if id == "pocao_vida" or id == "pocao_mana" or id == "moeda":
			continue
		var q := mochila_contar(id)
		if q > 0 and mochila_remover(id, q):
			ouro += preco_venda(id) * q
	return ouro

## Entrega quests completas (item na mochila). Devolve [[titulo, ouro, xp]].
func entregar_quests() -> Array:
	var feitas: Array = []
	for q in QUESTS:
		if quests_feitas.has(String(q[0])):
			continue
		if mochila_contar(String(q[2])) >= int(q[3]) \
				and mochila_remover(String(q[2]), int(q[3])):
			quests_feitas.append(String(q[0]))
			feitas.append([String(q[1]), int(q[4]), int(q[5])])
	return feitas

func quest_atual() -> String:
	for q in QUESTS:
		if not quests_feitas.has(String(q[0])):
			return "%s\n%s x%d (%d/%d)" % [String(q[1]), nome_item(String(q[2])),
				int(q[3]), mini(mochila_contar(String(q[2])), int(q[3])), int(q[3])]
	return "Todas as quests entregues!"

static func xp_para_nivel(nivel: int) -> int:
	return 0 if nivel <= 1 else int(50.0 * pow(float(nivel - 1), 2.2))

static func nivel_por_xp(xp: int) -> int:
	var n := 1
	while xp_para_nivel(n + 1) <= xp:
		n += 1
	return n

## Soma xp de skill; devolve novo nivel se subiu, senao 0.
func ganhar_skill_xp(idx: int, qtd: int) -> int:
	var antes := nivel_por_xp(int(skill_xp[idx]))
	skill_xp[idx] = int(skill_xp[idx]) + qtd
	var depois := nivel_por_xp(int(skill_xp[idx]))
	return depois if depois > antes else 0

func resumo_mochila() -> String:
	if mochila.is_empty():
		return "Mochila vazia"
	var partes: Array[String] = []
	for s in mochila:
		partes.append("%s x%d" % [nome_item(String(s["id"])), int(s["qtd"])])
	return "\n".join(partes.slice(0, 6))
