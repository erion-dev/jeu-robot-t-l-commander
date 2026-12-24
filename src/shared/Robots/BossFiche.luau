--!strict
-- Écrit par tools/modeles/boss.py : ne pas modifier à la main.
-- Centre et Taille : dans le repère du segment du robot qui porte la pièce. Envoi : place dans le fichier GLB. Axes : où se pose une
-- pièce mobile, faite autour de son propre axe (le manche : à droite).
return {
	Axes = {
		Crete = Vector3.new(0.0000, 13.1500, 7.2500),
	},
	Pieces = {
		{ Nom = "BossCrane_Corps", Segment = "BossCrane", Triangles = 6604, Centre = Vector3.new(0.0000, 8.5124, -2.2166), Taille = Vector3.new(15.3113, 13.2369, 9.9069), Envoi = Vector3.new(6.0000, 8.5124, -2.2166) },
		{ Nom = "BossCrane_Lumiere", Segment = "BossCrane", Triangles = 516, Centre = Vector3.new(0.0000, 6.8153, -3.7166), Taille = Vector3.new(6.8671, 1.4137, 2.4772), Envoi = Vector3.new(6.0000, 6.8153, -3.7166) },
		{ Nom = "BossCouronne_Corps", Segment = "BossCouronne", Triangles = 7756, Centre = Vector3.new(0.0000, 9.1283, 4.0458), Taille = Vector3.new(16.7433, 11.1603, 6.4196), Envoi = Vector3.new(19.0000, 9.1283, 4.0458) },
		{ Nom = "BossCouronne_Lumiere", Segment = "BossCouronne", Triangles = 1164, Centre = Vector3.new(0.0000, 10.2502, 4.2492), Taille = Vector3.new(14.6122, 7.3109, 5.2504), Envoi = Vector3.new(19.0000, 10.2502, 4.2492) },
		{ Nom = "BossGueule_Corps", Segment = "BossGueule", Triangles = 912, Centre = Vector3.new(0.0000, 3.9502, -3.1337), Taille = Vector3.new(4.4786, 3.2004, 1.9027), Envoi = Vector3.new(32.0000, 3.9502, -3.1337) },
		{ Nom = "BossGueule_Lumiere", Segment = "BossGueule", Triangles = 80, Centre = Vector3.new(0.0000, 4.1000, -3.2435), Taille = Vector3.new(3.0904, 1.2500, 0.7981), Envoi = Vector3.new(32.0000, 4.1000, -3.2435) },
		{ Nom = "BossEpaule_Corps", Segment = "BossEpaule", Triangles = 1112, Centre = Vector3.new(1.4124, 1.5558, -0.0000), Taille = Vector3.new(3.9858, 6.3910, 1.3500), Envoi = Vector3.new(46.4124, 1.5558, -0.0000) },
		{ Nom = "BossTibia_Corps", Segment = "BossTibia", Triangles = 520, Centre = Vector3.new(2.5782, -0.1650, 0.0706), Taille = Vector3.new(4.4764, 4.5557, 0.5650), Envoi = Vector3.new(60.5782, -0.1650, 0.0706) },
		{ Nom = "BossTibia_Lumiere", Segment = "BossTibia", Triangles = 160, Centre = Vector3.new(1.8574, 0.0394, 0.0100), Taille = Vector3.new(1.7329, 0.4447, 0.8550), Envoi = Vector3.new(59.8574, 0.0394, 0.0100) },
		{ Nom = "BossGriffe_Corps", Segment = "BossGriffe", Triangles = 672, Centre = Vector3.new(0.8438, -0.0899, -0.0000), Taille = Vector3.new(3.5376, 2.2208, 3.5995), Envoi = Vector3.new(6.8438, -0.0899, -15.0000) },
	},
}
