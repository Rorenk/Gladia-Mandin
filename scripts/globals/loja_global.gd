extends Node2D


var card_mandinhos_sorteada: Array[CardResource] = []
var card_itens_sorteada: Array[CardResource] = []
var card_mobilias_sorteada: Array[CardResource] = []
var card_rarity_sort = 1
var dinheiro:= str(GameState.dinheiro)

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	var all_cards = _pegar_lista_de_cartas_mandinhos()
	card_mandinhos_sorteada = _sortear_tres_cartas(all_cards)
	all_cards = _pegar_lista_de_cartas_itens()
	card_itens_sorteada = _sortear_tres_cartas(all_cards)
	all_cards = _pegar_lista_de_cartas_mobilias()
	card_mobilias_sorteada = _sortear_tres_cartas(all_cards)


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
	
func _pegar_lista_de_cartas_mandinhos() -> Array[CardResource]:
	var arquivos = DirAccess.get_files_at("res://resources/cards/cards_mandinhos/")
	var cards: Array[CardResource] = []

	for arquivo in arquivos:
		if arquivo.ends_with(".tres"):
			var card: CardResource = load("res://resources/cards/cards_mandinhos/" + arquivo)
			if card.card_rarity == card_rarity_sort:
				cards.append(card)
	return cards
	
func _pegar_lista_de_cartas_mobilias() -> Array[CardResource]:
	var arquivos = DirAccess.get_files_at("res://resources/cards/cards_mobilias/")
	var cards: Array[CardResource] = []

	for arquivo in arquivos:
		if arquivo.ends_with(".tres"):
			var card: CardResource = load("res://resources/cards/cards_mobilias/" + arquivo)
			if card.card_rarity == card_rarity_sort:
				cards.append(card)
	return cards
	
func _pegar_lista_de_cartas_itens() -> Array[CardResource]:
	var arquivos = DirAccess.get_files_at("res://resources/cards/cards_itens/")
	var cards: Array[CardResource] = []

	for arquivo in arquivos:
		if arquivo.ends_with(".tres"):
			var card: CardResource = load("res://resources/cards/cards_itens/" + arquivo)
			if card.card_rarity == card_rarity_sort:
				cards.append(card)
	return cards
	

func _sortear_tres_cartas(todas: Array[CardResource]) -> Array[CardResource]:
	if todas.size() < 3:
		push_error("Sprites insuficientes para sortear 3 cards.")
		return []

	var lista = todas.duplicate()
	lista.shuffle()

	var sorteadas: Array[CardResource] = [lista[0], lista[1], lista[2]]
	return sorteadas
