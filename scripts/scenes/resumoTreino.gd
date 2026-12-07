extends ColorRect
class_name ResumoTreinoPanel

signal continuar

const COR_PAINEL := Color("#110b28")
const COR_BORDA := Color("#9a7ba9")
const COR_BOTAO := Color("#3c2c43")
const COR_BOTAO_HOVER := Color("#5f446b")
const COR_DESTAQUE := Color("#ffc944")
const COR_TEXTO := Color("#fddfb6")

var _grade: GridContainer

func _estilo(cor: Color, borda: Color, raio: int, esp: int, margem: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = cor
	s.border_color = borda
	s.set_corner_radius_all(raio)
	s.set_border_width_all(esp)
	if margem > 0:
		s.set_content_margin_all(margem)
	return s

func _ready() -> void:
	visible = false
	color = Color(0, 0, 0, 0.65)
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var centro := CenterContainer.new()
	add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var painel := PanelContainer.new()
	painel.add_theme_stylebox_override("panel", _estilo(Color(COR_PAINEL, 0.98), COR_BORDA, 10, 2, 16))
	centro.add_child(painel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	painel.add_child(vbox)

	var titulo := Label.new()
	titulo.text = "RESUMO DO TREINO"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.add_theme_color_override("font_color", COR_DESTAQUE)
	vbox.add_child(titulo)

	vbox.add_child(HSeparator.new())

	_grade = GridContainer.new()
	_grade.columns = 2
	_grade.add_theme_constant_override("h_separation", 24)
	_grade.add_theme_constant_override("v_separation", 6)
	vbox.add_child(_grade)

	var botao := Button.new()
	botao.text = "IR PARA A BATALHA"
	botao.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	botao.add_theme_color_override("font_color", COR_TEXTO)
	botao.add_theme_stylebox_override("normal", _estilo(COR_BOTAO, COR_BORDA, 5, 1, 8))
	botao.add_theme_stylebox_override("hover", _estilo(COR_BOTAO_HOVER, COR_DESTAQUE, 5, 2, 8))
	botao.add_theme_stylebox_override("pressed", _estilo(COR_PAINEL, COR_DESTAQUE, 5, 2, 8))
	botao.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	botao.pressed.connect(func(): continuar.emit())
	vbox.add_child(botao)

func mostrar(itens: Array) -> void:
	for f in _grade.get_children():
		_grade.remove_child(f)
		f.queue_free()

	if itens.is_empty():
		var vazio := Label.new()
		vazio.text = "NENHUM TREINO REALIZADO."
		vazio.add_theme_color_override("font_color", COR_TEXTO)
		_grade.add_child(vazio)
	for item in itens:
		var nome := Label.new()
		nome.text = GameState.texto_sem_acentos(str(item[0]))
		nome.add_theme_color_override("font_color", COR_TEXTO)
		_grade.add_child(nome)
		var valor := Label.new()
		valor.text = GameState.texto_sem_acentos(str(item[1]))
		valor.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		valor.add_theme_color_override("font_color", COR_DESTAQUE)
		_grade.add_child(valor)

	visible = true
