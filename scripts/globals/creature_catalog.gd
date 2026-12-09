extends RefCounted

const CREATURE_RESOURCES := [
	preload("res://resources/creatures/chapinho.tres"),
	preload("res://resources/creatures/chapa.tres"),
	preload("res://resources/creatures/chapao.tres"),
	preload("res://resources/creatures/Cebolita.tres"),
	preload("res://resources/creatures/foice.tres"),
	preload("res://resources/creatures/fumiga.tres"),
	preload("res://resources/creatures/Micanga.tres"),
	preload("res://resources/creatures/Petit.tres"),
	preload("res://resources/creatures/Querubim.tres"),
	preload("res://resources/creatures/Seraphin.tres"),
	preload("res://resources/creatures/gadanha.tres"),
	preload("res://resources/creatures/serafiel.tres"),
]

static func todos() -> Array[CreatureResource]:
	var resultado: Array[CreatureResource] = []
	for resource in CREATURE_RESOURCES:
		var criatura := resource as CreatureResource
		if criatura != null:
			resultado.append(criatura)
	return resultado
