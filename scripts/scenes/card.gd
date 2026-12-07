class_name Card
extends Node2D

@export var card_stats: CardResource

func _card_init(card_stats: CardResource = null) -> void:
	self.card_stats = card_stats

var card_frame: TextureRect = TextureRect.new()
var card_art: TextureRect = TextureRect.new()	
var card_vendido: TextureRect = TextureRect.new()

var card_title: Label = Label.new()
var card_description: RichTextLabel = RichTextLabel.new()
var card_price: Label = Label.new()

var card_button: Button = Button.new()

func create_visuals() -> void:
	card_frame.texture = card_stats.card_frame
	card_art.texture = card_stats.card_art
	
	add_child(card_frame)
	add_child(card_art)
	
	card_frame.size = Vector2(288, 148)
	
	card_art.position = Vector2(16, 17)
	card_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	card_art.custom_minimum_size = Vector2(32, 32)
	card_art.size = Vector2(32, 32)
	card_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	
	card_title.text = GameState.texto_sem_acentos(card_stats.card_name)
	card_description.text = GameState.texto_sem_acentos(card_stats.card_description)
	
	add_child(card_title)
	add_child(card_description)
	
	card_title.position = Vector2(54, 13)
	card_title.size = Vector2(32, 32)
	
	card_description.position = Vector2(20, 57)
	card_description.size = Vector2(128, 128)
	card_description.offset_bottom = 136
	card_description.offset_right = 278
	
	card_price.text = "DINHEIRO: " + str(card_stats.card_price)
	
	add_child(card_price)
	
	card_price.position = Vector2(54, 35)
	card_price.size = Vector2(32, 32)
	
	add_child(card_button)
	
	card_button.size = Vector2(288, 140)
	card_button.flat = true
	card_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	
	if LojaGlobal.foi_comprada(card_stats):
		_marcar_vendido()
		
		
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	card_button.pressed.connect(_on_card_button_pressed)
	

var _dialogo: DescarteMandinhoUI = null

func _on_card_button_pressed() -> void:
	if LojaGlobal.foi_comprada(card_stats):
		return
	# Mandinho com o limite atingido: o jogador escolhe quem descartar (ou cancela).
	if LojaGlobal.exige_descarte(card_stats):
		if GameState.dinheiro >= card_stats.card_price:
			_abrir_dialogo_descarte()
		return
	if LojaGlobal.comprar(card_stats):
		_marcar_vendido()

func _abrir_dialogo_descarte() -> void:
	if _dialogo != null:
		return
	_dialogo = DescarteMandinhoUI.new()
	add_child(_dialogo)
	_dialogo.abrir(card_stats)
	_dialogo.escolhido.connect(_ao_escolher_descarte)
	_dialogo.cancelado.connect(_fechar_dialogo)

func _ao_escolher_descarte(indice: int) -> void:
	_fechar_dialogo()
	if LojaGlobal.comprar(card_stats, indice):
		_marcar_vendido()

func _fechar_dialogo() -> void:
	if _dialogo != null:
		_dialogo.queue_free()
		_dialogo = null


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

func _marcar_vendido() -> void:
	card_vendido.texture = preload("res://assets/sprites/card_sprites/vendido_card.png")
	card_vendido.size = card_frame.size
	if card_vendido.get_parent() == null:
		add_child(card_vendido)
	card_button.disabled = true
	
	
