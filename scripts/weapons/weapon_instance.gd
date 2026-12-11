class_name WeaponInstance
extends RefCounted
## A weapon the player is carrying: its data plus ammo and upgrade state.

var data: WeaponData
var upgraded := false
var mag := 0
var reserve := 0


func _init(weapon_data: WeaponData, is_upgraded := false) -> void:
	data = weapon_data
	upgraded = is_upgraded
	refill()


func refill() -> void:
	mag = mag_size()
	reserve = max_reserve()


func is_full() -> bool:
	return mag == mag_size() and reserve == max_reserve()


func mag_size() -> int:
	var m := data.upgraded_magazine_multiplier if upgraded else 1.0
	return int(round(data.magazine_size * m))


func max_reserve() -> int:
	var m := data.upgraded_reserve_multiplier if upgraded else 1.0
	return int(round(data.reserve_ammo * m))


func damage() -> float:
	return data.damage * (data.upgraded_damage_multiplier if upgraded else 1.0)


func fire_rate(rapid_fire_perk: bool) -> float:
	var rate := data.fire_rate * (data.upgraded_fire_rate_multiplier if upgraded else 1.0)
	if rapid_fire_perk:
		rate *= 1.33
	return rate


func display_name() -> String:
	if upgraded and data.upgraded_name != "":
		return data.upgraded_name
	return data.display_name
