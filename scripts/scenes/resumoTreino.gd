extends ColorRect
class_name ResumoTreinoPanel

signal continuar

const COR_FUNDO := Color("#110b28")
const COR_PAINEL := Color("#211a30")
const COR_CARTAO := Color("#2b233b")
const COR_BORDA := Color("#9a7ba9")
const COR_DESTAQUE := Color("#ffc944")
const COR_TEXTO := Color("#fddfb6")
const FONTE := preload("res://assets/sprites/effects/fonteff.png")

var _grade: VBoxContainer

func _estilo(cor: Color, borda: Color, raio: int, esp: int, margem: int = 0) -> StyleBoxFlat:
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = cor
	estilo.border_color = borda
	estilo.set_corner_radius_all(raio)
	estilo.set_border_width_all(esp)
	if margem > 0:
		estilo.set_content_margin_all(margem)
	return estilo

func _criar_label(texto: String, tamanho: int, cor: Color) -> Label:
	var label := Label.new()
	label.text = texto
	label.add_theme_font_override("font", FONTE)
	label.add_theme_font_size_override("font_size", tamanho)
	label.add_theme_color_override("font_color", cor)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _indicador_atributo(chave: String) -> Dictionary:
	var partes := chave.split("·")
	var atributo := str(partes[partes.size() - 1]).strip_edges().to_upper()
	match atributo:
		"COOLDOWN":
			return {"sigla": "CD", "cor": Color("#b99be7")}
		"FORÇA", "FORCA":
			return {"sigla": "FOR", "cor": Color("#ed9870")}
		"DEFESA":
			return {"sigla": "DEF", "cor": Color("#83b5e1")}
		"VIDA":
			return {"sigla": "HP", "cor": Color("#e77d79")}
		"SORTE":
			return {"sigla": "SOR", "cor": Color("#f0bd63")}
		"VELOCIDADE":
			return {"sigla": "VEL", "cor": Color("#70c9b5")}
	return {"sigla": "TRE", "cor": COR_BORDA}

func _ready() -> void:
	visible = false
	color = Color(COR_FUNDO, 0.88)
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centro)

	var painel := PanelContainer.new()
	painel.custom_minimum_size = Vector2(520.0, 318.0)
	var estilo_painel := _estilo(COR_PAINEL, COR_DESTAQUE, 8, 2, 14)
	estilo_painel.shadow_color = Color(0, 0, 0, 0.5)
	estilo_painel.shadow_size = 10
	painel.add_theme_stylebox_override("panel", estilo_painel)
	centro.add_child(painel)

	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 8)
	painel.add_child(coluna)

	var cabecalho := VBoxContainer.new()
	cabecalho.add_theme_constant_override("separation", 2)
	coluna.add_child(cabecalho)
	var sobrancelha := _criar_label("CICLO CONCLUIDO  /  5 DIAS", 9, COR_BORDA)
	sobrancelha.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cabecalho.add_child(sobrancelha)
	var titulo := _criar_label("RESUMO DO TREINO", 17, COR_DESTAQUE)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cabecalho.add_child(titulo)
	coluna.add_child(HSeparator.new())

	var rolagem := ScrollContainer.new()
	rolagem.custom_minimum_size = Vector2(0, 190)
	rolagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	coluna.add_child(rolagem)
	_grade = VBoxContainer.new()
	_grade.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grade.add_theme_constant_override("separation", 5)
	rolagem.add_child(_grade)

	var botao := Button.new()
	botao.text = "IR PARA A BATALHA"
	botao.custom_minimum_size = Vector2(0, 38)
	botao.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	botao.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	botao.add_theme_font_override("font", FONTE)
	botao.add_theme_font_size_override("font_size", 11)
	botao.add_theme_color_override("font_color", COR_TEXTO)
	botao.add_theme_stylebox_override("normal", _estilo(Color("#3c2c43"), COR_BORDA, 4, 1, 8))
	botao.add_theme_stylebox_override("hover", _estilo(Color("#5f446b"), COR_DESTAQUE, 4, 2, 8))
	botao.add_theme_stylebox_override("pressed", _estilo(COR_FUNDO, COR_DESTAQUE, 4, 2, 8))
	botao.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	botao.pressed.connect(func(): continuar.emit())
	coluna.add_child(botao)

func mostrar(itens: Array) -> void:
	for filho in _grade.get_children():
		_grade.remove_child(filho)
		filho.queue_free()

	if itens.is_empty():
		var vazio := _criar_label("NENHUM TREINO REALIZADO.", 10, COR_TEXTO)
		vazio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_grade.add_child(vazio)
	for item in itens:
		var cartao := PanelContainer.new()
		cartao.custom_minimum_size = Vector2(0, 30)
		cartao.add_theme_stylebox_override("panel", _estilo(COR_CARTAO, Color("#514262"), 4, 1, 6))
		_grade.add_child(cartao)

		var linha := HBoxContainer.new()
		linha.add_theme_constant_override("separation", 8)
		cartao.add_child(linha)
		var indicador_dados := _indicador_atributo(str(item[0]))
		var cor_indicador: Color = indicador_dados["cor"]
		var indicador := PanelContainer.new()
		indicador.custom_minimum_size = Vector2(34, 19)
		indicador.add_theme_stylebox_override("panel", _estilo(cor_indicador.darkened(0.72), cor_indicador, 3, 1, 2))
		linha.add_child(indicador)
		var sigla := _criar_label(str(indicador_dados["sigla"]), 7, cor_indicador)
		sigla.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sigla.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		indicador.add_child(sigla)
		var partes_nome := str(item[0]).split("·")
		var nome_mandinho := str(partes_nome[0]).strip_edges()
		var nome := _criar_label(GameState.texto_sem_acentos(nome_mandinho).to_upper(), 9, COR_TEXTO)
		nome.custom_minimum_size = Vector2(112, 0)
		linha.add_child(nome)
		var valor := _criar_label(GameState.texto_sem_acentos(str(item[1])), 9, COR_DESTAQUE)
		valor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		valor.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		valor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		linha.add_child(valor)

	visible = true
