extends RefCounted

const CARDS_MANDINHOS := [
	preload("res://resources/cards/cards_mandinhos/card_cebolita.tres"),
	preload("res://resources/cards/cards_mandinhos/card_chapinhofdois.tres"),
	preload("res://resources/cards/cards_mandinhos/card_chapinhoftres.tres"),
	preload("res://resources/cards/cards_mandinhos/card_chapinhofum.tres"),
	preload("res://resources/cards/cards_mandinhos/card_foice.tres"),
	preload("res://resources/cards/cards_mandinhos/card_fumiga.tres"),
	preload("res://resources/cards/cards_mandinhos/card_micanga.tres"),
	preload("res://resources/cards/cards_mandinhos/card_petit.tres"),
	preload("res://resources/cards/cards_mandinhos/card_querubim.tres"),
	preload("res://resources/cards/cards_mandinhos/card_serafim.tres"),
	preload("res://resources/cards/cards_mandinhos/card_gadanha.tres"),
]

const CARDS_MOBILIAS := [
	preload("res://resources/cards/cards_mobilias/abajur_lvl1.tres"),
	preload("res://resources/cards/cards_mobilias/abajur_lvl2.tres"),
	preload("res://resources/cards/cards_mobilias/abajur_lvl3.tres"),
	preload("res://resources/cards/cards_mobilias/abajur_mesa_lvl1.tres"),
	preload("res://resources/cards/cards_mobilias/abajur_mesa_lvl2.tres"),
	preload("res://resources/cards/cards_mobilias/estante_lvl1.tres"),
	preload("res://resources/cards/cards_mobilias/estante_lvl2.tres"),
	preload("res://resources/cards/cards_mobilias/estante_lvl3.tres"),
	preload("res://resources/cards/cards_mobilias/esteira_lvl1.tres"),
	preload("res://resources/cards/cards_mobilias/esteira_lvl2.tres"),
	preload("res://resources/cards/cards_mobilias/esteira_lvl3.tres"),
	preload("res://resources/cards/cards_mobilias/halter_lvl1.tres"),
	preload("res://resources/cards/cards_mobilias/halter_lvl2.tres"),
	preload("res://resources/cards/cards_mobilias/mesa_lvl1.tres"),
	preload("res://resources/cards/cards_mobilias/mesa_lvl2.tres"),
	preload("res://resources/cards/cards_mobilias/planta_lvl1.tres"),
	preload("res://resources/cards/cards_mobilias/planta_lvl2.tres"),
	preload("res://resources/cards/cards_mobilias/sofa_lvl1.tres"),
]

const CARDS_ITENS := [
	preload("res://resources/cards/cards_itens/card_projetil_perseguidor.tres"),
	preload("res://resources/cards/cards_itens/card_roubo_de_vida.tres"),
	preload("res://resources/cards/cards_itens/card_sacrificio_mobilidade.tres"),
	preload("res://resources/cards/cards_itens/card_pacto_vidro.tres"),
	preload("res://resources/cards/cards_itens/card_ultimo_suspiro.tres"),
	preload("res://resources/cards/cards_itens/card_furia_crescente.tres"),
	preload("res://resources/cards/cards_itens/card_pocao_raiva.tres"),
	preload("res://resources/cards/cards_itens/card_pocao_velocidade.tres"),
	preload("res://resources/cards/cards_itens/card_pocao_vida.tres"),
	preload("res://resources/cards/cards_itens/card_taquara.tres"),
]

const MOBILIAS := [
	preload("res://resources/furnitune/abajurLVL1.tres"),
	preload("res://resources/furnitune/abajurLVL2.tres"),
	preload("res://resources/furnitune/abajurLVL3.tres"),
	preload("res://resources/furnitune/abajurV2LVL1.tres"),
	preload("res://resources/furnitune/abajurV2LVL2.tres"),
	preload("res://resources/furnitune/estanteLVL1.tres"),
	preload("res://resources/furnitune/estanteLVL2.tres"),
	preload("res://resources/furnitune/estanteLVL3.tres"),
	preload("res://resources/furnitune/esteiraLVL1.tres"),
	preload("res://resources/furnitune/esteiraLVL2.tres"),
	preload("res://resources/furnitune/esteiraLVL3.tres"),
	preload("res://resources/furnitune/halterLVL1.tres"),
	preload("res://resources/furnitune/halterLVL2.tres"),
	preload("res://resources/furnitune/mesaLVL1.tres"),
	preload("res://resources/furnitune/mesaLVL2.tres"),
	preload("res://resources/furnitune/plantaLVL1.tres"),
	preload("res://resources/furnitune/plantaLVL2.tres"),
	preload("res://resources/furnitune/sofaLVL1.tres"),
]

const ITENS := [
	preload("res://resources/itens/projetil_perseguidor.tres"),
	preload("res://resources/itens/roubo_de_vida.tres"),
	preload("res://resources/itens/sacrificio_mobilidade.tres"),
	preload("res://resources/itens/pacto_vidro.tres"),
	preload("res://resources/itens/ultimo_suspiro.tres"),
	preload("res://resources/itens/furia_crescente.tres"),
	preload("res://resources/itens/pocao_raiva.tres"),
	preload("res://resources/itens/pocao_velocidade.tres"),
	preload("res://resources/itens/pocao_vida.tres"),
	preload("res://resources/itens/taquara.tres"),
]

static func cartas_mandinhos() -> Array[CardResource]:
	return _cards(CARDS_MANDINHOS)

static func cartas_mobilias() -> Array[CardResource]:
	return _cards(CARDS_MOBILIAS)

static func cartas_itens() -> Array[CardResource]:
	return _cards(CARDS_ITENS)

static func mobilias() -> Array[mobiliaRS]:
	var resultado: Array[mobiliaRS] = []
	for resource in MOBILIAS:
		var mobilia := resource as mobiliaRS
		if mobilia != null:
			resultado.append(mobilia)
	return resultado

static func itens() -> Array[ItemResource]:
	var resultado: Array[ItemResource] = []
	for resource in ITENS:
		var item := resource as ItemResource
		if item != null:
			resultado.append(item)
	return resultado

static func _cards(resources: Array) -> Array[CardResource]:
	var resultado: Array[CardResource] = []
	for resource in resources:
		var card := resource as CardResource
		if card != null:
			resultado.append(card)
	return resultado
