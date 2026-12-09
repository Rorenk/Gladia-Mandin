extends Node

const SHOP_RESOURCE_CATALOG = preload("res://scripts/globals/shop_resource_catalog.gd")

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


## true se comprar esta carta exige descartar um mandinho antes
## (é um mandinho e o jogador já tem o máximo).
func exige_descarte(card: CardResource) -> bool:
	return card != null and card.card_type == "mandinho" and GameState.mandinhos_cheio()


## Tenta comprar a carta. Retorna true se a compra foi feita.
## indice_descarte: mandinho a descartar quando exige_descarte(card) for true.
func comprar(card: CardResource, indice_descarte: int = -1) -> bool:
	if card == null or foi_comprada(card) or GameState.dinheiro < card.card_price:
		return false
	# Mobília e mandinho: converte/entrega antes de cobrar, para não gastar
	# dinheiro se a carta não tiver recurso correspondente ou faltar escolher o descarte.
	if card.card_type == "mobilia" and not GameState.adicionar_mobilia(card):
		return false
	if card.card_type == "mandinho" and not GameState.adicionar_mandinho(card, indice_descarte):
		return false
	GameState.dinheiro -= card.card_price
	GameState.salvar_estado()
	cartas_compradas.append(card)
	if card.card_type == "item":
		GameState.adicionar_item(card)
	elif card.card_type == "mobilia" and GameState.tutorial_jornada_ativa and not GameState.tutorial_colocacao_movel_pendente:
		var mobilia_comprada := GameState.mobilia_da_carta(card)
		if mobilia_comprada != null:
			GameState.tutorial_primeiro_movel = mobilia_comprada
			GameState.tutorial_colocacao_movel_pendente = true
	return true


func _pegar_lista_de_cartas_mandinhos() -> Array[CardResource]:
	var cards: Array[CardResource] = []
	for card in SHOP_RESOURCE_CATALOG.cartas_mandinhos():
		if card.card_rarity <= card_rarity_sort:
			cards.append(card)
	return cards


func _pegar_lista_de_cartas_mobilias() -> Array[CardResource]:
	var cards: Array[CardResource] = []
	for card in SHOP_RESOURCE_CATALOG.cartas_mobilias():
		if card.card_rarity == card_rarity_sort:
			cards.append(card)
	return cards


func _pegar_lista_de_cartas_itens() -> Array[CardResource]:
	var cards: Array[CardResource] = []
	for card in SHOP_RESOURCE_CATALOG.cartas_itens():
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
