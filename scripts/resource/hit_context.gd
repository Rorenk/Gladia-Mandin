class_name HitContext
extends RefCounted
## Dados de um golpe prestes a acertar. Os efeitos de item podem alterar `dano`
## antes de ele ser aplicado ao alvo.

var atacante: CreatureBattleTemplate
var alvo: CreatureBattleTemplate
var ataque: AttackBase
var dano: int = 0
var critico: bool = false
