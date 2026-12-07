extends PanelContainer
class_name TrainingPanel

signal confirmado(slot: SlotMobilia, atributo: String)
signal cancelado

const COR_PAINEL := Color("#110b28")
const COR_BORDA := Color("#9a7ba9")
const COR_BOTAO := Color("#3c2c43")
const COR_BOTAO_HOVER := Color("#5f446b")
const COR_DESTAQUE := Color("#ffc944")
const COR_TEXTO := Color("#fddfb6")

var _texto: Label
var _btn_sim: Button
var _btn_nao: Button
var _slot: SlotMobilia
var _atributo := ""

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
	add_theme_stylebox_override("panel", _estilo(Color(COR_PAINEL, 0.96), COR_BORDA, 8, 2, 10))

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	add_child(vbox)

	_texto = Label.new()
	_texto.custom_minimum_size = Vector2(190, 0)
	_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texto.add_theme_color_override("font_color", COR_TEXTO)
	vbox.add_child(_texto)

	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 6)
	vbox.add_child(linha)

	_btn_sim = _criar_botao("Sim")
	_btn_sim.pressed.connect(_ao_confirmar)
	linha.add_child(_btn_sim)
	_btn_nao = _criar_botao("Nao")
	_btn_nao.pressed.connect(_ao_cancelar)
	linha.add_child(_btn_nao)

func _criar_botao(txt: String) -> Button:
	var b := Button.new()
	b.text = GameState.texto_sem_acentos(txt)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_color_override("font_color", COR_TEXTO)
	b.add_theme_stylebox_override("normal", _estilo(COR_BOTAO, COR_BORDA, 5, 1, 6))
	b.add_theme_stylebox_override("hover", _estilo(COR_BOTAO_HOVER, COR_DESTAQUE, 5, 2, 6))
	b.add_theme_stylebox_override("pressed", _estilo(COR_PAINEL, COR_DESTAQUE, 5, 2, 6))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return b

func abrir(slot: SlotMobilia, nome_criatura: String, atributo: String, area_tela: Rect2) -> void:
	_slot = slot
	_atributo = atributo
	_texto.text = GameState.texto_sem_acentos("Voce deseja colocar %s para treinar %s?" % [nome_criatura, atributo.to_lower()])
	_btn_sim.text = "SIM"
	_btn_sim.visible = true
	_btn_nao.text = "NAO"
	visible = true
	reset_size()

	var tam := get_combined_minimum_size()
	var tela := get_viewport_rect().size
	var x := area_tela.end.x + 8.0
	if x + tam.x > tela.x:
		x = area_tela.position.x - tam.x - 8.0
	var y := clampf(area_tela.position.y, 0.0, maxf(tela.y - tam.y, 0.0))
	position = Vector2(x, y)

func mostrar_treinando(nome_criatura: String, atributo: String) -> void:
	_texto.text = GameState.texto_sem_acentos("%s esta treinando %s..." % [nome_criatura, atributo.to_lower()])
	_btn_sim.visible = false
	_btn_nao.text = "PARAR"
	reset_size()

func fechar() -> void:
	visible = false
	_slot = null

func _ao_confirmar() -> void:
	confirmado.emit(_slot, _atributo)

func _ao_cancelar() -> void:
	fechar()
	cancelado.emit()

func mostrar_resultado(texto: String, dias: int) -> void:
	_texto.text = GameState.texto_sem_acentos(texto)
	if dias > 0:
		_btn_sim.text = "TREINAR DE NOVO"
		_btn_sim.visible = true
		_btn_nao.text = "SAIR"
	else:
		_btn_sim.visible = false
		_btn_nao.text = "CONTINUAR"
	reset_size()
