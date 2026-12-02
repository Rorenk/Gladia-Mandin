extends Node2D

var dias_restantes: int = 5
var creature_escolhida: CreatureResource = null
var treinamento: bool = false
var mapa_escolhido: String = ""
var inventario: Array[mobiliaRS] = []
var inventario_itens: Array[CardResource] = []
var mobilias_colocadas: Dictionary = {}	
var dinheiro: int = 100
var ciclo: Dictionary = {}
var ultimo_adversario: String = ""
func adicionar_item(card: CardResource) -> void:
	inventario_itens.append(card)

const PASTA_MOBILIAS := "res://resources/furnitune/"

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
	pass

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
	var reg: Dictionary = ciclo.get(atributo, {"antes": atual, "depois": atual, "treinos": 0})
	reg["depois"] = novo
	reg["treinos"] += 1
	ciclo[atributo] = reg
	dias_restantes -= 1	
	return {"qualidade": q["nome"], "bonus": q["bonus"], "antes": atual, "depois": novo}

func novo_ciclo() -> void:
	dias_restantes = 5
	ciclo.clear()