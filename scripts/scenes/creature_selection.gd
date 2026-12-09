extends Node2D

const CREATURE_CATALOG = preload("res://scripts/globals/creature_catalog.gd")
const FONTE_SELECAO: Font = preload("res://assets/sprites/effects/fonteff.png")

var creature_sorteada: Array[CreatureResource] = []
var creature_form_sort = 1
var radar_chart: CreatureRadarChart
var _camada_tutorial: CanvasLayer
var _pagina_tutorial: int = 0
var _avanco_tutorial_em_andamento := false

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
	if GameState.tutorial_pendente:
		_iniciar_tutorial_mandinhos()

func _iniciar_tutorial_mandinhos() -> void:
	for criatura in [$CreatureUm, $CreatureDois, $CreatureTres]:
		criatura.definir_selecao_ativa(false)
	if radar_chart != null:
		radar_chart.hide()
	_camada_tutorial = CanvasLayer.new()
	_camada_tutorial.layer = 20
	add_child(_camada_tutorial)
	_pagina_tutorial = 0
	_mostrar_pagina_tutorial()

func _mostrar_pagina_tutorial() -> void:
	for filho in _camada_tutorial.get_children():
		filho.queue_free()
	var escurecer := ColorRect.new()
	escurecer.color = Color(0.0, 0.0, 0.0, 0.16)
	escurecer.mouse_filter = Control.MOUSE_FILTER_STOP
	escurecer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_camada_tutorial.add_child(escurecer)

	var titulo := ""
	if _pagina_tutorial == 0:
		titulo = "CONHECA OS MANDINHOS"
	elif _pagina_tutorial == 1:
		titulo = "ATRIBUTOS DOS MANDINHOS"
	else:
		titulo = "SUA MISSAO"

	var caixa := PanelContainer.new()
	caixa.anchor_left = 0.025
	caixa.anchor_top = 0.70
	caixa.anchor_right = 0.975
	caixa.anchor_bottom = 0.975
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color("#110b28")
	estilo.border_color = Color("#9a7ba9")
	estilo.set_border_width_all(3)
	estilo.set_corner_radius_all(8)
	estilo.content_margin_left = 8.0
	estilo.content_margin_top = 5.0
	estilo.content_margin_right = 8.0
	estilo.content_margin_bottom = 5.0
	caixa.add_theme_stylebox_override("panel", estilo)
	_camada_tutorial.add_child(caixa)

	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 2)
	caixa.add_child(coluna)
	var cabecalho := HBoxContainer.new()
	cabecalho.add_theme_constant_override("separation", 6)
	coluna.add_child(cabecalho)
	var label_titulo := Label.new()
	label_titulo.text = GameState.texto_sem_acentos(titulo)
	label_titulo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label_titulo.add_theme_font_override("font", FONTE_SELECAO)
	label_titulo.add_theme_font_size_override("font_size", 8)
	label_titulo.add_theme_color_override("font_color", Color("#ffc944"))
	label_titulo.custom_minimum_size.y = 12.0
	cabecalho.add_child(label_titulo)
	var continuar := Button.new()
	continuar.text = GameState.texto_sem_acentos("CONCLUIR" if _pagina_tutorial == 2 else "CONTINUAR")
	continuar.custom_minimum_size = Vector2(88.0, 22.0)
	continuar.add_theme_font_override("font", FONTE_SELECAO)
	continuar.add_theme_font_size_override("font_size", 7)
	continuar.add_theme_color_override("font_color", Color("#fddfb6"))
	continuar.add_theme_stylebox_override("normal", _estilo_botao_tutorial(Color("#3c2c43"), Color("#9a7ba9")))
	continuar.add_theme_stylebox_override("hover", _estilo_botao_tutorial(Color("#5f446b"), Color("#ffc944")))
	continuar.pressed.connect(_avancar_tutorial)
	cabecalho.add_child(continuar)
	var separador := ColorRect.new()
	separador.color = Color("#6b5277")
	separador.custom_minimum_size.y = 1.0
	coluna.add_child(separador)

	var conteudo := VBoxContainer.new()
	conteudo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	conteudo.add_theme_constant_override("separation", 1)
	coluna.add_child(conteudo)
	if _pagina_tutorial == 0:
		_adicionar_texto_dialogo(conteudo, "OLA, JOGADOR! SEJA BEM-VINDO!\nANTES DE COMECARMOS, CONHECA OS MANDINHOS. ELES SAO SUAS CRIATURAS E COMPANHEIROS DE BATALHA. CADA UM POSSUI ATRIBUTOS E HABILIDADES PROPRIOS. TREINE-OS PARA FICAREM CADA VEZ MAIS FORTES!", 10)
	elif _pagina_tutorial == 1:
		_criar_linhas_atributos_tutorial(conteudo)
	else:
		_adicionar_texto_dialogo(conteudo, "AGORA QUE CONHECE SEUS MANDINHOS, CUIDE DELES! SUA MISSAO E TREINA-LOS, EVOLUI-LOS E DESENVOLVER SEUS ATRIBUTOS. QUANTO MAIS FORTES FICAREM, MAIORES SERAO AS CHANCES DE VENCER AS BATALHAS!", 10)
func _criar_linhas_atributos_tutorial(destino: VBoxContainer) -> void:
	var atributos: Array[Array] = [
		["ATTACK", "AUMENTA O DANO CAUSADO PELAS HABILIDADES."],
		["DEFENSE", "DIMINUI O DANO RECEBIDO EM BATALHA."],
		["HP", "AUMENTA A VIDA MAXIMA E A RESISTENCIA A DANO."],
		["SPEED", "AJUDA A AVANCAR E RECUAR DURANTE OS ATAQUES."],
		["LUCK", "AUMENTA A CHANCE DE CRITICO E O KNOCKBACK."]
	]
	for atributo in atributos:
		var linha := HBoxContainer.new()
		linha.add_theme_constant_override("separation", 6)
		destino.add_child(linha)
		var nome := Label.new()
		nome.text = GameState.texto_sem_acentos(str(atributo[0]))
		nome.custom_minimum_size.x = 68.0
		nome.add_theme_font_override("font", FONTE_SELECAO)
		nome.add_theme_font_size_override("font_size", 7)
		nome.add_theme_color_override("font_color", Color("#ffc944"))
		linha.add_child(nome)
		var descricao := Label.new()
		descricao.text = GameState.texto_sem_acentos(str(atributo[1]))
		descricao.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		descricao.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		descricao.add_theme_font_override("font", FONTE_SELECAO)
		descricao.add_theme_font_size_override("font_size", 7)
		descricao.add_theme_color_override("font_color", Color("#fddfb6"))
		linha.add_child(descricao)

func _adicionar_texto_dialogo(destino: VBoxContainer, texto: String, tamanho: int) -> void:
	var mensagem := Label.new()
	mensagem.text = GameState.texto_sem_acentos(texto)
	mensagem.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mensagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mensagem.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mensagem.add_theme_font_override("font", FONTE_SELECAO)
	mensagem.add_theme_font_size_override("font_size", roundi(tamanho * 0.85))
	mensagem.add_theme_color_override("font_color", Color("#fddfb6"))
	destino.add_child(mensagem)

func _estilo_botao_tutorial(fundo: Color, borda: Color) -> StyleBoxFlat:
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = fundo
	estilo.border_color = borda
	estilo.set_border_width_all(2)
	estilo.set_corner_radius_all(5)
	return estilo

func _avancar_tutorial() -> void:
	if _avanco_tutorial_em_andamento:
		return
	_avanco_tutorial_em_andamento = true
	if _pagina_tutorial < 2:
		_pagina_tutorial += 1
		_mostrar_pagina_tutorial()
		_avanco_tutorial_em_andamento = false
		return
	GameState.tutorial_pendente = false
	GameState.tutorial_jornada_ativa = true
	GameState.tutorial_casa_pendente = true
	_camada_tutorial.queue_free()
	for criatura in [$CreatureUm, $CreatureDois, $CreatureTres]:
		criatura.definir_selecao_ativa(true)

func _criar_radar_chart() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	radar_chart = CreatureRadarChart.new()
	radar_chart.compact = true
	layer.add_child(radar_chart)
	radar_chart.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	radar_chart.offset_left = -148.0
	radar_chart.offset_top = 8.0
	radar_chart.offset_right = -8.0
	radar_chart.offset_bottom = 148.0
	radar_chart.hide()

func _ao_pairar_criatura(dados: CreatureResource) -> void:
	radar_chart.set_creature(dados)
	radar_chart.show()

func _ao_sair_criatura(_dados: CreatureResource) -> void:
	radar_chart.hide()

func _pegar_lista_de_creatures() -> Array[CreatureResource]:
	var creatures: Array[CreatureResource] = []
	for creature in CREATURE_CATALOG.todos():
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
