extends Node2D

var creature_sorteada: Array[CreatureResource] = []
var creature_form_sort = 1
var radar_chart: CreatureRadarChart

func _ready() -> void:
	var all_creatures = _pegar_lista_de_creatures()
	var sorteadas = _sortear_tres(all_creatures)

	for creature in sorteadas:
		creature_sorteada.append(creature)
	
	$CreatureUm._carregar_creature_data(creature_sorteada[0])
	$CreatureDois._carregar_creature_data(creature_sorteada[1])
	$CreatureTres._carregar_creature_data(creature_sorteada[2])
	_criar_radar_chart()
	for node in [$CreatureUm, $CreatureDois, $CreatureTres]:
		node.stats_hovered.connect(_ao_pairar_criatura)
		node.stats_hover_exited.connect(_ao_sair_criatura)

func _criar_radar_chart() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	radar_chart = CreatureRadarChart.new()
	radar_chart.compact = true
	layer.add_child(radar_chart)
	radar_chart.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	radar_chart.offset_left = -108.88
	radar_chart.offset_top = 8.0
	radar_chart.offset_right = -8.0
	radar_chart.offset_bottom = 108.88
	radar_chart.hide()

func _ao_pairar_criatura(dados: CreatureResource) -> void:
	radar_chart.set_creature(dados)
	radar_chart.show()

func _ao_sair_criatura(_dados: CreatureResource) -> void:
	radar_chart.hide()

func _pegar_lista_de_creatures() -> Array:
	var arquivos = DirAccess.get_files_at("res://resources/creatures/")
	var creatures: Array[CreatureResource] = []

	for arquivo in arquivos:
		if arquivo.ends_with(".tres"):
			var creature: CreatureResource = load("res://resources/creatures/" + arquivo)
			if creature.creature_form == creature_form_sort:
				creatures.append(creature)
	return creatures

func _sortear_tres(todas: Array) -> Array:
	if todas.size() < 3:
		push_error("Sprites insuficientes para sortear 3 creatures.")
		return []

	var lista = todas.duplicate()
	lista.shuffle()

	return [lista[0], lista[1], lista[2]]

func _on_button_refresh_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/creature_selection.tscn")
