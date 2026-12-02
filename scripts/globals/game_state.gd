extends Node2D

const SOFA := preload("res://resources/furnitune/sofaLVL1.tres")
const ABAJUR1 := preload("res://resources/furnitune/abajurLVL1.tres")
const ABAJUR2 := preload("res://resources/furnitune/abajurLVL2.tres")
const ABAJUR3 := preload("res://resources/furnitune/abajurLVL3.tres")

const ABAJURV2LVL1 := preload("res://resources/furnitune/abajurV2LVL1.tres")
const ABAJURV2LVL2 := preload("res://resources/furnitune/abajurV2LVL2.tres")

const PLANTALVL1 := preload("res://resources/furnitune/plantaLVL1.tres")
const PLANTALVL2 := preload("res://resources/furnitune/plantaLVL2.tres")

const MESA1 := preload("res://resources/furnitune/mesaLVL1.tres")
const MESA2 := preload("res://resources/furnitune/mesaLVL2.tres")

const HALTER1 := preload("res://resources/furnitune/halterLVL1.tres")
const HALTER2 := preload("res://resources/furnitune/halterLVL2.tres")

var dias_restantes: int = 5
var creature_escolhida: CreatureResource = null
var treinamento: bool = false
var mapa_escolhido: String = ""
var inventario: Array[mobiliaRS] = []
var inventario_itens: Array[CardResource] = []
var mobilias_colocadas: Dictionary = {}	
var dinheiro: int = 100


func adicionar_item(card: CardResource) -> void:
	inventario_itens.append(card)

const PASTA_MOBILIAS := "res://resources/furnitune/"

## Converte uma carta de mobília no mobiliaRS correspondente, pelo NOME.
## O card_name da carta deve ser igual ao campo "nome" do móvel
## (ex.: carta "Frangalhos" -> halterLVL1.tres, cujo nome é "Frangalhos").
## A comparação ignora maiúsculas/minúsculas e espaços nas pontas.
## Retorna null se nenhum móvel tiver esse nome.
func mobilia_da_carta(card: CardResource) -> mobiliaRS:
	if card == null:
		return null
	var nome_carta := card.card_name.strip_edges().to_lower()
	if nome_carta == "":
		return null
	for arquivo in DirAccess.get_files_at(PASTA_MOBILIAS):
		if not arquivo.ends_with(".tres"):
			continue
		var m := load(PASTA_MOBILIAS + arquivo) as mobiliaRS
		if m != null and m.nome.strip_edges().to_lower() == nome_carta:
			return m
	return null

## Converte a carta em mobiliaRS e coloca no inventário de mobílias.
## Retorna false (sem alterar nada) se a carta não tiver móvel correspondente.
func adicionar_mobilia(card: CardResource) -> bool:
	var m := mobilia_da_carta(card)
	if m == null:
		push_error("Nenhum mobiliaRS encontrado para a carta '%s'." % (card.card_name if card else "null"))
		return false
	inventario.append(m)
	return true

const QUALIDADES := [
	{"nome": "ruim", "bonus": 0.10},
	{"nome": "bom", "bonus": 0.20},
	{"nome": "excelente", "bonus": 0.25},
]

const STAT_POR_ATRIBUTO := {
	"Força": "creature_attack",
	"Vida": "creature_max_hp",
	"Velocidade": "creature_speed",
}

func _ready() -> void:
	'''
	if inventario.is_empty() and mobilias_colocadas.is_empty():
		inventario.append(SOFA)
		inventario.append(ABAJUR1)
		inventario.append(ABAJUR2)
		inventario.append(ABAJUR3)
		inventario.append(ABAJURV2LVL1)
		inventario.append(ABAJURV2LVL2)
		inventario.append(PLANTALVL1)
		inventario.append(PLANTALVL2)
		inventario.append(MESA1)
		inventario.append(MESA2)
		inventario.append(HALTER1)
		inventario.append(HALTER2)
		'''

func adicionar_dinheiro(recompensa_dinheiro: int):
	dinheiro += recompensa_dinheiro

func _sortear_qualidade(m: mobiliaRS) -> Dictionary:
	var pesos := [m.chance_ruim, m.chance_bom, m.chance_excelente]
	var total := 0
	for p in pesos:
		total += p
	if total <= 0:
		return QUALIDADES[0]

	var r := randi_range(1, total)
	var acumulado := 0
	for i in QUALIDADES.size():
		acumulado += pesos[i]
		if r <= acumulado:
			return QUALIDADES[i]
	return QUALIDADES[0]

func treinar(atributo: String, mobilia: mobiliaRS, criatura_em_cena: Resource = null) -> Dictionary:
	var prop: String = STAT_POR_ATRIBUTO.get(atributo, "")
	if dias_restantes <= 0 or prop == "" or creature_escolhida == null or mobilia == null:
		return {}
	var atual = creature_escolhida.get(prop)
	if atual == null:
		push_warning("CreatureResource não tem a variável '%s'" % prop)
		return {}

	var q := _sortear_qualidade(mobilia)
	var novo
	if atual is int:
		novo = atual + maxi(roundi(atual * q["bonus"]), 1)
	else:
		novo = atual * (1.0 + q["bonus"])

	creature_escolhida.set(prop, novo)
	if criatura_em_cena != null:
		criatura_em_cena.set(prop, novo)
	dias_restantes -= 1	
	return {"qualidade": q["nome"], "bonus": q["bonus"], "antes": atual, "depois": novo}
