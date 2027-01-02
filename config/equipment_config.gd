extends RefCounted
## 0.4 道具与武器数值配置。
## 电击器为初始装备：有限次数、近距、眩晕敌人、冷却短、声音小。
## 消音手枪需要拾取武器与弹药：远程放倒敌人、声音较大、开枪会升通缉星。
## 纯潜行（不捡枪、不开枪）仍然可以通关。

# —— 电击器 ——
const TASER_START_CHARGES := 3
const TASER_RANGE := 2.6
const TASER_STUN_SECONDS := 4.0
const TASER_COOLDOWN := 0.7
const TASER_NOISE_RADIUS := 2.2
const TASER_COLOR := Color(0.45, 0.90, 1.0, 1.0)

# —— 消音手枪 ——
const PISTOL_PICKUP_AMMO := 4
const PISTOL_AMMO_PICKUP_AMOUNT := 2
const PISTOL_MAX_AMMO := 10
const PISTOL_RANGE := 12.0
const PISTOL_COOLDOWN := 0.55
const PISTOL_NOISE_RADIUS := 8.5
const PISTOL_WANTED_STARS := 1
const PISTOL_COLOR := Color(1.0, 0.78, 0.35, 1.0)

# —— 武器 / 弹药拾取 ——
const PICKUP_RADIUS := 0.95
const PICKUP_AMMO_COLOR := Color(0.55, 1.0, 0.60, 1.0)
const ITEM_NAMES := {
	"pistol": "消音手枪",
	"ammo": "手枪弹药",
}
