class_name UIThemeV4
extends RefCounted
## UIThemeV4 — Warm Aged Walnut Timber, Deep Espresso Charcoal & Tarnished Brass UI Theme (v4.7.0).
## Replaces generic purple/yellow panels with a cohesive dark-fantasy Archivist aesthetic.

const BG_PANEL: Color = Color(0.11, 0.09, 0.08, 0.96)
const BG_CARD: Color = Color(0.16, 0.13, 0.11, 0.95)
const BG_SLOT: Color = Color(0.13, 0.11, 0.10, 0.94)
const BG_SLOT_HOVER: Color = Color(0.22, 0.18, 0.15, 0.96)
const BG_SLOT_ACTIVE: Color = Color(0.27, 0.21, 0.16, 0.98)
const BG_BTN: Color = Color(0.20, 0.16, 0.13, 0.96)
const BG_BTN_HOVER: Color = Color(0.28, 0.22, 0.17, 0.98)
const BG_BTN_PRESSED: Color = Color(0.15, 0.12, 0.10, 0.98)
const BG_BTN_DISABLED: Color = Color(0.12, 0.10, 0.09, 0.65)
const BG_SCRIM: Color = Color(0.05, 0.04, 0.03, 0.74)

const BORDER_BRASS: Color = Color(0.68, 0.54, 0.34, 0.92)
const BORDER_SUBTLE: Color = Color(0.42, 0.34, 0.26, 0.85)
const BORDER_ACTIVE: Color = Color(0.90, 0.74, 0.42, 1.0)
const BORDER_DANGER: Color = Color(0.84, 0.30, 0.26, 0.95)

const TEXT_PARCHMENT: Color = Color(0.94, 0.89, 0.79, 1.0)
const TEXT_TITLE: Color = Color(0.96, 0.84, 0.56, 1.0)
const TEXT_MUTED: Color = Color(0.75, 0.68, 0.58, 1.0)
const TEXT_SAGE: Color = Color(0.58, 0.86, 0.60, 1.0)
const TEXT_GOLD: Color = Color(0.96, 0.80, 0.38, 1.0)
const TEXT_CRIMSON: Color = Color(0.96, 0.46, 0.42, 1.0)
const TEXT_CYAN: Color = Color(0.56, 0.88, 0.96, 1.0)

const BAR_HP: Color = Color(0.78, 0.23, 0.23, 1.0)
const BAR_MP: Color = Color(0.24, 0.52, 0.78, 1.0)
const BAR_BOSS: Color = Color(0.84, 0.20, 0.24, 1.0)
const BAR_BG: Color = Color(0.08, 0.07, 0.06, 0.96)


static func make_panel(bg: Color = BG_PANEL, border: Color = BORDER_BRASS, bw: int = 2, radius: int = 6, pad_h: int = 12, pad_v: int = 10, shadow: int = 4) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v
	if shadow > 0:
		s.shadow_color = Color(0.02, 0.015, 0.01, 0.52)
		s.shadow_size = shadow
		s.shadow_offset = Vector2(0, 2)
	return s


static func make_hud_box(bg: Color = BG_PANEL, border: Color = BORDER_BRASS, bw: int = 1) -> StyleBoxFlat:
	return make_panel(bg, border, bw, 5, 9, 6, 3)


static func make_slot_box(active: bool = false, hovered: bool = false) -> StyleBoxFlat:
	var bg: Color = BG_SLOT_ACTIVE if active else (BG_SLOT_HOVER if hovered else BG_SLOT)
	var bd: Color = BORDER_ACTIVE if active else (BORDER_BRASS if hovered else BORDER_SUBTLE)
	return make_panel(bg, bd, 2 if (active or hovered) else 1, 4, 4, 4, 0)


static func style_button(btn: Button, primary: bool = false) -> void:
	if btn == null:
		return
	btn.focus_mode = Control.FOCUS_NONE
	var base_bg: Color = Color(0.28, 0.21, 0.14, 0.98) if primary else BG_BTN
	var base_bd: Color = BORDER_ACTIVE if primary else BORDER_BRASS
	btn.add_theme_stylebox_override("normal", make_panel(base_bg, base_bd, 1, 4, 10, 5, 1))
	btn.add_theme_stylebox_override("hover", make_panel(BG_BTN_HOVER, BORDER_ACTIVE, 1, 4, 10, 5, 1))
	btn.add_theme_stylebox_override("pressed", make_panel(BG_BTN_PRESSED, BORDER_BRASS, 1, 4, 10, 5, 0))
	btn.add_theme_stylebox_override("disabled", make_panel(BG_BTN_DISABLED, BORDER_SUBTLE, 1, 4, 10, 5, 0))
	btn.add_theme_color_override("font_color", TEXT_TITLE if primary else TEXT_PARCHMENT)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.86, 1.0))
	btn.add_theme_color_override("font_disabled_color", Color(0.68, 0.63, 0.54, 0.90))


static func make_bar(parent: Container, fill_c: Color, w: float, h: float) -> ProgressBar:
	var pb: ProgressBar = ProgressBar.new()
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(w, h)
	pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = BAR_BG
	bg.border_color = BORDER_SUBTLE
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(3)
	var fl: StyleBoxFlat = StyleBoxFlat.new()
	fl.bg_color = fill_c
	fl.set_corner_radius_all(2)
	pb.add_theme_stylebox_override("background", bg)
	pb.add_theme_stylebox_override("fill", fl)
	parent.add_child(pb)
	return pb
