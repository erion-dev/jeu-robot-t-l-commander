--!strict
-- Écrit par tools/modeles/telecommande.py : ne pas modifier à la main.
-- Centre et Taille : dans le repère de la pièce. Envoi : place dans le fichier GLB. Manche (à droite), Bouton, Antenne (sortie)
-- et Ecran : places sur le boîtier. Course : ce que l'antenne rentre.
return {
	Manche = Vector3.new(0.7300, 0.2000, -0.0400),
	Bouton = Vector3.new(0.0000, 0.1750, 0.2750),
	Antenne = Vector3.new(0.0000, -0.0100, -0.5600),
	Ecran = { Place = Vector3.new(0.0000, 0.2120, -0.2150), Taille = Vector2.new(0.9, 0.47) },
	Course = 0.95,
	Pieces = {
		{ Nom = "Boitier_Corps", Segment = "Boitier", Triangles = 6348, Centre = Vector3.new(0.0000, -0.0250, 0.1252), Taille = Vector3.new(2.6100, 0.6500, 1.9104), Envoi = Vector3.new(0.0000, -0.0250, 0.1252) },
		{ Nom = "Boitier_Lumiere", Segment = "Boitier", Triangles = 608, Centre = Vector3.new(0.0001, 0.0880, -0.2084), Taille = Vector3.new(2.2789, 0.2720, 0.8087), Envoi = Vector3.new(0.0001, 0.0880, -0.2084) },
		{ Nom = "Manche_Corps", Segment = "Manche", Triangles = 1008, Centre = Vector3.new(0.0000, 0.1600, -0.0000), Taille = Vector3.new(0.2680, 0.3800, 0.2680), Envoi = Vector3.new(3.0000, 0.1600, -0.0000) },
		{ Nom = "Manche_Lumiere", Segment = "Manche", Triangles = 104, Centre = Vector3.new(0.0000, 0.3455, -0.0000), Taille = Vector3.new(0.1240, 0.0190, 0.1221), Envoi = Vector3.new(3.0000, 0.3455, -0.0000) },
		{ Nom = "Bouton_Lumiere", Segment = "Bouton", Triangles = 276, Centre = Vector3.new(0.0000, 0.0570, -0.0000), Taille = Vector3.new(0.2240, 0.1140, 0.2240), Envoi = Vector3.new(4.5000, 0.0570, -0.0000) },
		{ Nom = "Antenne_Corps", Segment = "Antenne", Triangles = 432, Centre = Vector3.new(0.0000, 0.0000, -0.6300), Taille = Vector3.new(0.1000, 0.1000, 1.2600), Envoi = Vector3.new(6.0000, 0.0000, -0.6300) },
		{ Nom = "Antenne_Lumiere", Segment = "Antenne", Triangles = 156, Centre = Vector3.new(0.0000, 0.0000, -1.3075), Taille = Vector3.new(0.0920, 0.0920, 0.1050), Envoi = Vector3.new(6.0000, 0.0000, -1.3075) },
	},
}
