extends Control
class_name ConfirmacaoBatalhaPanel

signal confirmado

const COR_PAINEL := Color("#110b28")
const COR_BORDA := Color("#9a7ba9")
const COR_BOTAO := Color("#3c2c43")
const COR_BOTAO_HOVER := Color("#5f446b")
const COR_DESTAQUE := Color("#ffc944")
const COR_TEXTO := Color("#fddfb6")

func _ready() -> void:
	visible = false
	# Cobre a tela toda para bloquear cliques no quarto enquanto a pergunta está aberta.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var centro := CenterContainer.new()
	add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var painel := PanelContainer.new()
	painel.add_theme_stylebox_override("panel", estilo(Color(COR_PAINEL, 0.96), COR_BORDA, 8, 2, 10))
	centro.add_child(painel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	painel.add_child(vbox)

	var pergunta := _criar_texto("Voce tem certeza que quer batalhar agora?", COR_DESTAQUE, 18)
	vbox.add_child(pergunta)

	# Linha em branco entre a pergunta e o aviso.
	var espaco := Control.new()
	espaco.custom_minimum_size = Vector2(0, 6)
	vbox.add_child(espaco)

	var aviso := _criar_texto("Caso haja dias restantes antes da batalha, voce nao treinara os mandinhos antes da proxima luta!", Color(COR_TEXTO, 0.65), 11)
	vbox.add_child(aviso)

	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 6)
	vbox.add_child(linha)

	var btn_sim := criar_botao("Sim")
	btn_sim.pressed.connect(_ao_confirmar)
	linha.add_child(btn_sim)
	var btn_nao := criar_botao("Nao")
	btn_nao.pressed.connect(fechar)
	linha.add_child(btn_nao)

func _criar_texto(txt: String, cor: Color, tamanho_fonte: int) -> Label:
	var l := Label.new()
	l.text = GameState.texto_sem_acentos(txt)
	l.custom_minimum_size = Vector2(260, 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", cor)
	l.add_theme_font_size_override("font_size", roundi(tamanho_fonte * 0.85))
	return l

static func estilo(cor: Color, borda: Color, raio: int, esp: int, margem: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = cor
	s.border_color = borda
	s.set_corner_radius_all(raio)
	s.set_border_width_all(esp)
	if margem > 0:
		s.set_content_margin_all(margem)
	return s

# Mesmo visual dos botões do painel de treino.
static func criar_botao(txt: String) -> Button:
	var b := Button.new()
	b.text = GameState.texto_sem_acentos(txt)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aplicar_estilo_botao(b)
	return b

static func aplicar_estilo_botao(b: Button, tamanho_fonte: int = -1) -> void:
	b.flat = false
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if tamanho_fonte > 0:
		b.add_theme_font_size_override("font_size", roundi(tamanho_fonte * 0.85))
	b.add_theme_color_override("font_color", COR_TEXTO)
	b.add_theme_color_override("font_hover_color", COR_TEXTO)
	b.add_theme_color_override("font_pressed_color", COR_TEXTO)
	b.add_theme_color_override("font_disabled_color", Color(COR_BORDA, 0.62))
	b.add_theme_stylebox_override("normal", estilo(COR_BOTAO, COR_BORDA, 5, 1, 6))
	b.add_theme_stylebox_override("hover", estilo(COR_BOTAO_HOVER, COR_DESTAQUE, 5, 2, 6))
	b.add_theme_stylebox_override("pressed", estilo(COR_PAINEL, COR_DESTAQUE, 5, 2, 6))
	b.add_theme_stylebox_override("disabled", estilo(Color("#272130"), Color("#5f446b"), 5, 1, 6))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

static func aplicar_estilo_botao_cartao(b: Button) -> void:
	# O botao ocupa toda a carta; os estados de interacao usam o mesmo roxo e
	# dourado do jogo sem cobrir a arte e as informacoes da carta.
	b.flat = true
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("hover", estilo(Color("#5f446b", 0.22), Color("#ffc944", 0.70), 5, 2))
	b.add_theme_stylebox_override("pressed", estilo(Color("#110b28", 0.32), Color("#ffc944"), 5, 2))
	b.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

func abrir() -> void:
	visible = true

func fechar() -> void:
	visible = false

func _ao_confirmar() -> void:
	fechar()
	confirmado.emit()
