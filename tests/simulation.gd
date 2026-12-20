extends SceneTree

const Grid = preload("res://scripts/world/grid.gd")

func _init() -> void:
	var rng := RandomNumberGenerator.new()
	var grid := Grid.new()
	for size_id in 4:
		var options := {"size_id":size_id,"kind":size_id}
		rng.seed = 3700
		grid.generate(options,rng)
		var copy := grid.tiles.duplicate()
		rng.seed = 3700
		grid.generate(options,rng)
		assert(copy == grid.tiles)
		for i in grid.tiles.size():
			assert(grid.offset(grid.axial(i)) == i)
			for j in grid.near(i):
				assert(grid.dist(i,j) == 1 and grid.near(j).has(i))
		var start: int = grid.starts[0]
		var seen := {}
		for j in grid.disk(start,3): seen[j] = true
		var paths := grid.reachable(start,3,[0,1,2,2,0,1,1,2,2,2],seen,{start+1:true})
		assert(not paths.has(start+1) and paths.size() > 5)
		for k in paths:
			assert(paths[k].cost <= 3 and paths[k].route.back() == k)
	print("ATLAS_SIM_OK")
	quit()
