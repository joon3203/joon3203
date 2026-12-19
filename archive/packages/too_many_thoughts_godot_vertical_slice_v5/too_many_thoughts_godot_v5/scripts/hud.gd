extends CanvasLayer

@onready var hp_label: Label = $Margin/VBox/HP
@onready var ammo_label: Label = $Margin/VBox/Ammo
@onready var hint_label: Label = $BottomHint
@onready var subtitle: Label = $SubtitlePanel/Subtitle
@onready var title_label: Label = $Title

func set_hp(current: int, maximum: int) -> void:
	hp_label.text = "생명  " + "■".repeat(maxi(current,0)) + "□".repeat(maxi(maximum-current,0))

func set_ammo(current: int, reserve: int) -> void:
	ammo_label.text = "탄약  %02d / %02d" % [current, reserve]

func show_subtitle(text: String, seconds := 2.2) -> void:
	subtitle.text = text
	$SubtitlePanel.visible = true
	var token := Time.get_ticks_msec()
	$SubtitlePanel.set_meta("token", token)
	await get_tree().create_timer(seconds).timeout
	if $SubtitlePanel.get_meta("token", 0) == token:
		$SubtitlePanel.visible = false

func show_title(text: String, seconds := 3.0) -> void:
	title_label.text = text
	title_label.visible = true
	await get_tree().create_timer(seconds).timeout
	title_label.visible = false

func show_death() -> void:
	hint_label.text = "쓰러졌다.  ESC를 눌러 다시 시작"
	hint_label.visible = true

func show_hint(text: String) -> void:
	hint_label.text = text
	hint_label.visible = true

func hide_hint() -> void:
	hint_label.visible = false
