extends Node
const HINTS: Array[String] = ["壹 · 身法    A / D 移动，再按 Space 跳跃", "贰 · 试剑    靠近秦舞阳，J / K 命中三次", "叁 · 守势    面向对手，提前按住 L 格挡一次", "肆 · 弹反    剑光将至时按 L，精准弹反两次", "伍 · 破势    攻击或弹反蓄满敌人架势，靠近按 E 收剑"]
var stage: int = 0
var hits: int = 0
var parries: int = 0
func event(kind: String, from_enemy: bool) -> void:
 if stage==1 and from_enemy and kind=="hit":
  hits+=1
  if hits>=3: stage=2
 elif stage==2 and not from_enemy and kind in ["block","parry"]: stage=3
 elif stage==3 and not from_enemy and kind=="parry":
  parries+=1
  if parries>=2: stage=4
