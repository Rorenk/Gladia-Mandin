extends RefCounted

const CREATURE_RESOURCES := [
	preload("res://resources/creatures/chapinhofum.tres"),
	preload("res://resources/creatures/chapinhofdois.tres"),
	preload("res://resources/creatures/chapinhoftres.tres"),
	preload("res://resources/creatures/Cebolita.tres"),
	preload("res://resources/creatures/foice.tres"),
	preload("res://resources/creatures/fumiga.tres"),
	preload("res://resources/creatures/Micanga.tres"),
	preload("res://resources/creatures/Petit.tres"),
	preload("res://resources/creatures/Querubim.tres"),
	preload("res://resources/creatures/Seraphin.tres"),
	preload("res://resources/creatures/gadanha.tres"),
	preload("res://resources/creatures/anjoformatres.tres"),
]

static func todos() -> Array[CreatureResource]:
	var resultado: Array[CreatureResource] = []
	for resource in CREATURE_RESOURCES:
		var criatura := resource as CreatureResource
		if criatura != null:
			resultado.append(criatura)
	return resultado
