--!strict
-- Écrit par tools/modeles/abysse.py : ne pas modifier à la main.
-- Centre et Taille : dans le repère de la pièce, posée en Y = 0. Envoi : place dans le fichier GLB.
return {
	Pieces = {
		{ Nom = "Proue_Corps", Segment = "Proue", Triangles = 8176, Centre = Vector3.new(0.0142, 16.8114, -28.8849), Taille = Vector3.new(17.2348, 34.7772, 57.6303), Envoi = Vector3.new(24.0142, 16.8114, -28.8849) },
		{ Nom = "Proue_Lumiere", Segment = "Proue", Triangles = 624, Centre = Vector3.new(0.0000, 14.5000, -33.0750), Taille = Vector3.new(16.5400, 17.0000, 49.4500), Envoi = Vector3.new(24.0000, 14.5000, -33.0750) },
		{ Nom = "Poupe_Corps", Segment = "Poupe", Triangles = 7636, Centre = Vector3.new(-0.5037, 8.4044, 27.9270), Taille = Vector3.new(17.6952, 17.4966, 55.7461), Envoi = Vector3.new(93.4963, 8.4044, 27.9270) },
		{ Nom = "Poupe_Lumiere", Segment = "Poupe", Triangles = 552, Centre = Vector3.new(0.0000, 9.2250, 19.4500), Taille = Vector3.new(16.5400, 6.4500, 22.2000), Envoi = Vector3.new(94.0000, 9.2250, 19.4500) },
		{ Nom = "Baleine_Corps", Segment = "Baleine", Triangles = 2958, Centre = Vector3.new(0.0000, 0.4172, -1.3000), Taille = Vector3.new(39.0805, 15.4355, 56.6000), Envoi = Vector3.new(164.0000, 0.4172, -1.3000) },
		{ Nom = "Baleine_Lumiere", Segment = "Baleine", Triangles = 244, Centre = Vector3.new(0.0000, 3.1800, -2.4161), Taille = Vector3.new(14.3915, 8.1400, 34.8679), Envoi = Vector3.new(164.0000, 3.1800, -2.4161) },
		{ Nom = "Caudale_Corps", Segment = "Caudale", Triangles = 388, Centre = Vector3.new(0.0000, 0.0000, 5.8672), Taille = Vector3.new(21.0659, 2.3398, 14.1343), Envoi = Vector3.new(234.0000, 0.0000, 5.8672) },
		{ Nom = "Caudale_Lumiere", Segment = "Caudale", Triangles = 72, Centre = Vector3.new(0.0000, 0.0000, 8.2000), Taille = Vector3.new(7.0800, 0.8400, 0.6467), Envoi = Vector3.new(234.0000, 0.0000, 8.2000) },
		{ Nom = "Poisson_Corps", Segment = "Poisson", Triangles = 96, Centre = Vector3.new(0.0000, 0.1000, 0.1250), Taille = Vector3.new(0.8400, 1.9000, 3.2500), Envoi = Vector3.new(304.0000, 0.1000, 0.1250) },
		{ Nom = "Poisson_Lumiere", Segment = "Poisson", Triangles = 52, Centre = Vector3.new(0.0000, 0.1000, -0.4250), Taille = Vector3.new(0.8800, 0.2999, 1.1500), Envoi = Vector3.new(304.0000, 0.1000, -0.4250) },
		{ Nom = "Meduse_Corps", Segment = "Meduse", Triangles = 832, Centre = Vector3.new(0.0000, -2.5572, -0.0000), Taille = Vector3.new(8.9000, 13.3143, 8.9000), Envoi = Vector3.new(24.0000, -2.5572, -82.6000) },
		{ Nom = "Meduse_Lumiere", Segment = "Meduse", Triangles = 448, Centre = Vector3.new(0.0000, -3.8022, -0.0000), Taille = Vector3.new(7.3482, 11.4045, 7.3482), Envoi = Vector3.new(24.0000, -3.8022, -82.6000) },
		{ Nom = "Corail_Corps", Segment = "Corail", Triangles = 896, Centre = Vector3.new(0.5276, 4.3351, 0.3694), Taille = Vector3.new(8.4215, 8.6701, 7.4287), Envoi = Vector3.new(94.5276, 4.3351, -82.2306) },
		{ Nom = "Corail_Lumiere", Segment = "Corail", Triangles = 576, Centre = Vector3.new(0.5407, 7.1083, 0.3620), Taille = Vector3.new(8.9450, 3.6487, 7.7851), Envoi = Vector3.new(94.5407, 7.1083, -82.2380) },
		{ Nom = "Eventail_Corps", Segment = "Eventail", Triangles = 1080, Centre = Vector3.new(0.2403, 2.6784, -0.4142), Taille = Vector3.new(10.9359, 5.3569, 9.2434), Envoi = Vector3.new(164.2403, 2.6784, -83.0142) },
		{ Nom = "Eventail_Lumiere", Segment = "Eventail", Triangles = 192, Centre = Vector3.new(0.2000, 4.0500, -0.3000), Taille = Vector3.new(7.0000, 2.9000, 4.9196), Envoi = Vector3.new(164.2000, 4.0500, -82.9000) },
		{ Nom = "Algue_Corps", Segment = "Algue", Triangles = 642, Centre = Vector3.new(0.3036, 12.9891, -0.5284), Taille = Vector3.new(8.3005, 26.0265, 6.2273), Envoi = Vector3.new(234.3036, 12.9891, -83.1284) },
		{ Nom = "Algue_Lumiere", Segment = "Algue", Triangles = 288, Centre = Vector3.new(0.1037, 12.7291, -0.1081), Taille = Vector3.new(3.6259, 17.9068, 2.0470), Envoi = Vector3.new(234.1037, 12.7291, -82.7081) },
		{ Nom = "Roche_Corps", Segment = "Roche", Triangles = 600, Centre = Vector3.new(0.3812, 3.6169, 0.0735), Taille = Vector3.new(12.9209, 7.2338, 10.2421), Envoi = Vector3.new(304.3812, 3.6169, -82.5265) },
		{ Nom = "Aiguille_Corps", Segment = "Aiguille", Triangles = 1028, Centre = Vector3.new(0.6320, 14.8970, -0.5025), Taille = Vector3.new(14.3398, 31.2059, 12.7085), Envoi = Vector3.new(24.6320, 14.8970, -165.7025) },
		{ Nom = "Aiguille_Lumiere", Segment = "Aiguille", Triangles = 108, Centre = Vector3.new(0.7303, 21.0800, -1.8016), Taille = Vector3.new(9.4630, 18.9600, 5.6084), Envoi = Vector3.new(24.7303, 21.0800, -167.0016) },
		{ Nom = "Module_Corps", Segment = "Module", Triangles = 3532, Centre = Vector3.new(0.0000, 7.3000, -0.0000), Taille = Vector3.new(16.9645, 14.6000, 16.9645), Envoi = Vector3.new(94.0000, 7.3000, -165.2000) },
		{ Nom = "Module_Lumiere", Segment = "Module", Triangles = 540, Centre = Vector3.new(0.0000, 10.2000, -0.0000), Taille = Vector3.new(16.5861, 9.1000, 16.5861), Envoi = Vector3.new(94.0000, 10.2000, -165.2000) },
		{ Nom = "Arceau_Corps", Segment = "Arceau", Triangles = 616, Centre = Vector3.new(0.0000, 5.0455, -0.0000), Taille = Vector3.new(2.0000, 10.0909, 18.4000), Envoi = Vector3.new(164.0000, 5.0455, -165.2000) },
		{ Nom = "Arceau_Lumiere", Segment = "Arceau", Triangles = 72, Centre = Vector3.new(0.0000, 7.9736, -0.0000), Taille = Vector3.new(0.2400, 2.8529, 11.3137), Envoi = Vector3.new(164.0000, 7.9736, -165.2000) },
	},
}
