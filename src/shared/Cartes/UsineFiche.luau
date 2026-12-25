--!strict
-- Écrit par tools/modeles/usine.py : ne pas modifier à la main.
-- Centre et Taille : dans le repère de la pièce, posée en Y = 0. Envoi : place dans le fichier GLB.
return {
	Pieces = {
		{ Nom = "Presse_Corps", Segment = "Presse", Triangles = 2280, Centre = Vector3.new(0.0046, 13.0000, -0.0000), Taille = Vector3.new(26.1445, 26.0000, 10.0000), Envoi = Vector3.new(24.0046, 13.0000, -0.0000) },
		{ Nom = "Presse_Lumiere", Segment = "Presse", Triangles = 168, Centre = Vector3.new(0.0000, 12.7000, -0.0000), Taille = Vector3.new(24.0400, 17.4000, 10.0000), Envoi = Vector3.new(24.0000, 12.7000, -0.0000) },
		{ Nom = "Belier_Corps", Segment = "Belier", Triangles = 584, Centre = Vector3.new(0.0000, 8.0000, -0.0000), Taille = Vector3.new(14.4000, 16.0000, 8.8000), Envoi = Vector3.new(90.0000, 8.0000, -0.0000) },
		{ Nom = "Belier_Lumiere", Segment = "Belier", Triangles = 24, Centre = Vector3.new(0.0000, 3.2500, -0.0000), Taille = Vector3.new(8.0000, 0.5000, 7.8800), Envoi = Vector3.new(90.0000, 3.2500, -0.0000) },
		{ Nom = "Soudeur_Corps", Segment = "Soudeur", Triangles = 2152, Centre = Vector3.new(0.0000, 8.8814, -0.9607), Taille = Vector3.new(7.3600, 17.7628, 13.7009), Envoi = Vector3.new(156.0000, 8.8814, -0.9607) },
		{ Nom = "Soudeur_Lumiere", Segment = "Soudeur", Triangles = 52, Centre = Vector3.new(0.0000, 9.5000, -2.5100), Taille = Vector3.new(3.5600, 1.8000, 10.8200), Envoi = Vector3.new(156.0000, 9.5000, -2.5100) },
		{ Nom = "Tambour_Corps", Segment = "Tambour", Triangles = 288, Centre = Vector3.new(0.0000, 0.7000, 0.1500), Taille = Vector3.new(11.2000, 1.4000, 2.9000), Envoi = Vector3.new(222.0000, 0.7000, 0.1500) },
		{ Nom = "Tambour_Lumiere", Segment = "Tambour", Triangles = 24, Centre = Vector3.new(0.0000, 1.4100, 0.0500), Taille = Vector3.new(10.7000, 0.2200, 0.9000), Envoi = Vector3.new(222.0000, 1.4100, 0.0500) },
		{ Nom = "Cuve_Corps", Segment = "Cuve", Triangles = 2528, Centre = Vector3.new(0.0000, 7.6343, 0.0085), Taille = Vector3.new(11.8000, 15.3314, 14.6664), Envoi = Vector3.new(288.0000, 7.6343, 0.0085) },
		{ Nom = "Cuve_Lumiere", Segment = "Cuve", Triangles = 92, Centre = Vector3.new(0.0000, 8.4000, -0.0000), Taille = Vector3.new(10.6000, 3.4000, 10.6000), Envoi = Vector3.new(288.0000, 8.4000, -0.0000) },
		{ Nom = "Etagere_Corps", Segment = "Etagere", Triangles = 2452, Centre = Vector3.new(0.0000, 4.5250, -0.0000), Taille = Vector3.new(14.2000, 9.0500, 4.2000), Envoi = Vector3.new(24.0000, 4.5250, -77.8800) },
		{ Nom = "Etagere_Lumiere", Segment = "Etagere", Triangles = 208, Centre = Vector3.new(-1.1000, 4.1250, -0.0000), Taille = Vector3.new(11.0600, 4.1500, 2.0084), Envoi = Vector3.new(22.9000, 4.1250, -77.8800) },
		{ Nom = "Armoire_Corps", Segment = "Armoire", Triangles = 940, Centre = Vector3.new(0.0000, 6.0575, -0.0750), Taille = Vector3.new(9.2000, 12.1151, 3.5500), Envoi = Vector3.new(90.0000, 6.0575, -77.9550) },
		{ Nom = "Armoire_Lumiere", Segment = "Armoire", Triangles = 36, Centre = Vector3.new(-0.2000, 6.8000, -1.5800), Taille = Vector3.new(7.2000, 1.2000, 0.1600), Envoi = Vector3.new(89.8000, 6.8000, -79.4600) },
		{ Nom = "Poste_Corps", Segment = "Poste", Triangles = 1080, Centre = Vector3.new(0.0000, 7.0000, -0.0000), Taille = Vector3.new(15.8514, 14.0000, 12.0000), Envoi = Vector3.new(156.0000, 7.0000, -77.8800) },
		{ Nom = "Poste_Lumiere", Segment = "Poste", Triangles = 40, Centre = Vector3.new(0.0000, 9.6500, -0.0000), Taille = Vector3.new(13.8000, 9.5000, 9.8000), Envoi = Vector3.new(156.0000, 9.6500, -77.8800) },
		{ Nom = "Palette_Corps", Segment = "Palette", Triangles = 960, Centre = Vector3.new(0.0000, 3.5000, -0.0000), Taille = Vector3.new(9.1200, 7.0000, 9.2000), Envoi = Vector3.new(222.0000, 3.5000, -77.8800) },
		{ Nom = "Palette_Lumiere", Segment = "Palette", Triangles = 48, Centre = Vector3.new(0.0500, 3.7500, -0.0000), Taille = Vector3.new(5.9000, 1.3000, 8.7600), Envoi = Vector3.new(222.0500, 3.7500, -77.8800) },
		{ Nom = "Ferme_Corps", Segment = "Ferme", Triangles = 1036, Centre = Vector3.new(0.0000, 3.6899, -0.0000), Taille = Vector3.new(60.0000, 10.5799, 4.6728), Envoi = Vector3.new(288.0000, 3.6899, -77.8800) },
		{ Nom = "Ferme_Lumiere", Segment = "Ferme", Triangles = 24, Centre = Vector3.new(0.0000, -1.6850, -0.0000), Taille = Vector3.new(42.2000, 0.2700, 4.0000), Envoi = Vector3.new(288.0000, -1.6850, -77.8800) },
		{ Nom = "Berceau_Corps", Segment = "Berceau", Triangles = 972, Centre = Vector3.new(0.0000, 7.1592, -0.0000), Taille = Vector3.new(8.0186, 14.4816, 8.0186), Envoi = Vector3.new(24.0000, 7.1592, -155.7600) },
		{ Nom = "Berceau_Lumiere", Segment = "Berceau", Triangles = 124, Centre = Vector3.new(0.0000, 9.6000, -0.0000), Taille = Vector3.new(3.7400, 0.4000, 3.7400), Envoi = Vector3.new(24.0000, 9.6000, -155.7600) },
		{ Nom = "Ebauche_Corps", Segment = "Ebauche", Triangles = 812, Centre = Vector3.new(0.0000, 1.6500, 0.3157), Taille = Vector3.new(4.6000, 3.3000, 7.2313), Envoi = Vector3.new(90.0000, 1.6500, -155.4443) },
		{ Nom = "Ebauche_Lumiere", Segment = "Ebauche", Triangles = 44, Centre = Vector3.new(0.0000, 3.2500, 0.3000), Taille = Vector3.new(1.2400, 0.3000, 1.2400), Envoi = Vector3.new(90.0000, 3.2500, -155.4600) },
		{ Nom = "Latte_Corps", Segment = "Latte", Triangles = 36, Centre = Vector3.new(0.0000, 0.0800, -1.1200), Taille = Vector3.new(9.0000, 0.1600, 2.7600), Envoi = Vector3.new(156.0000, 0.0800, -156.8800) },
	},
}
