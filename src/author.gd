extends RefCounted
const NAME := "Артём Кузьмин"
const UPPER := "АРТЁМ КУЗЬМИН"
const NAME_EN := "Artem Kuzmin"
const UPPER_EN := "ARTEM KUZMIN"

static func display_name() -> String:
	return NAME_EN if Loc.is_en() else NAME

static func display_upper() -> String:
	return UPPER_EN if Loc.is_en() else UPPER
