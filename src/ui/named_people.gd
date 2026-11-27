extends RefCounted
## Named characters (presentation only). About one person in twenty gets a stable name, a short trait and a
## signature outfit, derived from the person id alone, so the same person keeps the same identity across
## redraws, saves and loads without any simulation or save data. Role text is read from live sim state
## (workplace / home). Nothing here changes the world.

const RATE := 20
const SURNAMES := ["佐藤", "鈴木", "高橋", "田中", "伊藤", "渡辺", "山本", "中村", "小林", "加藤", "吉田", "山田", "松本", "井上", "木村", "林", "清水", "森", "池田", "橋本"]
const GIVEN := ["美咲", "陽菜", "結衣", "葵", "さくら", "凛", "楓", "真央", "大翔", "蓮", "悠真", "湊", "陽太", "颯", "樹", "健太", "翔", "直人", "絵美", "智子"]
const TRAITS := ["コーヒー好き", "いつも早起き", "読書家", "甘党", "週末はジム", "猫を飼っている", "写真が趣味", "料理上手", "噂話に詳しい", "几帳面", "のんびり屋", "新しい店に目がない"]
## Signature outfits: [top, bottom, hair].
const LOOKS := [
	[Color("#c0392b"), Color("#2d3442"), Color("#2b2320")],
	[Color("#2e86c1"), Color("#33465e"), Color("#7a5232")],
	[Color("#27ae60"), Color("#4b5568"), Color("#1d2433")],
	[Color("#8e44ad"), Color("#2d3442"), Color("#c99a5b")],
	[Color("#f39c12"), Color("#6b5a48"), Color("#4a3428")],
	[Color("#16a085"), Color("#2d3442"), Color("#8c8f99")],
	[Color("#e84393"), Color("#33465e"), Color("#2b2320")],
	[Color("#f1c40f"), Color("#4b5568"), Color("#4a3428")],
]


static func _h(person_id: int) -> int:
	var h := person_id * 2246822519 + 374761393
	h = (h ^ (h >> 15)) & 0x7fffffff
	h = (h * 668265263) & 0x7fffffff
	return h ^ (h >> 13)


static func is_named(person_id: int) -> bool:
	return person_id > 0 and _h(person_id) % RATE == 0


static func name_of(person_id: int) -> String:
	var h := _h(person_id)
	return "%s %s" % [SURNAMES[(h >> 5) % SURNAMES.size()], GIVEN[(h >> 10) % GIVEN.size()]]


static func trait_of(person_id: int) -> String:
	return TRAITS[(_h(person_id) >> 16) % TRAITS.size()]


static func look_of(person_id: int) -> Array:
	return LOOKS[(_h(person_id) >> 20) % LOOKS.size()]


## Role as [format, facility name] (format "%sで勤務" / "%sの住人" / "お客さん"), from live sim state.
## The caller translates (this script avoids autoload references so it compiles anywhere).
static func role_of(sim, person: Dictionary) -> Array:
	var work := int(person.get("workId", 0))
	var home := int(person.get("homeId", 0))
	if work != 0 and sim.facilities.has(work):
		return ["%sで勤務", str(sim.definitions[str(sim.facilities[work].definitionId)].get("name", ""))]
	if home != 0 and sim.facilities.has(home):
		return ["%sの住人", str(sim.definitions[str(sim.facilities[home].definitionId)].get("name", ""))]
	return ["お客さん", ""]
