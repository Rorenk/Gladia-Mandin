extends Node

## Estado global da loja: cartas sorteadas e cartas já compradas.
## Persiste entre trocas de cena (Autoload). Resetado ao fim de cada batalha.

var card_mandinhos_sorteada: Array[CardResource] = []
var card_itens_sorteada: Array[CardResource] = []
var card_mobilias_sorteada: Array[CardResource] = []
var card_rarity_sort = 1

# Cartas compradas desde o último sorteio. Como load() devolve sempre a mesma
# instância de cada .tres, o próprio CardResource serve como identificador.
var cartas_compradas: Array[CardResource] = []


func _ready() -> void:
	sortear_loja()


## Sorteia novas cartas para as três lojas e libera todas as compras.
## Chamado ao iniciar o jogo e ao fim de cada batalha.
func sortear_loja() -> void:
	card_mandinhos_sorteada = _sortear_tres_cartas(_pegar_lista_de_cartas_mandinhos())
	card_itens_sorteada = _sortear_tres_cartas(_pegar_lista_de_cartas_itens())
	card_mobilias_sorteada = _sortear_tres_cartas(_pegar_lista_de_cartas_mobilias())
	cartas_compradas.clear()


func foi_comprada(card: CardResource) -> bool:
	return card in cartas_compradas


## Tenta comprar a carta. Retorna true se a compra foi feita.
func comprar(card: CardResource) -> bool:
	if card == null or foi_comprada(card) or GameState.dinheiro < card.card_price:
		return false
	# Mobília: converte antes de cobrar, para não gastar dinheiro se não houver móvel.
	if card.card_type == "mobilia" and not GameState.adicionar_mobilia(card):
		return false
	GameState.dinheiro -= card.card_price
	cartas_compradas.append(card)
	if card.card_type == "item":
		GameState.adicionar_item(card)
	# TODO: mandinhos quando o inventário deles existir no GameState.
	return true


func _pegar_lista_de_cartas_mandinhos() -> Array[CardResource]:
	var arquivos = DirAccess.get_files_at("res://resources/cards/cards_mandinhos/")
	var cards: Array[CardResource] = []

	for arquivo in arquivos:
		if arquivo.ends_with(".tres"):
			var card: CardResource = load("res://resources/cards/cards_mandinhos/" + arquivo)
			if card.card_rarity <= card_rarity_sort:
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
