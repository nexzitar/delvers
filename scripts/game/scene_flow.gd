extends Node

## Autoloaded scene switcher. Unlike change_scene_to_file, this adds
## the next scene before freeing the old one, so there is never an
## empty frame (which would flash the clear color) in between.

func change_scene(path: String):
	change_to((load(path) as PackedScene).instantiate())

## For a prepared scene that already owns nodes from the outgoing one.
func change_to(next_scene: Node):
	var tree = get_tree()

	tree.root.add_child(next_scene)
	tree.current_scene.queue_free()
	tree.current_scene = next_scene
