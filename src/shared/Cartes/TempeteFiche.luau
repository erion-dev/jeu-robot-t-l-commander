--!strict
-- Écrit par tools/modeles/tempete.py : ne pas modifier à la main.
-- Centre et Taille : dans le repère de la pièce, posée en Y = 0. Envoi : place dans le fichier GLB.
return {
	Pieces = {
		{ Nom = "Derrick_Corps", Segment = "Derrick", Triangles = 3104, Centre = Vector3.new(0.0000, 31.7000, -0.0000), Taille = Vector3.new(29.9028, 63.4000, 29.9028), Envoi = Vector3.new(24.0000, 31.7000, -0.0000) },
		{ Nom = "Derrick_Lumiere", Segment = "Derrick", Triangles = 280, Centre = Vector3.new(0.0000, 34.3000, -0.0000), Taille = Vector3.new(25.8364, 58.8000, 25.8364), Envoi = Vector3.new(24.0000, 34.3000, -0.0000) },
		{ Nom = "Grue_Corps", Segment = "Grue", Triangles = 1476, Centre = Vector3.new(0.0000, 10.5000, -0.0000), Taille = Vector3.new(9.2000, 21.0000, 9.2000), Envoi = Vector3.new(88.0000, 10.5000, -0.0000) },
		{ Nom = "Grue_Lumiere", Segment = "Grue", Triangles = 60, Centre = Vector3.new(0.0000, 18.8500, -0.1671), Taille = Vector3.new(9.1538, 0.7000, 8.7058), Envoi = Vector3.new(88.0000, 18.8500, -0.1671) },
		{ Nom = "Fleche_Corps", Segment = "Fleche", Triangles = 1816, Centre = Vector3.new(1.0000, 13.0773, -18.2520), Taille = Vector3.new(9.6000, 26.1546, 57.4960), Envoi = Vector3.new(153.0000, 13.0773, -18.2520) },
		{ Nom = "Fleche_Lumiere", Segment = "Fleche", Triangles = 52, Centre = Vector3.new(2.7800, 14.7500, -23.4500), Taille = Vector3.new(6.1600, 23.9000, 45.7000), Envoi = Vector3.new(154.7800, 14.7500, -23.4500) },
		{ Nom = "Torchere_Corps", Segment = "Torchere", Triangles = 1452, Centre = Vector3.new(0.0000, 15.6912, -11.7337), Taille = Vector3.new(9.2000, 35.4177, 30.2674), Envoi = Vector3.new(216.0000, 15.6912, -11.7337) },
		{ Nom = "Torchere_Lumiere", Segment = "Torchere", Triangles = 52, Centre = Vector3.new(0.0000, 33.3000, -25.6000), Taille = Vector3.new(2.0000, 0.4000, 1.9499), Envoi = Vector3.new(216.0000, 33.3000, -25.6000) },
		{ Nom = "Quartier_Corps", Segment = "Quartier", Triangles = 2592, Centre = Vector3.new(0.0000, 13.4939, 0.0612), Taille = Vector3.new(32.0000, 27.0122, 14.1225), Envoi = Vector3.new(280.0000, 13.4939, 0.0612) },
		{ Nom = "Quartier_Lumiere", Segment = "Quartier", Triangles = 352, Centre = Vector3.new(0.0000, 14.9750, -1.4150), Taille = Vector3.new(31.9600, 24.8500, 10.5300), Envoi = Vector3.new(280.0000, 14.9750, -1.4150) },
		{ Nom = "Collecteur_Corps", Segment = "Collecteur", Triangles = 4200, Centre = Vector3.new(0.0000, 2.7500, -0.0000), Taille = Vector3.new(15.6000, 5.5000, 6.2771), Envoi = Vector3.new(24.0000, 2.7500, -75.5200) },
		{ Nom = "Collecteur_Lumiere", Segment = "Collecteur", Triangles = 48, Centre = Vector3.new(0.0000, 4.1500, -0.0000), Taille = Vector3.new(7.8000, 0.5000, 5.0000), Envoi = Vector3.new(24.0000, 4.1500, -75.5200) },
		{ Nom = "Puits_Corps", Segment = "Puits", Triangles = 4002, Centre = Vector3.new(0.0000, 4.5693, 0.1465), Taille = Vector3.new(7.0000, 9.1386, 6.2930), Envoi = Vector3.new(88.0000, 4.5693, -75.3735) },
		{ Nom = "Puits_Lumiere", Segment = "Puits", Triangles = 60, Centre = Vector3.new(0.0000, 2.5000, -0.0000), Taille = Vector3.new(2.7200, 0.4000, 2.7200), Envoi = Vector3.new(88.0000, 2.5000, -75.5200) },
		{ Nom = "Canot_Corps", Segment = "Canot", Triangles = 776, Centre = Vector3.new(2.8100, 4.7810, 0.1000), Taille = Vector3.new(8.8200, 9.5621, 15.0000), Envoi = Vector3.new(154.8100, 4.7810, -75.4200) },
		{ Nom = "Canot_Lumiere", Segment = "Canot", Triangles = 124, Centre = Vector3.new(4.6000, 5.5000, -0.0000), Taille = Vector3.new(4.6000, 2.4000, 6.4000), Envoi = Vector3.new(156.6000, 5.5000, -75.5200) },
		{ Nom = "Paratonnerre_Corps", Segment = "Paratonnerre", Triangles = 1270, Centre = Vector3.new(0.0000, 14.3420, -0.0000), Taille = Vector3.new(5.7505, 28.6840, 5.7505), Envoi = Vector3.new(216.0000, 14.3420, -75.5200) },
		{ Nom = "Paratonnerre_Lumiere", Segment = "Paratonnerre", Triangles = 232, Centre = Vector3.new(0.0000, 12.3250, -0.0000), Taille = Vector3.new(2.7000, 8.6500, 2.7000), Envoi = Vector3.new(216.0000, 12.3250, -75.5200) },
		{ Nom = "Heliport_Corps", Segment = "Heliport", Triangles = 1012, Centre = Vector3.new(0.0000, 1.2200, -0.0000), Taille = Vector3.new(36.2000, 2.4400, 36.2000), Envoi = Vector3.new(280.0000, 1.2200, -75.5200) },
		{ Nom = "Heliport_Lumiere", Segment = "Heliport", Triangles = 1056, Centre = Vector3.new(0.0000, 2.4500, -0.0000), Taille = Vector3.new(34.6000, 0.3000, 34.6000), Envoi = Vector3.new(280.0000, 2.4500, -75.5200) },
	},
}
