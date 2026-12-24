--!strict
-- Écrit par tools/modeles/chassis.py : ne pas modifier à la main.
-- Centre et Taille : dans le repère du segment du robot qui porte la pièce. Envoi : place dans le fichier GLB. Axes : où se pose une
-- pièce mobile, faite autour de son propre axe (le manche : à droite).
return {
	Axes = {
		Queue = Vector3.new(3.3500, 6.0500, 2.3000),
		Dard = Vector3.new(0.0000, 2.4711, -4.5105),
		Volet0 = Vector3.new(0.0000, 6.1000, -2.6000),
		Volet1 = Vector3.new(1.9250, 6.1000, -1.9000),
		Volet2 = Vector3.new(2.6500, 6.1000, 0.1750),
		Volet3 = Vector3.new(2.8500, 6.1000, 2.4500),
	},
	Pieces = {
		{ Nom = "ScorpionTete_Corps", Segment = "ScorpionTete", Triangles = 3164, Centre = Vector3.new(0.0000, 6.7816, -1.5017), Taille = Vector3.new(6.5598, 2.3748, 7.7034), Envoi = Vector3.new(6.0000, 6.7816, -1.5017) },
		{ Nom = "ScorpionTete_Lumiere", Segment = "ScorpionTete", Triangles = 516, Centre = Vector3.new(0.0000, 7.2337, -2.2749), Taille = Vector3.new(3.6814, 0.4054, 2.1655), Envoi = Vector3.new(6.0000, 7.2337, -2.2749) },
		{ Nom = "ScorpionQueue_Corps", Segment = "ScorpionQueue", Triangles = 3796, Centre = Vector3.new(0.0000, 2.8539, -1.3508), Taille = Vector3.new(1.5500, 7.2343, 8.5457), Envoi = Vector3.new(19.0000, 2.8539, -1.3508) },
		{ Nom = "ScorpionQueue_Lumiere", Segment = "ScorpionQueue", Triangles = 356, Centre = Vector3.new(-0.0125, 3.0473, -0.9821), Taille = Vector3.new(1.3453, 5.4556, 6.3250), Envoi = Vector3.new(18.9875, 3.0473, -0.9821) },
		{ Nom = "ScorpionSocle_Corps", Segment = "ScorpionSocle", Triangles = 1768, Centre = Vector3.new(0.0000, 4.2849, -0.0437), Taille = Vector3.new(6.9118, 4.4465, 5.7882), Envoi = Vector3.new(32.0000, 4.2849, -0.0437) },
		{ Nom = "ScorpionCuisse_Corps", Segment = "ScorpionCuisse", Triangles = 728, Centre = Vector3.new(1.2111, -0.5639, -0.0000), Taille = Vector3.new(3.0851, 2.8380, 0.7750), Envoi = Vector3.new(46.2111, -0.5639, -0.0000) },
		{ Nom = "ScorpionTibia_Corps", Segment = "ScorpionTibia", Triangles = 808, Centre = Vector3.new(1.9132, -0.4587, 0.0100), Taille = Vector3.new(4.0399, 3.2733, 0.5815), Envoi = Vector3.new(59.9132, -0.4587, 0.0100) },
		{ Nom = "ScorpionTibia_Lumiere", Segment = "ScorpionTibia", Triangles = 160, Centre = Vector3.new(1.4845, 0.4462, 0.0100), Taille = Vector3.new(1.2855, 0.4052, 0.6200), Envoi = Vector3.new(59.4845, 0.4462, 0.0100) },
		{ Nom = "ScorpionGant_Corps", Segment = "ScorpionGant", Triangles = 516, Centre = Vector3.new(0.0000, 0.6625, -0.0000), Taille = Vector3.new(2.8136, 1.7750, 1.2750), Envoi = Vector3.new(6.0000, 0.6625, -15.0000) },
		{ Nom = "ScorpionExt_Corps", Segment = "ScorpionExt", Triangles = 732, Centre = Vector3.new(0.7671, -0.4941, 0.0062), Taille = Vector3.new(1.3400, 1.6083, 0.6875), Envoi = Vector3.new(19.7671, -0.4941, -14.9938) },
		{ Nom = "CrabeTete_Corps", Segment = "CrabeTete", Triangles = 3584, Centre = Vector3.new(0.0000, 7.9379, -0.7262), Taille = Vector3.new(7.0161, 3.6242, 4.2523), Envoi = Vector3.new(32.0000, 7.9379, -15.7262) },
		{ Nom = "CrabeTete_Lumiere", Segment = "CrabeTete", Triangles = 360, Centre = Vector3.new(0.0000, 7.9500, -2.2317), Taille = Vector3.new(4.7371, 3.3500, 0.5117), Envoi = Vector3.new(32.0000, 7.9500, -17.2317) },
		{ Nom = "CrabeVolet_Corps", Segment = "CrabeVolet", Triangles = 1472, Centre = Vector3.new(0.0000, 0.0223, -1.6376), Taille = Vector3.new(3.5405, 1.3653, 3.8353), Envoi = Vector3.new(45.0000, 0.0223, -16.6376) },
		{ Nom = "CrabeVolet_Lumiere", Segment = "CrabeVolet", Triangles = 28, Centre = Vector3.new(0.0000, 0.1769, -1.9338), Taille = Vector3.new(3.1000, 0.3725, 0.1450), Envoi = Vector3.new(45.0000, 0.1769, -16.9338) },
		{ Nom = "CrabeSocle_Corps", Segment = "CrabeSocle", Triangles = 2080, Centre = Vector3.new(0.0000, 4.4875, -0.2412), Taille = Vector3.new(6.4750, 3.4250, 6.1575), Envoi = Vector3.new(58.0000, 4.4875, -15.2412) },
		{ Nom = "CrabeSocle_Lumiere", Segment = "CrabeSocle", Triangles = 104, Centre = Vector3.new(0.0000, 4.0500, -3.1241), Taille = Vector3.new(2.2256, 0.1750, 0.3919), Envoi = Vector3.new(58.0000, 4.0500, -18.1241) },
		{ Nom = "CrabeCuisse_Corps", Segment = "CrabeCuisse", Triangles = 676, Centre = Vector3.new(0.7783, -0.6020, -0.0000), Taille = Vector3.new(2.3091, 2.9615, 1.1500), Envoi = Vector3.new(6.7783, -0.6020, -30.0000) },
		{ Nom = "CrabeTibia_Corps", Segment = "CrabeTibia", Triangles = 1114, Centre = Vector3.new(1.9157, -0.3357, 0.0110), Taille = Vector3.new(4.1702, 3.7749, 1.0282), Envoi = Vector3.new(20.9157, -0.3357, -29.9890) },
		{ Nom = "CrabeTibia_Lumiere", Segment = "CrabeTibia", Triangles = 280, Centre = Vector3.new(1.6000, 0.3000, -0.0000), Taille = Vector3.new(0.4924, 0.5000, 1.0900), Envoi = Vector3.new(20.6000, 0.3000, -30.0000) },
		{ Nom = "CrabeGant_Corps", Segment = "CrabeGant", Triangles = 904, Centre = Vector3.new(0.0000, 0.9750, -0.0000), Taille = Vector3.new(3.3308, 2.3500, 1.9750), Envoi = Vector3.new(32.0000, 0.9750, -30.0000) },
		{ Nom = "CrabeGant_Lumiere", Segment = "CrabeGant", Triangles = 88, Centre = Vector3.new(0.0000, 1.1250, -0.0000), Taille = Vector3.new(0.6954, 0.4000, 2.0500), Envoi = Vector3.new(32.0000, 1.1250, -30.0000) },
		{ Nom = "CrabeExt_Corps", Segment = "CrabeExt", Triangles = 764, Centre = Vector3.new(1.1286, -0.4894, -0.0000), Taille = Vector3.new(1.8643, 1.6563, 1.0462), Envoi = Vector3.new(46.1286, -0.4894, -30.0000) },
		{ Nom = "ScorpionInt_Corps", Segment = "ScorpionInt", Triangles = 732, Centre = Vector3.new(-0.7671, -0.4941, 0.0062), Taille = Vector3.new(1.3400, 1.6083, 0.6875), Envoi = Vector3.new(57.2329, -0.4941, -29.9938) },
		{ Nom = "CrabeInt_Corps", Segment = "CrabeInt", Triangles = 764, Centre = Vector3.new(-1.1286, -0.4894, -0.0000), Taille = Vector3.new(1.8643, 1.6563, 1.0462), Envoi = Vector3.new(4.8714, -0.4894, -45.0000) },
	},
}
