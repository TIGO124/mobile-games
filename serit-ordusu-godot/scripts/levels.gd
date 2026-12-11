extends RefCounted
## Level layouts, the same rules as the web version: every level is built from one seed,
## so level 3 is always the same road.

const LANE := 2.75
## crate health by weapon tier
const HPB := [0, 12, 20, 30, 48, 76, 107, 153]
## the gate pairs, in turn: [value, is multiply]
const GP := [[[4, 0], [-2, 0]], [[2, 1], [5, 0]], [[-2, 0], [8, 0]], [[6, 0], [2, 1]], [[-2, 0], [3, 1]], [[10, 0], [-3, 0]]]

var seed_v := 1


func sr() -> float:
	seed_v = seed_v * 16807 % 2147483647
	return float(seed_v) / 2147483647.0


static func jround(x: float) -> int:
	return int(floor(x + 0.5))


func cfg(n: int) -> Dictionary:
	seed_v = 4001 + n * 97
	var m := 1.0 + 0.25 * (n - 1)
	var lst := []
	var seq: Array
	if n == 1:
		seq = ["gate", "barrel", "wire", "enemy", "gate", "barrel", "enemy", "gate", "barrel"]
	elif n == 2:
		seq = ["gate", "barrel", "wire", "enemy", "gate", "barrel", "mines", "enemy", "gate", "barrel"]
	else:
		seq = ["gate", "barrel", "wire", "enemy", "gate", "barrel", "mines", "enemy", "spin", "gate", "barrel", "enemy", "gate", "barrel"]
	if n >= 5:
		seq.insert(12, ["wire", "mines", "spin"][n % 3])
	var z := -20.0
	var gi := 0
	var bi := 0
	var ei := 0
	for s in seq:
		if s == "gate":
			var p := []
			for pr in GP[gi % GP.size()]:
				var v: int = pr[0]
				var mul: int = pr[1]
				p.append([v if mul else jround(v * (1.0 + 0.2 * (n - 1))), mul])
			gi += 1
			if sr() < 0.5:
				p.reverse()
			lst.append({"t": "gate", "z": z, "p": p})
		elif s == "barrel":
			var c := clampi(2 + bi + int((n - 1) / 2), 2, 6)
			var ts := [c - 1, c, c + 1]
			for k in range(2, 0, -1):
				var j := int(floor(sr() * (k + 1)))
				var tmp = ts[k]
				ts[k] = ts[j]
				ts[j] = tmp
			var b := []
			for k in range(3):
				var t: int = ts[k]
				b.append({"x": (k - 1) * LANE, "t": t, "hp": jround(HPB[t] * m * pow(1.5, bi))})
			lst.append({"t": "barrel", "z": z, "b": b})
			bi += 1
		elif s == "enemy":
			lst.append({"t": "enemy", "z": z, "n": jround((3 + 2 * ei) * m), "hp": maxi(1, jround(1.2 * m * (1.0 + 0.5 * ei))), "lane": int(floor(sr() * 3)) - 1})
			ei += 1
		elif s == "wire":
			var side := int(floor(sr() * 3)) - 1
			var cap := 4 + mini(6, n)
			if n >= 4 and sr() < 0.4:
				lst.append({"t": "wire", "z": z, "x": (-1.0 if sr() < 0.5 else 1.0) * 1.45, "w": 5.4, "cap": cap})
			else:
				lst.append({"t": "wire", "z": z, "x": side * 2.85, "w": 2.7 if side != 0 else 2.9, "cap": cap})
		elif s == "mines":
			var free := int(floor(sr() * 3)) - 1
			var k := 4 + mini(3, int(n / 2))
			var ms := []
			for q in range(k):
				var lane := int(floor(sr() * 3)) - 1
				if lane == free:
					lane = 0 if lane == 1 else lane + 1
				ms.append([clampf(lane * LANE + (sr() - 0.5) * 1.8, -3.7, 3.7), z + (sr() - 0.5) * 3.2])
			lst.append({"t": "mines", "z": z, "ms": ms})
		elif s == "spin":
			var side := 0.0
			if not (n >= 6 and sr() < 0.35):
				side = -1.0 if sr() < 0.5 else 1.0
			var wv := (1.5 + 0.05 * mini(n, 8)) * (-1.0 if sr() < 0.5 else 1.0)
			lst.append({"t": "spin", "z": z, "x": side * 1.7, "L": 2.05, "wv": wv, "a": sr() * 6.0, "cap": 5 + int(n / 2)})
		z -= 12.0 if (s == "wire" or s == "mines" or s == "spin") else 15.0
	return {
		"list": lst, "stop": z + 2.0, "boss": jround(2400.0 * pow(m, 1.35)), "tspd": 0.26 + 0.012 * mini(n, 10),
		"shot": maxf(2.6, 3.8 - 0.1 * n), "adds": 1 + mini(4, int(n / 2)), "ahp": maxi(1, jround(1.6 * m)), "m": m
	}
