# res://scripts/resources/ItemFavorites.gd
# Favourite items (★): marked in the pack or stash, kept out of selling and
# salvaging. The mark is Item.favorite, saved with the item.
class_name ItemFavorites
extends RefCounted

## Mark them all, or unmark them all if every one is already marked.
static func toggle(items: Array) -> void:
	var all_on := true
	for it in items:
		if it and not it.favorite:
			all_on = false
	for it in items:
		if it:
			it.favorite = not all_on

static func is_favorite(item) -> bool:
	return item != null and bool(item.get("favorite"))

## The line a screen shows when a favourite is kept back.
const KEPT := "★ Favourites are kept: unmark them first."
