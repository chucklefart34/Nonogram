class_name MaxWidthContainer
extends Container
## Centers its children horizontally and caps their width. Lets the same
## layouts read well on a 390pt phone and a 2560px monitor.

@export var max_width: float = 720.0:
	set(v):
		max_width = v
		queue_sort()


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		var w := minf(size.x, max_width)
		var x := (size.x - w) * 0.5
		for c in get_children():
			if c is Control and (c as Control).visible:
				fit_child_in_rect(c, Rect2(x, 0, w, size.y))


func _get_minimum_size() -> Vector2:
	var m := Vector2.ZERO
	for c in get_children():
		if c is Control and (c as Control).visible:
			var cm := (c as Control).get_combined_minimum_size()
			m.x = maxf(m.x, minf(cm.x, max_width))
			m.y = maxf(m.y, cm.y)
	return m
