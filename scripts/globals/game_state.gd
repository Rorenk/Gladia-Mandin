extends Node2D

var dias_restantes: int = 5
var creature_escolhida: CreatureResource = null
var treinamento: bool = false
var mapa_escolhido: String = ""
var inventario: Array[mobiliaRS] = []
var inventario_itens: Array[CardResource] = []
var mobilias_colocadas: Dictionary = {}	
var dinheiro: int = 100
var dia_atual: int = 0
var atividades_do_dia: Dictionary = {}
var ultimo_dia_pago: int = -1
var ciclo: Dictionary = {}
var ultimo_adversario: String = ""

const TOTAL_BATALHAS_CAMPANHA := 5
const CENA_MAPA_CAMPANHA := "res://scenes/campaign_map.tscn"
const CENA_CASA := "res://scenes/training.tscn"
const CENA_BATALHA := "res://scenes/battle.tscn"
const CENA_CONCLUSAO := "res://scenes/campaign_ending.tscn"
const ARQUIVO_SAVE := "user://gladia_save.cfg"

var campanha_ativa := false
var batalhas_concluidas := 0
var adversarios_campanha: Array[CreatureResource] = []
var destino_mapa_campanha := ""

func iniciar_campanha() -> void:
	campanha_ativa = true
	batalhas_concluidas = 0
	destino_mapa_campanha = ""
	adversarios_campanha.clear()
	if creature_escolhida == null:
		push_error("Não é possível iniciar a campanha sem uma criatura escolhida.")
		return

	var mesma_forma: Array[CreatureResource] = []
	var outras_formas: Array[CreatureResource] = []
	for arquivo in DirAccess.get_files_at(PASTA_MANDINHOS):
		if not arquivo.ends_with(".tres"):
			continue
		var adversario := load(PASTA_MANDINHOS + arquivo) as CreatureResource
		if adversario == null or adversario.creature_name == creature_escolhida.creature_name:
			continue
		if adversario.creature_form == creature_escolhida.creature_form:
			mesma_forma.append(adversario)
		else:
			outras_formas.append(adversario)
	mesma_forma.shuffle()
	outras_formas.shuffle()
	adversarios_campanha.append_array(mesma_forma)
	adversarios_campanha.append_array(outras_formas)
	if adversarios_campanha.size() < TOTAL_BATALHAS_CAMPANHA:
		push_error("A campanha precisa de cinco adversarios distintos em resources/creatures/.")

func obter_adversario_campanha() -> CreatureResource:
	if not campanha_ativa or batalhas_concluidas < 0 or batalhas_concluidas >= TOTAL_BATALHAS_CAMPANHA:
		return null
	if batalhas_concluidas >= adversarios_campanha.size():
		return null
	return adversarios_campanha[batalhas_concluidas]

func registrar_vitoria_campanha() -> void:
	if campanha_ativa and batalhas_concluidas < TOTAL_BATALHAS_CAMPANHA:
		batalhas_concluidas += 1

func abrir_mapa_campanha(destino: String) -> void:
	if not campanha_ativa or destino not in ["battle", "house", "ending"]:
		return
	destino_mapa_campanha = destino
	get_tree().change_scene_to_file(CENA_MAPA_CAMPANHA)

func continuar_do_mapa_campanha() -> void:
	var destino := destino_mapa_campanha
	destino_mapa_campanha = ""
	match destino:
		"battle":
			if campanha_ativa and batalhas_concluidas < TOTAL_BATALHAS_CAMPANHA and obter_adversario_campanha() != null:
				get_tree().change_scene_to_file(CENA_BATALHA)
			else:
				get_tree().change_scene_to_file(CENA_CASA)
		"house":
			get_tree().change_scene_to_file(CENA_CASA)
		"ending":
			if campanha_ativa and batalhas_concluidas >= TOTAL_BATALHAS_CAMPANHA:
				get_tree().change_scene_to_file(CENA_CONCLUSAO)
			else:
				get_tree().change_scene_to_file(CENA_CASA)
		_:
			get_tree().change_scene_to_file(CENA_CASA)
func adicionar_item(card: CardResource) -> void:
	inventario_itens.append(card)

const PASTA_ITENS := "res://resources/itens/"

## Acha o ItemResource cujo item_name bate com o nome da carta de item
## (mesmo padrão de mobilia_da_carta). Retorna null se não houver.
func item_da_carta(card: CardResource) -> ItemResource:
	if card == null:
		return null
	var nome_carta := _normalizar_nome(card.card_name)
	if nome_carta == "":
		return null
	for arquivo in DirAccess.get_files_at(PASTA_ITENS):
		if not arquivo.ends_with(".tres"):
			continue
		var item := load(PASTA_ITENS + arquivo) as ItemResource
		if item != null and _normalizar_nome(item.item_name) == nome_carta:
			return item
	return null

const PASTA_MOBILIAS := "res://resources/furnitune/"

func mobilia_da_carta(card: CardResource) -> mobiliaRS:
	if card == null:
		return null
	if card.mobilia_resource != null:
		return card.mobilia_resource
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
	salvar_estado()
	return true

func vender_mobilia(m: mobiliaRS) -> bool:
	if m == null or not inventario.has(m):
		return false
	inventario.erase(m)
	dinheiro += maxi(m.preco_venda, 0)
	salvar_estado()
	return true

func bonus_mobilias() -> Dictionary:
	var total := {"vida": 0.0, "ataque": 0.0, "defesa": 0.0, "velocidade": 0.0, "cooldown": 0.0}
	for variante in mobilias_colocadas.values():
		var m := variante as mobiliaRS
		if m == null:
			continue
		total["vida"] += m.bonus_vida_percentual
		total["ataque"] += m.bonus_ataque_percentual
		total["defesa"] += m.bonus_defesa_percentual
		total["velocidade"] += m.bonus_velocidade_percentual
		total["cooldown"] += m.reducao_cooldown_percentual
	for chave in total:
		total[chave] = minf(float(total[chave]), 0.75 if chave == "cooldown" else 3.0)
	return total

func aplicar_bonus_mobilias(dados: CreatureResource) -> CreatureResource:
	if dados == null:
		return null
	var resultado := dados.duplicate(true) as CreatureResource
	var bonus := bonus_mobilias()
	resultado.creature_max_hp = maxi(1, _aplicar_bonus_percentual(resultado.creature_max_hp, bonus["vida"]))
	resultado.creature_attack = _aplicar_bonus_percentual(resultado.creature_attack, bonus["ataque"])
	resultado.creature_defense = _aplicar_bonus_percentual(resultado.creature_defense, bonus["defesa"])
	resultado.creature_speed = _aplicar_bonus_percentual(resultado.creature_speed, bonus["velocidade"])
	resultado.reducao_cooldown_mobilias = float(bonus["cooldown"])
	resultado.creature_current_hp = mini(resultado.creature_current_hp, resultado.creature_max_hp)
	return resultado

func _aplicar_bonus_percentual(valor: int, percentual: float) -> int:
	if percentual <= 0.0 or valor <= 0:
		return maxi(0, valor)
	return maxi(valor + 1, roundi(valor * (1.0 + percentual)))

func registrar_atividade_do_dia(indice_criatura: int, atividade: String) -> bool:
	if indice_criatura < 0 or indice_criatura >= mandinhos.size() or atividade.is_empty() or dia_atual >= 5:
		return false
	var nova_mobilia := _mobilia_para_atividade(atividade) if atividade != "Trabalhar" else null
	for indice in atividades_do_dia:
		if int(indice) == indice_criatura or atividade == "Trabalhar":
			continue
		var outra_atividade := str(atividades_do_dia[indice])
		if outra_atividade == atividade:
			return false
		var outra_mobilia := _mobilia_para_atividade(outra_atividade)
		if nova_mobilia != null and outra_mobilia != null and nova_mobilia.atributo_treino == outra_mobilia.atributo_treino:
			return false
	atividades_do_dia[indice_criatura] = atividade
	return true

func passar_dia() -> Dictionary:
	if dia_atual >= 5 or (mandinhos.is_empty() and creature_escolhida == null):
		return {"ok": false, "erro": "Não há dia disponível para avançar."}
	if ultimo_dia_pago == dia_atual:
		return {"ok": false, "erro": "Este dia já foi processado."}
	var trabalhadoras := 0
	var resultados_treino: Dictionary = {}
	var criaturas_do_dia: Array[CreatureResource] = mandinhos.duplicate()
	if criaturas_do_dia.is_empty():
		criaturas_do_dia.append(creature_escolhida)
	for indice in range(criaturas_do_dia.size()):
		var atividade := str(atividades_do_dia.get(indice, ""))
		if atividade.is_empty():
			resultados_treino[indice] = {"atividade": "descanso"}
			continue
		if atividade == "Trabalhar":
			trabalhadoras += 1
			resultados_treino[indice] = {"atividade": "trabalho"}
			continue
		var slot := _mobilia_para_atividade(atividade)
		if slot != null and slot.atributo_treino != "Nenhum":
			var prop: String = STAT_POR_ATRIBUTO.get(slot.atributo_treino, "")
			var valor_atual: int = int(criaturas_do_dia[indice].get(prop))
			var q := _sortear_qualidade(slot)
			var novo := valor_atual + maxi(roundi(valor_atual * float(q["bonus"])), 1)
			criaturas_do_dia[indice].set(prop, novo)
			resultados_treino[indice] = {
				"atividade": "treino",
				"qualidade": str(q["nome"]),
				"atributo": slot.atributo_treino,
				"antes": valor_atual,
				"depois": novo,
			}
			var nome_atividade := "%s · %s" % [criaturas_do_dia[indice].creature_name, slot.atributo_treino]
			var registro: Dictionary = ciclo.get(nome_atividade, {"antes": valor_atual, "depois": valor_atual, "treinos": 0})
			registro["depois"] = novo
			registro["treinos"] += 1
			ciclo[nome_atividade] = registro
			if slot.atributo_treino == "Vida":
				criaturas_do_dia[indice].creature_current_hp = mini(criaturas_do_dia[indice].creature_current_hp, criaturas_do_dia[indice].creature_max_hp)
			criaturas_do_dia[indice].hp_changed.emit()
	var recompensa := 100 if mandinhos.size() == 2 and trabalhadoras == 2 else 0
	ultimo_dia_pago = dia_atual
	dia_atual += 1
	dias_restantes = maxi(0, 5 - dia_atual)
	atividades_do_dia.clear()
	if recompensa > 0:
		adicionar_dinheiro(recompensa)
	salvar_estado()
	return {"ok": true, "recompensa": recompensa, "dias_restantes": dias_restantes, "resultados_treino": resultados_treino}

func _mobilia_para_atividade(id_atividade: String) -> mobiliaRS:
	for chave in mobilias_colocadas:
		if String(chave) == id_atividade:
			return mobilias_colocadas[chave] as mobiliaRS
	return null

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
	"Defesa": "creature_defense",
	"Vida": "creature_max_hp",
	"Velocidade": "creature_speed",
}

func _ready() -> void:
	_carregar_estado()

func salvar_estado() -> void:
	var save := ConfigFile.new()
	save.set_value("jogo", "dinheiro", dinheiro)
	save.set_value("jogo", "dia_atual", dia_atual)
	save.set_value("jogo", "ultimo_dia_pago", ultimo_dia_pago)
	var colocadas := {}
	for chave in mobilias_colocadas:
		var m := mobilias_colocadas[chave] as mobiliaRS
		if m != null:
			colocadas[str(chave)] = m.resource_path
	save.set_value("mobilias", "colocadas", colocadas)
	var itens: Array[String] = []
	for m in inventario:
		if m != null:
			itens.append(m.resource_path)
	save.set_value("mobilias", "inventario", itens)
	var resultado_save := save.save(ARQUIVO_SAVE)
	if resultado_save != OK:
		push_error("Falha ao salvar o estado do jogo (%s)." % error_string(resultado_save))

func _carregar_estado() -> void:
	var save := ConfigFile.new()
	if save.load(ARQUIVO_SAVE) != OK:
		return
	mobilias_colocadas.clear()
	inventario.clear()
	dinheiro = int(save.get_value("jogo", "dinheiro", dinheiro))
	dia_atual = clampi(int(save.get_value("jogo", "dia_atual", dia_atual)), 0, 5)
	dias_restantes = 5 - dia_atual
	ultimo_dia_pago = int(save.get_value("jogo", "ultimo_dia_pago", ultimo_dia_pago))
	var colocadas: Dictionary = save.get_value("mobilias", "colocadas", {})
	for chave in colocadas:
		var m := load(str(colocadas[chave])) as mobiliaRS
		if m != null:
			mobilias_colocadas[str(chave)] = m
	var itens: Array = save.get_value("mobilias", "inventario", [])
	for caminho in itens:
		var m := load(str(caminho)) as mobiliaRS
		if m != null:
			inventario.append(m)

func limpar_save() -> void:
	var dir := DirAccess.open("user://")
	if dir != null and dir.file_exists("gladia_save.cfg"):
		dir.remove("gladia_save.cfg")

func adicionar_dinheiro(recompensa_dinheiro: int):
	dinheiro += recompensa_dinheiro
	salvar_estado()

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

	if atributo == "Vida":
		# Aumentar o teto de vida não cura a criatura.
		treinado.creature_current_hp = mini(treinado.creature_current_hp, treinado.creature_max_hp)
		treinado.hp_changed.emit()
		if criatura_em_cena is CreatureResource:
			var dados_cena := criatura_em_cena as CreatureResource
			dados_cena.creature_current_hp = mini(dados_cena.creature_current_hp, dados_cena.creature_max_hp)
			dados_cena.hp_changed.emit()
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
	dia_atual = 0
	ultimo_dia_pago = -1
	atividades_do_dia.clear()
	salvar_estado()

## Zera tudo o que é progressão da partida (volta ao estado de um jogo novo).
func resetar() -> void:
	dias_restantes = 5
	dia_atual = 0
	ultimo_dia_pago = -1
	atividades_do_dia.clear()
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
	limpar_save()

	treinamento = false
	mapa_escolhido = ""
	campanha_ativa = false
	batalhas_concluidas = 0
	adversarios_campanha.clear()
	destino_mapa_campanha = ""
