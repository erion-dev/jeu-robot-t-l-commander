--!strict
-- Écrit par tools/modeles/arachnide.py : ne pas modifier à la main.
-- Centre et Taille : dans le repère du segment (articulation à l'origine, X vers le pied).
-- Envoi : position de la pièce dans le fichier GLB.
return {
	Echelle = 1.25,
	HancheVersGenou = Vector2.new(0.3425, -2.0975),
	GenouVersCheville = Vector2.new(3.1250, -2.3250),
	HauteurPince = 0.7000,
	Pieces = {
		{ Nom = "D_Cuisse_Coque", Segment = "CuisseD", Triangles = 520, Centre = Vector3.new(0.5017, -0.3173, -0.0362), Taille = Vector3.new(2.1180, 2.0114, 0.4002), Envoi = Vector3.new(14.5017, -0.3173, -0.0362) },
		{ Nom = "G_Cuisse_Coque", Segment = "CuisseG", Triangles = 520, Centre = Vector3.new(0.5017, -0.3173, 0.0362), Taille = Vector3.new(2.1180, 2.0114, 0.4002), Envoi = Vector3.new(-13.4983, -0.3173, 0.0362) },
		{ Nom = "D_Cuisse_Noyau", Segment = "CuisseD", Triangles = 619, Centre = Vector3.new(0.3921, -1.0130, -0.0972), Taille = Vector3.new(1.5038, 2.7462, 0.8568), Envoi = Vector3.new(14.3921, -1.0130, -0.0972) },
		{ Nom = "G_Cuisse_Noyau", Segment = "CuisseG", Triangles = 619, Centre = Vector3.new(0.3921, -1.0130, 0.0972), Taille = Vector3.new(1.5038, 2.7462, 0.8568), Envoi = Vector3.new(-13.6079, -1.0130, 0.0972) },
		{ Nom = "D_Tibia_Coque", Segment = "TibiaD", Triangles = 254, Centre = Vector3.new(1.7661, -1.0715, -0.0323), Taille = Vector3.new(3.7135, 2.9624, 0.4285), Envoi = Vector3.new(15.7661, -1.0715, -8.0323) },
		{ Nom = "G_Tibia_Coque", Segment = "TibiaG", Triangles = 254, Centre = Vector3.new(1.7661, -1.0715, 0.0323), Taille = Vector3.new(3.7135, 2.9624, 0.4285), Envoi = Vector3.new(-12.2339, -1.0715, -7.9677) },
		{ Nom = "D_Tibia_Genou", Segment = "TibiaD", Triangles = 260, Centre = Vector3.new(0.0000, 0.0000, 0.0000), Taille = Vector3.new(0.6140, 0.6140, 0.3658), Envoi = Vector3.new(14.0000, 0.0000, -8.0000) },
		{ Nom = "G_Tibia_Genou", Segment = "TibiaG", Triangles = 260, Centre = Vector3.new(0.0000, 0.0000, -0.0000), Taille = Vector3.new(0.6140, 0.6140, 0.3658), Envoi = Vector3.new(-14.0000, 0.0000, -8.0000) },
		{ Nom = "D_Tibia_Lumiere", Segment = "TibiaD", Triangles = 220, Centre = Vector3.new(1.8100, -1.1212, 0.1085), Taille = Vector3.new(0.5682, 0.5642, 0.2023), Envoi = Vector3.new(15.8100, -1.1212, -7.8915) },
		{ Nom = "G_Tibia_Lumiere", Segment = "TibiaG", Triangles = 220, Centre = Vector3.new(1.8100, -1.1212, -0.1085), Taille = Vector3.new(0.5682, 0.5642, 0.2023), Envoi = Vector3.new(-12.1900, -1.1212, -8.1085) },
		{ Nom = "D_Pince", Segment = "PinceD", Triangles = 272, Centre = Vector3.new(-0.0038, -0.2893, 0.0274), Taille = Vector3.new(0.9075, 0.8098, 0.3282), Envoi = Vector3.new(13.9962, -0.2893, -15.9726) },
		{ Nom = "G_Pince", Segment = "PinceG", Triangles = 272, Centre = Vector3.new(-0.0038, -0.2893, -0.0274), Taille = Vector3.new(0.9075, 0.8098, 0.3282), Envoi = Vector3.new(-14.0038, -0.2893, -16.0274) },
		{ Nom = "Corps_Coque", Segment = "Corps", Triangles = 4200, Centre = Vector3.new(0.0000, 4.2025, -0.0000), Taille = Vector3.new(5.9636, 3.0565, 5.0889), Envoi = Vector3.new(0.0000, 4.2025, -0.0000) },
		{ Nom = "Corps_Cables", Segment = "Corps", Triangles = 1300, Centre = Vector3.new(-0.0591, 3.1896, 0.6285), Taille = Vector3.new(4.0472, 2.2088, 4.7142), Envoi = Vector3.new(-0.0591, 3.1896, 0.6285) },
		{ Nom = "Tete_Coque", Segment = "Tete", Triangles = 8960, Centre = Vector3.new(0.0000, 8.3729, -2.1976), Taille = Vector3.new(7.2784, 5.6265, 10.8014), Envoi = Vector3.new(0.0000, 8.3729, -2.1976) },
		{ Nom = "Tete_Phares", Segment = "Tete", Triangles = 2396, Centre = Vector3.new(0.0000, 7.7521, -2.5504), Taille = Vector3.new(4.8426, 0.9749, 1.8421), Envoi = Vector3.new(0.0000, 7.7521, -2.5504) },
		{ Nom = "Tete_Lumiere", Segment = "Tete", Triangles = 256, Centre = Vector3.new(0.0000, 7.6727, -2.6366), Taille = Vector3.new(4.5451, 0.2623, 0.7047), Envoi = Vector3.new(0.0000, 7.6727, -2.6366) },
		{ Nom = "Tete_Cou", Segment = "Tete", Triangles = 1700, Centre = Vector3.new(0.0000, 6.5640, 0.1188), Taille = Vector3.new(3.7832, 1.8768, 2.6822), Envoi = Vector3.new(0.0000, 6.5640, 0.1188) },
	},
}
