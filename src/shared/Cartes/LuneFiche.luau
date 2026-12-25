--!strict
-- Écrit par tools/modeles/lune.py : ne pas modifier à la main.
-- Centre et Taille : dans le repère de la pièce, posée en Y = 0. Envoi : place dans le fichier GLB.
return {
	Pieces = {
		{ Nom = "Rempart_Corps", Segment = "Rempart", Triangles = 1548, Centre = Vector3.new(-0.3362, 6.4706, 1.0083), Taille = Vector3.new(20.0609, 12.9412, 9.9834), Envoi = Vector3.new(23.6638, 6.4706, 1.0083) },
		{ Nom = "Rocher_Corps", Segment = "Rocher", Triangles = 704, Centre = Vector3.new(0.2766, 2.3996, -0.0865), Taille = Vector3.new(13.6239, 4.7992, 11.3158), Envoi = Vector3.new(84.2766, 2.3996, -0.0865) },
		{ Nom = "Cratere_Corps", Segment = "Cratere", Triangles = 890, Centre = Vector3.new(0.4469, 0.6888, 0.4676), Taille = Vector3.new(23.0853, 1.9777, 22.8539), Envoi = Vector3.new(144.4469, 0.6888, 0.4676) },
		{ Nom = "Dome_Corps", Segment = "Dome", Triangles = 3192, Centre = Vector3.new(0.0000, 10.0000, -1.7600), Taille = Vector3.new(26.1600, 20.0000, 29.6800), Envoi = Vector3.new(204.0000, 10.0000, -1.7600) },
		{ Nom = "Dome_Lumiere", Segment = "Dome", Triangles = 188, Centre = Vector3.new(0.0000, 10.7500, -2.4750), Taille = Vector3.new(23.5000, 19.5000, 28.4500), Envoi = Vector3.new(204.0000, 10.7500, -2.4750) },
		{ Nom = "Habitacle_Corps", Segment = "Habitacle", Triangles = 2728, Centre = Vector3.new(0.0000, 5.3000, -0.0000), Taille = Vector3.new(11.2000, 10.6000, 24.0000), Envoi = Vector3.new(264.0000, 5.3000, -0.0000) },
		{ Nom = "Habitacle_Lumiere", Segment = "Habitacle", Triangles = 600, Centre = Vector3.new(0.0000, 5.6500, -0.0000), Taille = Vector3.new(8.9200, 2.7000, 24.2000), Envoi = Vector3.new(264.0000, 5.6500, -0.0000) },
		{ Nom = "Alunisseur_Corps", Segment = "Alunisseur", Triangles = 3444, Centre = Vector3.new(0.0000, 11.1877, -0.0000), Taille = Vector3.new(26.5047, 22.3753, 26.5047), Envoi = Vector3.new(24.0000, 11.1877, -70.8000) },
		{ Nom = "Alunisseur_Lumiere", Segment = "Alunisseur", Triangles = 120, Centre = Vector3.new(0.0000, 13.1500, -1.4500), Taille = Vector3.new(5.4000, 18.5000, 7.4200), Envoi = Vector3.new(24.0000, 13.1500, -72.2500) },
		{ Nom = "Astromobile_Corps", Segment = "Astromobile", Triangles = 2380, Centre = Vector3.new(0.0000, 4.6250, -0.0218), Taille = Vector3.new(9.0000, 9.5500, 12.9564), Envoi = Vector3.new(84.0000, 4.6250, -70.8218) },
		{ Nom = "Astromobile_Lumiere", Segment = "Astromobile", Triangles = 108, Centre = Vector3.new(0.0000, 4.5900, -3.7500), Taille = Vector3.new(5.1600, 3.4200, 5.5000), Envoi = Vector3.new(84.0000, 4.5900, -74.5500) },
		{ Nom = "Panneau_Corps", Segment = "Panneau", Triangles = 800, Centre = Vector3.new(0.0000, 4.7453, -0.1138), Taille = Vector3.new(18.0000, 9.4906, 6.6601), Envoi = Vector3.new(144.0000, 4.7453, -70.9138) },
		{ Nom = "Panneau_Lumiere", Segment = "Panneau", Triangles = 24, Centre = Vector3.new(0.0000, 4.0128, 2.5147), Taille = Vector3.new(18.1200, 1.1894, 1.2397), Envoi = Vector3.new(144.0000, 4.0128, -68.2853) },
		{ Nom = "Antenne_Corps", Segment = "Antenne", Triangles = 2244, Centre = Vector3.new(0.0000, 10.7681, -2.4459), Taille = Vector3.new(18.3987, 21.5363, 13.8503), Envoi = Vector3.new(204.0000, 10.7681, -73.2459) },
		{ Nom = "Antenne_Lumiere", Segment = "Antenne", Triangles = 36, Centre = Vector3.new(0.0000, 16.3182, -6.3075), Taille = Vector3.new(1.1413, 1.0515, 0.9136), Envoi = Vector3.new(204.0000, 16.3182, -77.1075) },
		{ Nom = "Fusee_Corps", Segment = "Fusee", Triangles = 3412, Centre = Vector3.new(0.0000, 29.0000, -0.0000), Taille = Vector3.new(17.7988, 58.0000, 17.7988), Envoi = Vector3.new(264.0000, 29.0000, -70.8000) },
		{ Nom = "Fusee_Lumiere", Segment = "Fusee", Triangles = 688, Centre = Vector3.new(0.0000, 16.4000, -0.0000), Taille = Vector3.new(12.6800, 27.4000, 12.6800), Envoi = Vector3.new(264.0000, 16.4000, -70.8000) },
		{ Nom = "Fret_Corps", Segment = "Fret", Triangles = 700, Centre = Vector3.new(0.0000, 2.9802, -0.4196), Taille = Vector3.new(5.6000, 5.9597, 9.6397), Envoi = Vector3.new(24.0000, 2.9802, -142.0196) },
		{ Nom = "Fret_Lumiere", Segment = "Fret", Triangles = 36, Centre = Vector3.new(0.0000, 4.6000, -2.1900), Taille = Vector3.new(5.4800, 0.8000, 3.3800), Envoi = Vector3.new(24.0000, 4.6000, -143.7900) },
	},
}
