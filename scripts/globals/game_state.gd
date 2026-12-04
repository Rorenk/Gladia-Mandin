extends Node2D

var dias_restantes: int = 5
var creature_escolhida: CreatureResource = null
var treinamento: bool = false
var mapa_escolhido: String = ""
var inventario: Array[mobiliaRS] = []
var inventario_itens: Array[CardResource] = []
var mobilias_colocadas: Dictionary = {}	
var dinheiro: int = 100
var ciclo: Dictionary = {}
var ultimo_adversario: String = ""
func adicionar_item(card: CardResource) -> void:
	inventario_itens.append(card)

const PASTA_MOBILIAS := "res://resources/furnitune/"

func mobilia_da_carta(card: CardResource) -> mobiliaRS:
	if card == null:
		return null
	var nome_carta := card.card_name.strip_edges().to_lower()
	if nome_carta == "":
		return null
	for arquivo in DirAccess.get_files_at(PASTA_MOBILIAS):
		if not arquivo.ends_with(".tres"):
			continue
		var m := load(PASTA_MOBILIAS + arquivo) as mobiliaRS
		if m != null and m.nome.strip_edges().to_lower() == nome_carta:
			return m
	return null

func adicionar_mobilia(card: CardResource) -> bool:
	var m := mobilia_da_carta(card)
	if m == null:
		push_error("Nenhum mobiliaRS encontrado para a carta '%s'." % (card.card_name if card else "null"))
		return false
	inventario.append(m)
	return true

# ===================== MANDINHOS =====================
const MAX_MANDINHOS := 2
const PASTA_MANDINHOS := "res://resources/creatures/"
const TROCAS_ACENTOS := {
	"ç": "c", "á": "a", "à": "a", "ã": "a", "â": "a", "é": "e", "ê": "e",
	"í": "i", "ó": "o", "õ": "o", "ô": "o", "ú": "u",
}

# Até MAX_MANDINHOS mandinhos possuídos. itens_equipados usa o mesmo índice:
# itens_equipados[i] é o item do mandinho mandinhos[i] (ou null).
var mandinhos: Array[CreatureResource] = []
var itens_equipados: Array[CardResource] = [null, null]

func mandinhos_cheio() -> bool:
	return mandinhos.size() >= MAX_MANDINHOS

## Começa uma nova run com este mandinho como único possuído.
func definir_mandinho_inicial(dados: CreatureResource) -> void:
	for i in itens_equipados.size():
		desequipar_item(i)   # itens de uma run anterior voltam ao inventário
	creature_escolhida = dados
	mandinhos.clear()
	mandinhos.append(dados)

func _normalizar_nome(texto: String) -> String:
	var t := texto.strip_edges().to_lower()
	for k in TROCAS_ACENTOS:
		t = t.replace(k, TROCAS_ACENTOS[k])
	return t

## Converte uma carta de mandinho em uma CÓPIA do CreatureResource correspondente
## (cada mandinho possuído treina e evolui de forma independente).
## Procura primeiro pelo nome do arquivo ("MIÇANGA" -> Micanga.tres) e depois
## pelo creature_name dentro do resource. Retorna null se nada combinar.
func mandinho_da_carta(card: CardResource) -> CreatureResource:
	if card == null:
		return null
	var nome := _normalizar_nome(card.card_name)
	if nome == "":
		return null
	var arquivos := DirAccess.get_files_at(PASTA_MANDINHOS)
	for arquivo in arquivos:
		if arquivo.ends_with(".tres") and _normalizar_nome(arquivo.get_basename()) == nome:
			var c := load(PASTA_MANDINHOS + arquivo) as CreatureResource
			if c != null:
				return c.duplicate(true) as CreatureResource
	for arquivo in arquivos:
		if not arquivo.ends_with(".tres"):
			continue
		var c := load(PASTA_MANDINHOS + arquivo) as CreatureResource
		if c != null and _normalizar_nome(c.creature_name) == nome:
			return c.duplicate(true) as CreatureResource
	return null

## Adiciona o mandinho da carta. Se já houver MAX_MANDINHOS, é preciso informar
## indice_substituir: esse mandinho é descartado e o novo ocupa o lugar dele
## (o item equipado nele volta ao inventário).
## Retorna false, sem alterar nada, se não puder adicionar.
func adicionar_mandinho(card: CardResource, indice_substituir: int = -1) -> bool:
	var m := mandinho_da_carta(card)
	if m == null:
		push_error("Nenhum CreatureResource encontrado para a carta '%s'." % (card.card_name if card else "null"))
		return false
	if not mandinhos_cheio():
		mandinhos.append(m)
		return true
	if indice_substituir < 0 or indice_substituir >= mandinhos.size():
		return false
	var antigo := mandinhos[indice_substituir]
	desequipar_item(indice_substituir)
	mandinhos[indice_substituir] = m
	if creature_escolhida == antigo:
		creature_escolhida = m
	return true

## Move um item do inventário de itens para o mandinho do índice dado
## (1 item por mandinho; o item que estava lá volta ao inventário).
func equipar_item(indice: int, item: CardResource) -> bool:
	if indice < 0 or indice >= mandinhos.size() or item == null:
		return false
	if not (item in inventario_itens):
		return false
	desequipar_item(indice)
	inventario_itens.erase(item)
	itens_equipados[indice] = item
	return true

func desequipar_item(indice: int) -> void:
	if indice < 0 or indice >= itens_equipados.size():
		return
	var atual := itens_equipados[indice]
	if atual != null:
		inventario_itens.append(atual)
		itens_equipados[indice] = null
# =====================================================

const QUALIDADES := [
	{"nome": "ruim", "bonus": 0.10},
	{"nome": "bom", "bonus": 0.20},
	{"nome": "excelente", "bonus": 0.25},
]

const STAT_POR_ATRIBUTO := {
	"Força": "creature_attack",
	"Vida": "creature_max_hp",
	"Velocidade": "creature_speed",
}

func _ready() -> void:
	pass

func adicionar_dinheiro(recompensa_dinheiro: int):
	dinheiro += recompensa_dinheiro

func _sortear_qualidade(m: mobiliaRS) -> Dictionary:
	var pesos := [m.chance_ruim, m.chance_bom, m.chance_excelente]
	var total := 0
	for p in pesos:
		total += p
	if total <= 0:
		return QUALIDADES[0]

	var r := randi_range(1, total)
	var acumulado := 0
	for i in QUALIDADES.size():
		acumulado += pesos[i]
		if r <= acumulado:
			return QUALIDADES[i]
	return QUALIDADES[0]

## dados: mandinho que vai treinar (se omitido, o creature_escolhida).
func treinar(atributo: String, mobilia: mobiliaRS, criatura_em_cena: Resource = null, dados: CreatureResource = null) -> Dictionary:
	var prop: String = STAT_POR_ATRIBUTO.get(atributo, "")
	var treinado: CreatureResource = dados if dados != null else creature_escolhida
	if dias_restantes <= 0 or prop == "" or treinado == null or mobilia == null:
		return {}
	var atual = treinado.get(prop)
	if atual == null:
		push_warning("CreatureResource não tem a variável '%s'" % prop)
		return {}

	var q := _sortear_qualidade(mobilia)
	var novo
	if atual is int:
		novo = atual + maxi(roundi(atual * q["bonus"]), 1)
	else:
		novo = atual * (1.0 + q["bonus"])

	treinado.set(prop, novo)
	if criatura_em_cena != null:
		criatura_em_cena.set(prop, novo)
	# Com mais de um mandinho, o resumo separa os ganhos de cada um.
	var chave := atributo
	var indice := mandinhos.find(treinado)
	if mandinhos.size() > 1 and indice >= 0:
		var nome: String = treinado.creature_name
		if mandinhos[0].creature_name == mandinhos[1].creature_name:
			nome += " %d" % (indice + 1)
		chave = "%s · %s" % [nome, atributo]
	var reg: Dictionary = ciclo.get(chave, {"antes": atual, "depois": atual, "treinos": 0})
	reg["depois"] = novo
	reg["treinos"] += 1
	ciclo[chave] = reg
	dias_restantes -= 1	
	return {"qualidade": q["nome"], "bonus": q["bonus"], "antes": atual, "depois": novo}

func novo_ciclo() -> void:
	dias_restantes = 5
	ciclo.clear()

## Zera tudo o que é progressão da partida (volta ao estado de um jogo novo).
func resetar() -> void:
	dias_restantes = 5
	dinheiro = 100
	ciclo.clear()
	ultimo_adversario = ""

	creature_escolhida = null
	mandinhos.clear()
	itens_equipados.clear()
	itens_equipados.resize(MAX_MANDINHOS)   # volta a ter os espaços vazios (null)

	inventario.clear()
	inventario_itens.clear()
	mobilias_colocadas.clear()

	treinamento = false
	mapa_escolhido = ""
