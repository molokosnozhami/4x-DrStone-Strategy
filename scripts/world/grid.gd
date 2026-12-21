extends RefCounted

# Flat storage in odd-r order. Use axial coordinates for distances.
const STEP := [Vector2i(1,0), Vector2i(0,1), Vector2i(-1,1),
	Vector2i(-1,0), Vector2i(0,-1), Vector2i(1,-1)]
const NAMES := ["Море", "Луг", "Лес", "Холмы", "Горы", "Пески", "Тундра", "Снег", "Джунгли", "Болото"]
const COLORS := ["398f9e","9fbe69","387965","c4a061","797e78","e5c27b","9aa996","edeedc","207963","688866"]
const Y := [0.0,0.17,0.22,0.42,0.65,0.13,0.19,0.29,0.21,0.09]
const SIZES := [Vector2i(40,30), Vector2i(80,60), Vector2i(120,90), Vector2i(160,120)]
const TYPES := ["Континенты", "Пангея", "Архипелаг", "Случайный"]
var width: int
var height: int
var tiles: PackedByteArray
var sites: Dictionary
var starts: Array
var camps: Array
var rivers := {}

func cell(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= width or y >= height:
		return -1
	return y * width + x

func axial(i: int) -> Vector2i:
	var row := floori(float(i) / width)
	return Vector2i(i % width - (row >> 1), row)

func offset(v: Vector2i) -> int:
	return cell(v.x + (v.y >> 1), v.y)

func near(i: int) -> Array[int]:
	var result: Array[int] = []
	var a := axial(i)
	for d: Vector2i in STEP:
		var j := offset(a + d)
		if j >= 0:
			result.append(j)
	return result

func dist(i: int, j: int) -> int:
	var v := axial(i) - axial(j)
	return maxi(maxi(absi(v.x), absi(v.y)), absi(v.x + v.y))

func disk(i: int, radius: int) -> Array[int]:
	var result: Array[int] = []
	var origin := axial(i)
	for x in range(-radius, radius+1):
		for y in range(maxi(-radius,-radius-x), mini(radius,radius-x)+1):
			var k := offset(origin + Vector2i(x,y))
			if k >= 0:
				result.append(k)
	return result

func point(i: int, known := true) -> Vector3:
	var a := axial(i)
	return Vector3(sqrt(3.0)*(a.x + a.y*0.5), Y[tiles[i]] if known else 0.06, 1.5*a.y)

func generate(options: Dictionary, rng: RandomNumberGenerator) -> void:
	var size: Vector2i = SIZES[options.size_id]
	width = size.x
	height = size.y
	var kind: int = options.kind if options.kind < 3 else rng.randi_range(0,2)
	var altitude := FastNoiseLite.new()
	altitude.seed = rng.randi()
	altitude.frequency = [3.1,2.1,6.5][kind] / float(width)
	altitude.fractal_octaves = 4
	var wet := FastNoiseLite.new()
	wet.seed = rng.randi()
	wet.frequency = 0.085
	tiles.resize(width*height)
	sites = {}
	for i in tiles.size():
		var x := i % width
		var y := floori(float(i)/width)
		var u := 2.0*x/(width-1)-1
		var v := 2.0*y/(height-1)-1
		var coast := maxf(absf(u),absf(v))
		var h: float = altitude.get_noise_2d(x,y) + [0.15,0.37,0.02][kind] - 1.1*pow(coast,8)
		var m := wet.get_noise_2d(x,y)
		var heat := 1.0-absf(v)-0.25*h
		var biome := 1
		if h < 0 or coast >= 1: biome = 0
		elif h > 0.73: biome = 4
		elif heat < 0.09: biome = 7
		elif heat < 0.22: biome = 6
		elif h > 0.51: biome = 3
		elif m < -0.22 and heat > 0.5: biome = 5
		elif m > 0.34 and h < 0.13: biome = 9
		elif m > 0.08: biome = 8 if heat > 0.71 else 2
		tiles[i] = biome
		if biome != 0 and biome != 4 and rng.randf() < 0.075:
			sites[i] = "ruin" if rng.randf() < 0.4 else "statue"
	starts = [cell(width/4, height/3), cell(3*width/4, height/3), cell(width/2, 3*height/4)]
	camps = [cell(width/2, height/3), cell(width/4, 2*height/3), cell(3*width/4, 2*height/3)]
	for center: int in starts + camps:
		for j in disk(center, 3):
			if tiles[j] in [0,4]: tiles[j] = 1
			sites.erase(j)
		tiles[center] = 1
		var around := near(center)
		for n in 6:
			tiles[around[n]] = [2,3,1,5,1,2][n]
		sites[around[2]] = "statue"
		sites[around[4]] = "ruin"

	# Trace downhill streams without consuming the campaign RNG.
	rivers.clear()
	for i in tiles.size():
		if tiles[i]==4 and i%7==0 and not sites.has(i): sites[i]="cave"
		if tiles[i] not in [3,4] or i%13!=0: continue
		var point_id := i
		var visited := {}
		for step in 13:
			visited[point_id] = true
			var low := INF
			var dst := -1
			for j in near(point_id):
				if visited.has(j): continue
				var elevation: float = Y[tiles[j]] + .03*sin(j*.39)
				if elevation<low:
					low=elevation
					dst=j
			if dst<0 or tiles[point_id]==0 or rivers.has(point_id): break
			rivers[point_id]=dst
			point_id=dst

func snapshot() -> Dictionary:
	return {"rivers":rivers,"width":width,"height":height,"tiles":tiles,"sites":sites,"starts":starts,"camps":camps}

func restore(data: Dictionary) -> void:
	for key in data:
		set(key, data[key])

# Budgeted Dijkstra. Costs belong to the destination tile.
func reachable(start: int, budget: int, costs: Array, seen: Dictionary, blocked: Dictionary) -> Dictionary:
	var paths := {start: {"cost":0, "route":[]}}
	var queue := [start]
	while not queue.is_empty():
		var current: int = queue.pop_front()
		for j in near(current):
			if not seen.has(j) or blocked.has(j): continue
			var step: int = costs[tiles[j]]
			var total: int = paths[current].cost + step
			if step <= 0 or total > budget: continue
			if paths.has(j) and total >= paths[j].cost: continue
			paths[j] = {"cost":total, "route":paths[current].route + [j]}
			queue.append(j)
	paths.erase(start)
	return paths
