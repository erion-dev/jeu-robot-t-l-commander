--!strict
-- Écrit par tools/modeles/gare.py : ne pas modifier à la main.
-- Centre et Taille : dans le repère de la pièce, posée en Y = 0. Envoi : place dans le fichier GLB.
return {
	Pieces = {
		{ Nom = "Motrice_Corps", Segment = "Motrice", Triangles = 2608, Centre = Vector3.new(0.0000, 4.9000, 15.4282), Taille = Vector3.new(7.9600, 9.8000, 33.9437), Envoi = Vector3.new(24.0000, 4.9000, 15.4282) },
		{ Nom = "Motrice_Lumiere", Segment = "Motrice", Triangles = 316, Centre = Vector3.new(0.0000, 5.2700, 14.8400), Taille = Vector3.new(7.9800, 4.8600, 30.7200), Envoi = Vector3.new(24.0000, 5.2700, 14.8400) },
		{ Nom = "Voiture_Corps", Segment = "Voiture", Triangles = 2132, Centre = Vector3.new(0.0000, 4.8000, -0.0000), Taille = Vector3.new(7.9600, 9.6000, 32.8000), Envoi = Vector3.new(92.0000, 4.8000, -0.0000) },
		{ Nom = "Voiture_Lumiere", Segment = "Voiture", Triangles = 240, Centre = Vector3.new(0.0000, 5.3000, -0.0000), Taille = Vector3.new(7.9800, 2.0000, 29.4000), Envoi = Vector3.new(92.0000, 5.3000, -0.0000) },
		{ Nom = "Colonne_Corps", Segment = "Colonne", Triangles = 1004, Centre = Vector3.new(0.0000, 12.0000, -0.0000), Taille = Vector3.new(10.8000, 24.0000, 10.8000), Envoi = Vector3.new(160.0000, 12.0000, -0.0000) },
		{ Nom = "Colonne_Lumiere", Segment = "Colonne", Triangles = 48, Centre = Vector3.new(0.0000, 13.6000, -0.0000), Taille = Vector3.new(4.0800, 2.0000, 4.0800), Envoi = Vector3.new(160.0000, 13.6000, -0.0000) },
		{ Nom = "Arche_Corps", Segment = "Arche", Triangles = 704, Centre = Vector3.new(0.0000, 13.5967, -0.0000), Taille = Vector3.new(64.3815, 27.1934, 2.2000), Envoi = Vector3.new(228.0000, 13.5967, -0.0000) },
		{ Nom = "Arche_Lumiere", Segment = "Arche", Triangles = 96, Centre = Vector3.new(-0.2882, 12.5000, -0.0000), Taille = Vector3.new(59.4236, 25.0000, 0.6000), Envoi = Vector3.new(227.7118, 12.5000, -0.0000) },
		{ Nom = "Tunnel_Corps", Segment = "Tunnel", Triangles = 1276, Centre = Vector3.new(0.0000, 8.3000, -0.0500), Taille = Vector3.new(18.6000, 16.6000, 3.3000), Envoi = Vector3.new(296.0000, 8.3000, -0.0500) },
		{ Nom = "Tunnel_Lumiere", Segment = "Tunnel", Triangles = 12, Centre = Vector3.new(0.0000, 15.0000, -1.7100), Taille = Vector3.new(6.8000, 1.2000, 0.2200), Envoi = Vector3.new(296.0000, 15.0000, -1.7100) },
		{ Nom = "Feu_Corps", Segment = "Feu", Triangles = 424, Centre = Vector3.new(0.0000, 4.8500, -0.2269), Taille = Vector3.new(2.6000, 9.7000, 2.5462), Envoi = Vector3.new(24.0000, 4.8500, -80.4669) },
		{ Nom = "Feu_Lumiere", Segment = "Feu", Triangles = 104, Centre = Vector3.new(0.0000, 7.5000, -0.5600), Taille = Vector3.new(1.3649, 3.2000, 0.3200), Envoi = Vector3.new(24.0000, 7.5000, -80.8000) },
		{ Nom = "Portillons_Corps", Segment = "Portillons", Triangles = 724, Centre = Vector3.new(0.0000, 2.4000, -0.0600), Taille = Vector3.new(12.0000, 4.8000, 2.7200), Envoi = Vector3.new(92.0000, 2.4000, -80.3000) },
		{ Nom = "Portillons_Lumiere", Segment = "Portillons", Triangles = 96, Centre = Vector3.new(0.0000, 3.7500, -0.0000), Taille = Vector3.new(11.2000, 0.4000, 2.7200), Envoi = Vector3.new(92.0000, 3.7500, -80.2400) },
		{ Nom = "Distributeur_Corps", Segment = "Distributeur", Triangles = 272, Centre = Vector3.new(0.0000, 3.5000, -0.0700), Taille = Vector3.new(5.2000, 7.0000, 3.5400), Envoi = Vector3.new(160.0000, 3.5000, -80.3100) },
		{ Nom = "Distributeur_Lumiere", Segment = "Distributeur", Triangles = 24, Centre = Vector3.new(0.0000, 5.0000, -1.5000), Taille = Vector3.new(4.2000, 3.6000, 0.6000), Envoi = Vector3.new(160.0000, 5.0000, -81.7400) },
		{ Nom = "Banc_Corps", Segment = "Banc", Triangles = 308, Centre = Vector3.new(0.0000, 1.2000, 0.1659), Taille = Vector3.new(8.8000, 2.4000, 2.5318), Envoi = Vector3.new(228.0000, 1.2000, -80.0741) },
		{ Nom = "Horloge_Corps", Segment = "Horloge", Triangles = 2120, Centre = Vector3.new(0.0000, 7.2000, -0.0000), Taille = Vector3.new(10.6000, 15.6000, 10.6000), Envoi = Vector3.new(296.0000, 7.2000, -80.2400) },
		{ Nom = "Horloge_Lumiere", Segment = "Horloge", Triangles = 496, Centre = Vector3.new(0.0000, 6.0000, -0.0000), Taille = Vector3.new(9.9000, 7.5000, 9.9000), Envoi = Vector3.new(296.0000, 6.0000, -80.2400) },
		{ Nom = "Kiosque_Corps", Segment = "Kiosque", Triangles = 612, Centre = Vector3.new(0.0000, 6.5000, -0.0000), Taille = Vector3.new(14.1200, 13.0000, 14.1200), Envoi = Vector3.new(24.0000, 6.5000, -160.4800) },
		{ Nom = "Kiosque_Lumiere", Segment = "Kiosque", Triangles = 132, Centre = Vector3.new(0.0000, 9.3500, -0.0000), Taille = Vector3.new(10.3084, 8.3000, 10.3084), Envoi = Vector3.new(24.0000, 9.3500, -160.4800) },
		{ Nom = "Tableau_Corps", Segment = "Tableau", Triangles = 128, Centre = Vector3.new(0.0000, 6.0000, -0.0000), Taille = Vector3.new(14.2000, 12.0000, 1.6000), Envoi = Vector3.new(92.0000, 6.0000, -160.4800) },
		{ Nom = "Tableau_Lumiere", Segment = "Tableau", Triangles = 288, Centre = Vector3.new(-0.0500, 2.1750, -0.0000), Taille = Vector3.new(12.7000, 3.3500, 1.5600), Envoi = Vector3.new(91.9500, 2.1750, -160.4800) },
	},
}
