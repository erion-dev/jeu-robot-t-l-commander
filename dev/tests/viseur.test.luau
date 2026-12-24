--[[
	Viseur : le viseur d'avant n'a pas changé, chaque forme est centrée et tient dans son rayon, un code rend exactement le même viseur,
	et on lit l'identifiant d'une image dans tout ce qu'un joueur peut coller.
	  lune run dev/tests/viseur.test.luau [viseurs.json]    (le fichier sert à tools/viseurs.py --apercu)
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local load = require("./lib/load")
local Preferences = load("src/shared/Reglages/Preferences.luau")
local Viseur = load("src/shared/Reglages/Viseur.luau")

local function avec(x: any): any
	return Preferences.valider(x)
end

-- Le viseur de départ est celui que tout le monde avait : cercle de 26, point de 5.
local t = Viseur.tracer(Preferences.defaut())
assert(#t.Pieces == 2 and t.Pieces[1].Genre == "Cercle" and t.Pieces[1].Large == 26 and t.Pieces[2].Large == 5)
-- Croix d'avant : branches de 9 à 5 points du centre.
t = Viseur.tracer(avec({ ViseurForme = "Croix" }))
assert(#t.Pieces == 4 and math.abs(t.Pieces[1].X - 9.5) < 1e-6 and math.abs(t.Pieces[1].Large - 9) < 1e-6 and t.Pieces[1].Haut == 2)
-- Une sauvegarde d'avant, contour en oui ou non.
assert(avec({ ViseurContour = true }).ViseurContour == 1 and avec({ ViseurContour = false }).ViseurContour == 0)

local montres = {}
for _, forme in Preferences.Formes do
	for _, extra in { {}, { ViseurTaille = 300, ViseurEcart = 40, ViseurTrait = 10, ViseurLongueur = 30 }, { ViseurTaille = 50, ViseurEcart = 0, ViseurTrait = 1, ViseurLongueur = 2 }, { ViseurRotation = 35, ViseurPoint = 4 }, { ViseurHauteur = 150, ViseurRotation = 20 }, { ViseurHauteur = 50 } } do
		local x = table.clone(extra) :: any
		x.ViseurForme = forme
		local v = avec(x)
		local trace = Viseur.tracer(v)
		assert(#trace.Pieces >= 1 and #trace.Pieces <= 24, `{forme} : {#trace.Pieces} pièces`)
		local sx, sy = 0, 0
		for _, p in trace.Pieces do
			sx += p.X
			sy += p.Y
			assert(p.Large > 0 and p.Haut > 0 and p.X == p.X, `{forme} : pièce impossible`)
			local a = math.rad(p.Angle)
			for _, i in { -1, 1 } do
				for _, j in { -1, 1 } do
					local px, py = p.X, p.Y
					if p.Genre == "Barre" then
						px += math.cos(a) * i * p.Large / 2 - math.sin(a) * j * p.Haut / 2
						py += math.sin(a) * i * p.Large / 2 + math.cos(a) * j * p.Haut / 2
					else
						px += i * p.Large / 2 * 0.7
						py += j * p.Large / 2 * 0.7
					end
					assert(math.sqrt(px * px + py * py) <= trace.Rayon + 0.01, `{forme} : dépasse de son rayon`)
				end
			end
			local n = math.sqrt(p.VX ^ 2 + p.VY ^ 2)
			assert(n < 1e-6 or math.abs(n - 1) < 1e-6, `{forme} : il s'écarte de travers`)
			-- En s'écartant, un trait ne passe jamais par le centre.
			assert(n < 1e-6 or p.X * p.VX + p.Y * p.VY > -1e-6, `{forme} : une pièce rentre au lieu de sortir`)
		end
		if forme ~= "Te" and forme ~= "Chevron" and forme ~= "DoubleChevron" then
			assert(math.abs(sx) + math.abs(sy) < 1e-3 * #trace.Pieces * 100, `{forme} : pas centré ({sx}, {sy})`)
		end
	end
	table.insert(montres, { Nom = forme, Trace = Viseur.tracer(avec({ ViseurForme = forme })) })
end

-- Vignettes du menu : toujours la forme demandée, même quand une image est choisie, et elles tiennent dans leur case.
local image = avec({ ViseurAvecImage = true, ViseurImage = 4048495272 })
assert(image.ViseurAvecImage and Viseur.tracer(image).Image == 48 and #Viseur.tracer(image).Pieces == 0)
local grande = avec({ ViseurAvecImage = true, ViseurImage = 4048495272, ViseurImageTaille = 1000, ViseurTaille = 300, ViseurPoint = 4 })
assert(Viseur.tracer(grande).Image == 480 and Viseur.tracer(grande).Pieces[1].Large == 4)
for _, forme in Preferences.Formes do
	local vignette = Viseur.tracer(Viseur.depart(image), forme, 0.8)
	assert(vignette.Image == nil and #vignette.Pieces > 0 and vignette.Rayon <= 20, `{forme} : vignette de {vignette.Rayon}`)
end
for _, mauvaise in { 0, -5, 1.5, 0 / 0, math.huge, "123", 1e18, {} } :: { any } do
	local v = avec({ ViseurAvecImage = true, ViseurImage = mauvaise })
	assert(v.ViseurImage == 0 and not v.ViseurAvecImage, `image {mauvaise} acceptée`)
end

-- Codes : aller et retour exact, vieux code court accepté, n'importe quoi refusé, rien d'autre que le viseur ne change.
local hasard = Random and Random.new(3) or nil
local function tirer(a: number, b: number): number
	return if hasard then hasard:NextInteger(a, b) else math.random(a, b)
end
local moi = avec({ Souris = 2, Touches = { Grenade = { Clavier = "K", Manette = "" } } })
local vus = {}
for i = 1, 400 do
	local v = Viseur.hasard(moi, tirer)
	assert(v.Souris == 2 and v.Touches.Grenade.Clavier == "K", "le hasard change autre chose que le viseur")
	if i % 4 == 0 then
		v = avec((function()
			local x = table.clone(v)
			x.ViseurAvecImage, x.ViseurImage, x.ViseurImageCouleur = true, 130000000000000 + i, i % 8 == 0
			return x
		end)())
	end
	local code = Viseur.code(v)
	assert(#code < 140, `code trop long : {code}`)
	local lu = Viseur.lire(moi, "  " .. code:lower() .. " \n")
	assert(lu, `illisible : {code}`)
	for _, cle in Viseur.Cles do
		assert(lu[cle] == v[cle], `{code} : {cle} vaut {lu[cle]} au lieu de {v[cle]}`)
	end
	vus[v.ViseurForme] = true
	if i <= 15 then
		table.insert(montres, { Nom = "hasard", Trace = Viseur.tracer(v), Couleur = { Preferences.couleur(v) } })
	end
end
for _, forme in Preferences.Formes do
	assert(vus[forme], `{forme} ne sort jamais au hasard`)
end
assert(Viseur.lire(moi, "MR1.2.3.0").ViseurTaille == 100)
for _, faux in { "", "MR1", "MR1.", "MR1.a.b.c", "MR2.1.1.1", "bonjour", "MR1.1.1", "MR1." .. ("9"):rep(400) } do
	assert(Viseur.lire(moi, faux) == nil, `code accepté : {faux}`)
end
-- Étiré : un cercle devient plus haut que large, une branche s'allonge, rien ne s'écarte du centre.
t = Viseur.tracer(avec({ ViseurForme = "Croix", ViseurHauteur = 150 }))
assert(math.abs(t.Pieces[1].Large - 9) < 1e-6 and math.abs(t.Pieces[2].Large - 13.5) < 1e-6 and math.abs(t.Pieces[2].Y - 9.5 * 1.5) < 1e-6)
t = Viseur.tracer(avec({ ViseurForme = "Cercle", ViseurHauteur = 50 }))
assert(t.Pieces[1].Large == 26 and t.Pieces[1].Haut == 13)
-- Viseurs tout faits : tous valables tels quels, et rien d'autre ne change.
for i, m in Viseur.Modeles do
	local v = Viseur.modele(moi, i)
	assert(v.Souris == 2 and #Viseur.tracer(v).Pieces > 0)
	for cle, x in m.Valeurs do
		assert(v[cle] == x, `{m.Nom} : {cle} vaut {v[cle]}`)
	end
	table.insert(montres, { Nom = m.Nom, Trace = Viseur.tracer(v), Couleur = { Preferences.couleur(v) } })
end
-- Viseurs gardés : seulement des codes, et toujours trois places.
local gardes = avec({ ViseursGardes = { Viseur.code(moi), "bonjour", 5, "MR1.1.2" } }).ViseursGardes
assert(#gardes == 3 and gardes[1] == Viseur.code(moi) and gardes[2] == "" and gardes[3] == "" and #avec(nil).ViseursGardes == 3)
assert(Viseur.lire(moi, "MR1.99.99.99.-5.1000.0.0").ViseurForme == "Rond")

-- Couleur « Perso ».
for _, x in { { 0, 100, 100, 255, 0, 0 }, { 120, 100, 100, 0, 255, 0 }, { 240, 100, 100, 0, 0, 255 }, { 60, 100, 50, 128, 128, 0 }, { 200, 0, 100, 255, 255, 255 }, { 360, 100, 100, 255, 0, 0 } } do
	local r, g, b = Preferences.couleur(avec({ ViseurCouleur = "Perso", ViseurTeinte = x[1], ViseurVif = x[2], ViseurClair = x[3] }))
	assert(r == x[4] and g == x[5] and b == x[6], `teinte {x[1]} : {r} {g} {b}`)
end

-- Ce qu'un joueur peut coller.
for texte, id in {
	["4048495272"] = 4048495272, [" 4048495272 "] = 4048495272, ["rbxassetid://4048495272"] = 4048495272,
	["http://www.roblox.com/asset/?id=4048495272"] = 4048495272, ["https://create.roblox.com/store/asset/4048495272/Crosshair-2024"] = 4048495272,
	["https://www.roblox.com/library/4048495272/Crosshair"] = 4048495272, ["https://www.roblox.com/fr/catalog/4048495272"] = 4048495272,
	["https://create.roblox.com/store/asset/4048495272/Crosshair?assetType=Decal&keyword=123456"] = 4048495272,
	["https://create.roblox.com/dashboard/creations/store/4048495272/configure"] = 4048495272,
} do
	assert(Viseur.lireImage(texte) == id, `{texte} : {Viseur.lireImage(texte)}`)
end
for _, faux in { "", "croix", "0", "https://www.roblox.com/", "99999999999999999999" } do
	assert(Viseur.lireImage(faux) == nil, `image lue dans {faux}`)
end

if process.args[1] then
	fs.writeFile(process.args[1], serde.encode("json", montres))
end
print("viseur : OK")
