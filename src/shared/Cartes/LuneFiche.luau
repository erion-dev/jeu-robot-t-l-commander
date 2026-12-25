--!strict
-- Écrit par tools/modeles/lune.py : ne pas modifier à la main.
-- Centre et Taille : dans le repère de la pièce, posée en Y = 0. Envoi : place dans le fichier GLB.
return {
	Pieces = {
		{ Nom = "Rempart_Corps", Segment = "Rempart", Jeu = "Roche", Triangles = 606, Centre = Vector3.new(-0.3362, 6.4706, 1.0083), Taille = Vector3.new(20.0609, 12.9412, 9.9834), Envoi = Vector3.new(23.6638, 6.4706, 1.0083) },
		{ Nom = "Rocher_Corps", Segment = "Rocher", Jeu = "Roche", Triangles = 487, Centre = Vector3.new(0.2766, 2.3996, -0.0865), Taille = Vector3.new(13.6239, 4.7992, 11.3158), Envoi = Vector3.new(84.2766, 2.3996, -0.0865) },
		{ Nom = "Cratere_Corps", Segment = "Cratere", Jeu = "Roche", Triangles = 625, Centre = Vector3.new(0.4469, 0.6888, 0.4676), Taille = Vector3.new(23.0853, 1.9777, 22.8539), Envoi = Vector3.new(144.4469, 0.6888, 0.4676) },
		{ Nom = "Cailloux_Corps", Segment = "Cailloux", Jeu = "Roche", Triangles = 312, Centre = Vector3.new(0.5724, 0.3583, 1.2629), Taille = Vector3.new(13.3607, 0.7966, 10.7942), Envoi = Vector3.new(204.5724, 0.3583, 1.2629) },
		{ Nom = "Dome_Corps", Segment = "Dome", Jeu = "Base", Triangles = 2339, Centre = Vector3.new(0.0000, 10.0000, -1.7600), Taille = Vector3.new(26.1600, 20.0000, 29.6800), Envoi = Vector3.new(264.0000, 10.0000, -1.7600) },
		{ Nom = "Dome_Lumiere", Segment = "Dome", Jeu = "Base", Triangles = 188, Centre = Vector3.new(0.0000, 10.7500, -2.4750), Taille = Vector3.new(23.5000, 19.5000, 28.4500), Envoi = Vector3.new(264.0000, 10.7500, -2.4750) },
		{ Nom = "Habitacle_Corps", Segment = "Habitacle", Jeu = "Base", Triangles = 2208, Centre = Vector3.new(0.0000, 5.3000, -0.0000), Taille = Vector3.new(11.2000, 10.6000, 24.0000), Envoi = Vector3.new(24.0000, 5.3000, -70.8000) },
		{ Nom = "Habitacle_Lumiere", Segment = "Habitacle", Jeu = "Base", Triangles = 600, Centre = Vector3.new(0.0000, 5.6500, -0.0000), Taille = Vector3.new(8.9200, 2.7000, 24.2000), Envoi = Vector3.new(24.0000, 5.6500, -70.8000) },
		{ Nom = "Alunisseur_Corps", Segment = "Alunisseur", Jeu = "Engins", Triangles = 2947, Centre = Vector3.new(0.0000, 11.1877, -0.0000), Taille = Vector3.new(26.5047, 22.3753, 26.5047), Envoi = Vector3.new(84.0000, 11.1877, -70.8000) },
		{ Nom = "Alunisseur_Lumiere", Segment = "Alunisseur", Jeu = "Engins", Triangles = 120, Centre = Vector3.new(0.0000, 13.1500, -1.4500), Taille = Vector3.new(5.4000, 18.5000, 7.4200), Envoi = Vector3.new(84.0000, 13.1500, -72.2500) },
		{ Nom = "Astromobile_Corps", Segment = "Astromobile", Jeu = "Base", Triangles = 2060, Centre = Vector3.new(0.0000, 4.6250, -0.0218), Taille = Vector3.new(9.0000, 9.5500, 12.9564), Envoi = Vector3.new(144.0000, 4.6250, -70.8218) },
		{ Nom = "Astromobile_Lumiere", Segment = "Astromobile", Jeu = "Base", Triangles = 108, Centre = Vector3.new(0.0000, 4.5900, -3.7500), Taille = Vector3.new(5.1600, 3.4200, 5.5000), Envoi = Vector3.new(144.0000, 4.5900, -74.5500) },
		{ Nom = "Panneau_Corps", Segment = "Panneau", Jeu = "Engins", Triangles = 690, Centre = Vector3.new(0.0000, 4.7453, -0.1138), Taille = Vector3.new(18.0000, 9.4906, 6.6601), Envoi = Vector3.new(204.0000, 4.7453, -70.9138) },
		{ Nom = "Panneau_Lumiere", Segment = "Panneau", Jeu = "Engins", Triangles = 24, Centre = Vector3.new(0.0000, 4.0128, 2.5147), Taille = Vector3.new(18.1200, 1.1894, 1.2397), Envoi = Vector3.new(204.0000, 4.0128, -68.2853) },
		{ Nom = "Antenne_Corps", Segment = "Antenne", Jeu = "Engins", Triangles = 1999, Centre = Vector3.new(0.0000, 10.7681, -2.4459), Taille = Vector3.new(18.3987, 21.5363, 13.8503), Envoi = Vector3.new(264.0000, 10.7681, -73.2459) },
		{ Nom = "Antenne_Lumiere", Segment = "Antenne", Jeu = "Engins", Triangles = 36, Centre = Vector3.new(0.0000, 16.3182, -6.3075), Taille = Vector3.new(1.1413, 1.0515, 0.9136), Envoi = Vector3.new(264.0000, 16.3182, -77.1075) },
		{ Nom = "Fusee_Corps", Segment = "Fusee", Jeu = "Engins", Triangles = 2842, Centre = Vector3.new(0.0000, 29.0000, -0.0000), Taille = Vector3.new(17.7988, 58.0000, 17.7988), Envoi = Vector3.new(24.0000, 29.0000, -141.6000) },
		{ Nom = "Fusee_Lumiere", Segment = "Fusee", Jeu = "Engins", Triangles = 688, Centre = Vector3.new(0.0000, 16.4000, -0.0000), Taille = Vector3.new(12.6800, 27.4000, 12.6800), Envoi = Vector3.new(24.0000, 16.4000, -141.6000) },
		{ Nom = "Fret_Corps", Segment = "Fret", Jeu = "Base", Triangles = 560, Centre = Vector3.new(0.0000, 2.9802, -0.4196), Taille = Vector3.new(5.6000, 5.9597, 9.6397), Envoi = Vector3.new(84.0000, 2.9802, -142.0196) },
		{ Nom = "Fret_Lumiere", Segment = "Fret", Jeu = "Base", Triangles = 36, Centre = Vector3.new(0.0000, 4.6000, -2.1900), Taille = Vector3.new(5.4800, 0.8000, 3.3800), Envoi = Vector3.new(84.0000, 4.6000, -143.7900) },
	},
}
