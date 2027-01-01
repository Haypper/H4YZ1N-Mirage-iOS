class_name Mapa2048
extends RefCounted
## H4 Miragem — mapa original 2048x2048, 16 andares, streaming por chunk.
## © H4YZ1N · @xzfelipezs. Mapa/sistemas refeitos do zero; nenhum dado,
## codigo, sprite ou mapa da CipSoft. Dados: mapa2048/mapa2048.pack
## (chunks 128x128 RLE, formato H4M2) + manifest.json. 100% offline.

const LARGURA := 2048
const ALTURA := 2048
const ANDARES := 16
const CHUNK := 128
const CHUNKS_X := LARGURA / CHUNK
const CHUNKS_Y := ALTURA / CHUNK
const ANDAR_SUPERFICIE := 7
const SPAWN := Vector3(1024, 0, 1040)
const CACHE_MAX := 25  # 5x5 chunks = 640x640 tiles na memoria, no maximo

const BIOMA_NOME := ["Agua", "Planicie da Capital", "Floresta", "Deserto",
	"Pantano", "Neve", "Terras Vulcanicas", "Campo do Sul", "Caverna",
	"Masmorra", "Lava", "Gruta de Cristal", "Torre/Telhado"]
const BIOMA_TEXTURA := ["", "cobblestone_square", "forest_ground_04",
	"dry_ground_rocks", "mossy_cobblestone", "stone_tiles",
	"cracked_red_ground", "forest_floor", "rock_wall_05", "mossy_sandstone",
	"cracked_red_ground", "coral_ground_02", "red_slate_roof_tiles_01"]
const BIOMA_ANDAVEL := [false, true, true, true, true, true, true, true,
	true, true, false, true, true]
const BIOMA_COR := [Color(0.05, 0.25, 0.55), Color(0.55, 0.75, 0.40),
	Color(0.20, 0.45, 0.22), Color(0.85, 0.72, 0.42), Color(0.25, 0.38, 0.25),
	Color(0.92, 0.94, 0.96), Color(0.38, 0.28, 0.26), Color(0.45, 0.68, 0.35),
	Color(0.30, 0.27, 0.25), Color(0.35, 0.30, 0.38), Color(0.95, 0.35, 0.08),
	Color(0.55, 0.80, 0.85), Color(0.65, 0.30, 0.25)]
const CIDADES := [
	["Capital Miragem", 1024, 1024], ["Cidade da Neve", 1024, 430],
	["Cidade da Floresta", 1620, 520], ["Vila do Porto", 560, 540],
	["Forja do Vulcao", 1500, 1150], ["Oasis do Sul", 520, 1620],
	["Porto do Pantano", 1620, 1620],
]

var _pack := PackedByteArray()
var _offsets := PackedInt32Array()
var _tamanhos := PackedInt32Array()
var _dados_ini := 0
var _cache := {}
var _lru: Array[int] = []

func carregado() -> bool:
	return not _pack.is_empty()

func carregar() -> bool:
	if carregado():
		return true
	var bytes := FileAccess.get_file_as_bytes("res://mapa2048/mapa2048.pack")
	if bytes.is_empty():  # IPA: arquivo solto dentro do .app (fora do .pck)
		bytes = FileAccess.get_file_as_bytes(
			OS.get_executable_path().get_base_dir() + "/mapa2048/mapa2048.pack")
	if bytes.size() < 8 or bytes[0] != 0x48 or bytes[1] != 0x34 \
			or bytes[2] != 0x4D or bytes[3] != 0x32:  # "H4M2"
		push_error("Mapa2048: mapa2048.pack ausente ou invalido")
		return false
	var n := bytes.decode_s32(4)
	_offsets.resize(n)
	_tamanhos.resize(n)
	for i in n:
		_offsets[i] = bytes.decode_s32(8 + i * 8)
		_tamanhos[i] = bytes.decode_s32(12 + i * 8)
	_dados_ini = 8 + n * 8
	_pack = bytes
	return true

func _chunk_tiles(cx: int, cy: int, z: int) -> PackedByteArray:
	var id := (z * CHUNKS_Y + cy) * CHUNKS_X + cx
	if _cache.has(id):
		_lru.erase(id)
		_lru.append(id)
		return _cache[id]
	var tiles := PackedByteArray()
	tiles.resize(CHUNK * CHUNK)
	var p := _dados_ini + _offsets[id]
	var fim := p + _tamanhos[id]
	var t := 0
	while p < fim and t < tiles.size():
		var v := _pack[p]
		var rep := _pack[p + 1] | (_pack[p + 2] << 8)
		p += 3
		for i in rep:
			if t >= tiles.size():
				break
			tiles[t] = v
			t += 1
	_cache[id] = tiles
	_lru.append(id)
	while _cache.size() > CACHE_MAX:
		_cache.erase(_lru.pop_front())
	return tiles

func bioma_em(x: int, y: int, z: int) -> int:
	if not carregado() or x < 0 or y < 0 or z < 0 \
			or x >= LARGURA or y >= ALTURA or z >= ANDARES:
		return 0
	var t := _chunk_tiles(x / CHUNK, y / CHUNK, z)
	return t[(y % CHUNK) * CHUNK + (x % CHUNK)]

func andavel(x: int, y: int, z: int) -> bool:
	var b := bioma_em(x, y, z)
	return b < BIOMA_ANDAVEL.size() and BIOMA_ANDAVEL[b]

func nome_bioma(x: int, y: int, z: int) -> String:
	var b := bioma_em(x, y, z)
	return BIOMA_NOME[b] if b < BIOMA_NOME.size() else "?"

## Portal (escada/torre) na posicao: devolve andar destino ou -1.
func portal_em(x: int, y: int, z: int) -> int:
	for c in CIDADES:
		if x == int(c[1]) + 30 and y == int(c[2]) + 30 and z >= 7 and z < 15:
			return z + 1
		if x == int(c[1]) and y == int(c[2]) and z >= 1 and z <= 7:
			return z - 1
	return -1

func cidade_mais_perto(x: int, y: int) -> String:
	var melhor := ""
	var bd := 1 << 30
	for c in CIDADES:
		var d := (x - int(c[1])) * (x - int(c[1])) + (y - int(c[2])) * (y - int(c[2]))
		if d < bd:
			bd = d
			melhor = String(c[0])
	return melhor if bd <= 220 * 220 else ""
