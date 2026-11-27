extends PanelContainer
## Right-column facility detail card (mockup: 施設の詳細). Shows the build-card illustration of the selected
## facility, its state and live numbers from Game.sim. Removal/closing actions stay in the status box below.

signal open_tenants

const UiTheme := preload("res://src/ui/ui_theme.gd")
const Icons := preload("res://src/ui/icons.gd")
const NamedPeople := preload("res://src/ui/named_people.gd")

const STATE_TEXT := {
	"Operating": ["稼働中", Color("#7BDD9D")], "Vacant": ["空室", Color("#F5C66C")],
	"Constructing": ["工事中", Color("#80D9FF")], "BlockedAccess": ["到達不可", Color("#FF8582")],
	"Closing": ["閉鎖処理中", Color("#A8BBCB")], "Closed": ["閉鎖中", Color("#A8BBCB")],
}

var facility_id := 0
var _image: TextureRect
var _title: Label
var _badge: Label
var _badge_box: PanelContainer
var _rows: GridContainer
var _usage_bar: ProgressBar
var _last_key := ""


func _ready() -> void:
	add_theme_stylebox_override("panel", UiTheme.box(Color(0.06, 0.11, 0.21, 0.88), Color(UiTheme.GOLD, 0.55), 14, 1, 10))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	column.add_child(header)
	header.add_child(Icons.new("office", UiTheme.GOLD, 20.0))
	var caption := Label.new()
	caption.text = Locale.translate_text("施設の詳細")
	caption.add_theme_font_size_override("font_size", 16)
	header.add_child(caption)
	_image = TextureRect.new()
	_image.custom_minimum_size = Vector2(0, 116)
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	column.add_child(_image)
	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 6)
	column.add_child(title_row)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 18)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.clip_text = true
	title_row.add_child(_title)
	_badge_box = PanelContainer.new()
	title_row.add_child(_badge_box)
	_badge = Label.new()
	_badge.add_theme_font_size_override("font_size", 14)
	_badge_box.add_child(_badge)
	_usage_bar = ProgressBar.new()
	_usage_bar.show_percentage = false
	_usage_bar.custom_minimum_size.y = 8
	_usage_bar.add_theme_stylebox_override("background", UiTheme.box(Color(1, 1, 1, 0.1), Color(0, 0, 0, 0), 4, 0, 0))
	_usage_bar.add_theme_stylebox_override("fill", UiTheme.box(UiTheme.ACCENT, Color(0, 0, 0, 0), 4, 0, 0))
	_rows = GridContainer.new()
	_rows.columns = 2
	_rows.add_theme_constant_override("h_separation", 10)
	_rows.add_theme_constant_override("v_separation", 3)
	column.add_child(_rows)
	column.add_child(_usage_bar)
	var tenants := Button.new()
	tenants.text = Locale.translate_text("テナント一覧")
	tenants.custom_minimum_size.y = 34
	tenants.pressed.connect(func() -> void: open_tenants.emit())
	column.add_child(tenants)


func show_facility(id: int) -> void:
	facility_id = id
	_last_key = ""
	visible = id > 0
	refresh()


func refresh() -> void:
	var sim = Game.sim
	if sim == null or not visible:
		return
	if not sim.facilities.has(facility_id):
		visible = false
		return
	var facility: Dictionary = sim.facilities[facility_id]
	var definition: Dictionary = sim.definitions[str(facility.definitionId)]
	var key := "%d|%s|%d|%d|%d|%d" % [facility_id, str(facility.state), int(facility.get("inUse", 0)), int(facility.get("present", 0)), int(sim.time_ms / 60_000), sim.ledger.size()]
	if key == _last_key:
		return
	_last_key = key
	var image_path := "res://assets/ui/cards/%s.png" % str(facility.definitionId)
	_image.texture = load(image_path) if ResourceLoader.exists(image_path) else null
	_image.visible = _image.texture != null
	_title.text = "%dF  %s" % [int(facility.floor), Locale.translate_text(str(definition.get("name", "施設")))]
	var state_info: Array = STATE_TEXT.get(str(facility.state), [str(facility.state), UiTheme.MUTED])
	_badge.text = "● " + Locale.translate_text(str(state_info[0]))
	_badge.add_theme_color_override("font_color", state_info[1])
	_badge_box.add_theme_stylebox_override("panel", UiTheme.box(Color(state_info[1], 0.14), Color(state_info[1], 0.6), 10, 1, 4))
	for child in _rows.get_children():
		child.queue_free()
	var ratio := 0.0
	if int(definition.get("contractCapacity", 0)) > 0:
		# Offices/homes: occupants are the contracted workers/residents; "present" counts those resting inside now.
		var members := 0
		for person in sim.persons.values():
			if int(person.get("workId", 0)) == facility_id or int(person.get("homeId", 0)) == facility_id:
				members += 1
		var present := int(facility.get("present", 0))
		ratio = float(present) / float(members) if members > 0 else 0.0
		_row("people", "在館人数", "%d / %d人  (%d%%)" % [present, members, roundi(ratio * 100.0)])
	elif str(definition.get("lifecycleKind", "")) == "hotel":
		# Hotel room: guests currently in the room / party size (stays are booked daily, see economy.book_hotels).
		var guests := int(facility.get("present", 0))
		var party := int(definition.get("visitorCapacity", 0))
		ratio = float(guests) / float(party) if party > 0 else 0.0
		_row("people", "宿泊中", "%d / %d人" % [guests, party])
		_row("coins", "1泊料金", "¥" + _commas(int(definition.get("ticketPriceYen", 0))))
	else:
		var capacity: int = sim.economy.effective_capacity(facility)
		var in_use := int(facility.get("inUse", 0))
		ratio = float(in_use) / float(capacity) if capacity > 0 else 0.0
		_row("people", "利用人数", "%d / %d人  (%d%%)" % [in_use, capacity, roundi(ratio * 100.0)])
	_usage_bar.max_value = 1.0
	_usage_bar.value = ratio
	_row("star", "満足度", str(int(sim.economy.rating(facility))))
	var contract_id := int(facility.get("contractId", 0))
	if str(definition.get("lifecycleKind", "")) in ["directly_operated", "hotel"]:
		var sales_today := 0
		var today: int = sim.day_number()
		for entry in sim.ledger:
			if int(entry.get("facilityId", 0)) == facility_id and int(entry.get("day", -1)) == today and str(entry.get("category", "")) == "sales":
				sales_today += int(entry.get("amountYen", 0))
		_row("coins", "売上（本日）", "¥" + _commas(sales_today))
	elif contract_id != 0 and sim.contracts.has(contract_id):
		_row("coins", "賃料（1日）", "¥" + _commas(int(sim.contracts[contract_id].rent)))
	else:
		_row("coins", "賃料（1日）", "—")
	_row("hammer", "維持費（1日）", "¥" + _commas(int(definition.get("fixedCostYenPerDay", 0))))
	# Net of everything the ledger booked to this facility today (sales, rent, costs). Read-only.
	var net_today := 0
	var day_now: int = sim.day_number()
	var booked := false
	for entry in sim.ledger:
		if int(entry.get("facilityId", 0)) == facility_id and int(entry.get("day", -1)) == day_now:
			net_today += int(entry.get("amountYen", 0))
			booked = true
	_row("chart", "収支（本日）", ("+¥" if net_today >= 0 else "-¥") + _commas(absi(net_today)) if booked else "—")
	var power := float(facility.get("powerRate", 1.0))
	var water := float(facility.get("waterRate", 1.0))
	_row("power", "電力 / 給水", "%d%% / %d%%" % [roundi(power * 100.0), roundi(water * 100.0)])
	var issue := _issue_text(sim, facility, definition, power, water)
	if not issue.is_empty():
		_row("question", "問題", issue)
	_named_rows(sim, facility_id)


## One short "problem → fix" line from live state (empty when nothing is wrong).
func _issue_text(sim, facility: Dictionary, definition: Dictionary, power: float, water: float) -> String:
	match str(facility.get("state", "")):
		"BlockedAccess":
			return Locale.translate_text("到達できません → 階段かEVで1Fとつなぐ")
		"Vacant":
			return Locale.translate_text("空室 → 魅力度を上げると入居が決まりやすい")
		"Closed", "Closing":
			return Locale.translate_text("閉鎖中 → 下の「施設を再開」で営業再開")
	if power < 0.9 or water < 0.9:
		return Locale.translate_text("供給不足 → 電力・給水設備を増設")
	if int(sim.economy.rating(facility)) < 50:
		return Locale.translate_text("満足度が低い → 待ち時間や混雑を改善")
	return ""


## Named characters tied to this facility (members for offices/homes, current users for shops). Presentation only.
func _named_rows(sim, id: int) -> void:
	var names: Array = []
	var ids: Array = sim.persons.keys()
	ids.sort()
	for person_id in ids:
		if not NamedPeople.is_named(int(person_id)):
			continue
		var person: Dictionary = sim.persons[person_id]
		var tied := int(person.get("workId", 0)) == id or int(person.get("homeId", 0)) == id
		tied = tied or (int(person.get("targetFacility", 0)) == id and str(person.get("state", "")) in ["Using", "Arrived"])
		if tied:
			names.append(int(person_id))
	if names.is_empty():
		return
	for index in mini(3, names.size()):
		var person_id: int = names[index]
		# The card already names the facility, so members show only their trait; visitors are marked as such.
		var role: Array = NamedPeople.role_of(sim, sim.persons[person_id])
		var value: String = Locale.translate_text(NamedPeople.trait_of(person_id))
		if str(role[1]).is_empty():
			value = "%s · %s" % [Locale.translate_text(str(role[0])), value]
		_row("star", NamedPeople.name_of(person_id), value)
	if names.size() > 3:
		_row("people", "ほか", Locale.translate_text("%d人") % (names.size() - 3))


func _row(icon: String, caption: String, value: String) -> void:
	var left := HBoxContainer.new()
	left.add_theme_constant_override("separation", 6)
	left.add_child(Icons.new(icon, Color("#cfe3f3"), 16.0))
	var name_label := Label.new()
	name_label.text = Locale.translate_text(caption)
	name_label.add_theme_font_size_override("font_size", 14)
	name_label.add_theme_color_override("font_color", UiTheme.MUTED)
	left.add_child(name_label)
	_rows.add_child(left)
	var value_label := Label.new()
	value_label.text = value
	value_label.add_theme_font_size_override("font_size", 14)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_child(value_label)


static func _commas(value: int) -> String:
	var digits := str(absi(value))
	var out := ""
	while digits.length() > 3:
		out = "," + digits.substr(digits.length() - 3) + out
		digits = digits.substr(0, digits.length() - 3)
	return ("-" if value < 0 else "") + digits + out
