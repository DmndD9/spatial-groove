class_name GrooveDancer
extends Node3D

var body: Node3D
var head: Node3D
var arms: Array[Node3D] = []
var legs: Array[Node3D] = []
var crew: int
var offset: float

func assemble(room: Node3D, outfit: Color, number: int) -> void:
	crew = number % 3
	offset = float(number % 5) * 0.043
	var skin := Color(0.94, 0.71, 0.61).darkened(float(number % 4) * 0.14)
	body = room.joint(self, Vector3(0, 0.26, 0))
	room.part(body, "capsule", Vector3(0, 0.075, 0), Vector3(0.204, 0.233, 0.153), outfit)
	room.part(body, "box", Vector3(0, 0.063, 0.074), Vector3(0.022, 0.125, 0.016), room.CREAM)
	head = room.joint(body, Vector3(0, 0.195, 0))
	room.part(head, "sphere", Vector3(0, 0.06, 0), Vector3(0.155, 0.153, 0.15), skin)
	room.part(head, "sphere", Vector3(0, 0.114, -0.012), Vector3(0.178, 0.095, 0.164), room.INK)
	room.part(head, "box", Vector3(0, 0.111, 0.077), Vector3(0.13, 0.024, 0.093), outfit)
	for side: float in [-1.0, 1.0]:
		room.part(head, "sphere", Vector3(side * 0.031, 0.066, 0.067), Vector3(0.016, 0.023, 0.017), room.INK)
		var arm: Node3D = room.joint(body, Vector3(side * 0.116, 0.14, 0))
		room.part(arm, "capsule", Vector3(0, -0.061, 0), Vector3(0.066, 0.141, 0.065), outfit)
		room.part(arm, "sphere", Vector3(0, -0.135, 0), Vector3(0.057, 0.059, 0.056), skin)
		arms.append(arm)
		var leg: Node3D = room.joint(body, Vector3(side * 0.052, -0.01, 0))
		room.part(leg, "capsule", Vector3(0, -0.1, 0), Vector3(0.074, 0.216, 0.079), room.INK)
		room.part(leg, "sphere", Vector3(0, -0.222, 0.022), Vector3(0.088, 0.056, 0.13), room.CREAM)
		legs.append(leg)
	pose(0.0, 0.0)

func pose(beat: float, amount: float) -> void:
	var cycle := beat + offset
	var sway := sin(cycle * PI) * amount
	var step := cos(cycle * PI) * amount
	var pulse := pow(0.5 + cos(cycle * TAU) * 0.5, 2.0) * amount
	var move := (floori(beat / 8.0) + crew) % 3
	var lift := pulse * (43 if move == 1 else 16)
	var swing := 46 if move == 2 else 23
	body.position = Vector3(sway * 0.052, 0.26 + pulse * 0.046, 0)
	body.rotation_degrees = Vector3(pulse * 8, step * (24 if move == 2 else 12), -sway * 11)
	head.rotation_degrees = Vector3(-pulse * 12, -step * 13, sway * 6)
	arms[0].rotation_degrees = Vector3(step * swing + lift, 0, -15 - sway * 22 - lift)
	arms[1].rotation_degrees = Vector3(-step * swing + lift, 0, 15 - sway * 22 + lift)
	legs[0].rotation_degrees = Vector3(step * 21, 0, -5 - sway * 9)
	legs[1].rotation_degrees = Vector3(-step * 21, 0, 5 - sway * 9)
