--[[
	Réglages du joueur : n'importe quelle sauvegarde redevient correcte, une touche ne sert qu'à une action, la sensibilité
	agrandit ou réduit le mouvement de la vue sans jamais la retourner.
	  lune run dev/tests/reglages.test.luau
]]

local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local load = require("./lib/load")
local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local Preferences = load("src/shared/Reglages/Preferences.luau")
local Regard = load("src/shared/Reglages/Regard.luau")

local function pareil(a: any, b: any): boolean
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	for k, x in a do
		if not pareil(x, b[k]) then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end

-- Les touches de départ sont toutes permises et toutes différentes.
local depart = Preferences.defaut()
local vues = {}
for _, a in Preferences.Actions do
	for _, appareil in { "Clavier", "Manette" } do
		local t = a[appareil]
		assert(t == "" or Preferences.permise(appareil, t), `{a.Cle} : {t} interdite`)
		assert(t == "" or not vues[t], `{t} sert deux fois`)
		vues[t] = true
		assert(depart.Touches[a.Cle][appareil] == t)
	end
end
for _, t in { "W", "A", "S", "D", "Up", "Escape", "Tab", "Slash", "F11", "Unknown", "", "ButtonA" } do
	assert(not Preferences.permise("Clavier", t), `{t} devrait être refusée`)
end
for cle, r in Preferences.Nombres do
	assert(depart[cle] == r.Defaut, `{cle} : le départ {r.Defaut} n'est pas sur un cran`)
end

-- Tout ce qui arrive de travers redevient correct, et valider deux fois ne change plus rien.
local cas: { any } = {
	false, 12, "x", {}, { Touches = 3 }, { Touches = { Frapper = 3, Laser = { Clavier = {}, Manette = 4 } } },
	{ Souris = 0 / 0, Stick = math.huge, Doigt = -5, Champ = "70", Secousses = 33.333, Inverse = 1, ViseurForme = "Fusée", ViseurCouleur = {} },
	{ Touches = { Laser = { Clavier = "F", Manette = "ButtonA" }, Bloquer = { Clavier = "F", Manette = "ButtonA" }, Inconnue = { Clavier = "K" } } },
	{ Touches = { Frapper = { Clavier = "Escape", Manette = "" }, Grenade = { Clavier = "MouseButton1", Manette = "DPadUp" } } },
}
for i, x in cas do
	local v = Preferences.valider(x)
	assert(pareil(v, Preferences.valider(v)), `cas {i} : pas stable`)
	assert(pareil(v, serde.decode("json", serde.encode("json", v))), `cas {i} : ne se sauvegarde pas`)
	assert(v.Touches.Inconnue == nil)
	for cle, r in Preferences.Nombres do
		assert(v[cle] >= r.Min and v[cle] <= r.Max, `cas {i} : {cle} = {v[cle]}`)
	end
	for _, appareil in { "Clavier", "Manette" } do
		local prises = {}
		for _, a in Preferences.Actions do
			local t = v.Touches[a.Cle][appareil]
			assert(t == "" or not prises[t], `cas {i} : {t} sert deux fois`)
			prises[t] = true
		end
	end
end
assert(Preferences.valider(cas[8]).Touches.Laser.Clavier == "F")
assert(Preferences.valider(cas[9]).Touches.Frapper.Clavier == "", "MouseButton1 est pris par la grenade : frapper n'a plus de touche")

-- Une sauvegarde d'avant la course : le dash quitte Maj et R1, qui servent à courir ; une touche choisie par le joueur reste.
do
	local function relire(changer: (any) -> ())
		local vieux: any = serde.decode("json", serde.encode("json", Preferences.defaut()))
		vieux.Touches.Sprint = nil
		vieux.Touches.Dash = { Clavier = "LeftShift", Manette = "ButtonR1" }
		changer(vieux.Touches)
		local t = Preferences.valider(vieux).Touches
		return { t.Dash.Clavier, t.Dash.Manette, t.Sprint.Clavier, t.Sprint.Manette }
	end
	assert(pareil(relire(function() end), { "Q", "ButtonB", "LeftShift", "ButtonR1" }))
	assert(pareil(relire(function(t) t.Dash.Clavier = "V" end), { "V", "ButtonB", "LeftShift", "ButtonR1" }))
	assert(pareil(relire(function(t) t.Grenade.Clavier = "Q" end), { "LeftShift", "ButtonB", "", "ButtonR1" }))
	-- Déjà la nouvelle version : le joueur peut remettre le dash sur Maj.
	local neuf = Preferences.defaut()
	assert(Preferences.assigner(neuf, "Dash", "Clavier", "LeftShift"))
	local t = Preferences.valider(neuf).Touches
	assert(t.Dash.Clavier == "LeftShift" and t.Sprint.Clavier == "Q")
end

-- Changer une touche : échange avec l'action qui l'avait.
local v = Preferences.defaut()
local ok, autre = Preferences.assigner(v, "Grenade", "Clavier", "F")
assert(ok and autre == "Bloquer" and v.Touches.Grenade.Clavier == "F" and v.Touches.Bloquer.Clavier == "T")
assert(Preferences.assigner(v, "Grenade", "Clavier", "K") and v.Touches.Grenade.Clavier == "K")
assert(not Preferences.assigner(v, "Grenade", "Clavier", "W") and v.Touches.Grenade.Clavier == "K")
assert(not Preferences.assigner(v, "Rien", "Clavier", "K"))
assert(pareil(v, Preferences.valider(v)))

-- Sensibilité.
local function vers(lacet: number, site: number)
	return Vector3.new(-math.sin(lacet) * math.cos(site), math.sin(site), -math.cos(lacet) * math.cos(site))
end
for _ = 1, 500 do
	local l, s = math.random() * 6.28, math.random() * 2 - 1
	local dl, ds = math.random() * 0.2 - 0.1, math.random() * 0.2 - 0.1
	local f = 0.2 + math.random() * 2.8
	local inverse = math.random() < 0.5
	local lacet, site = Regard.ajuster(vers(l, s), vers(l + dl, s + ds), f, inverse)
	assert(math.abs(math.sin((lacet - l - dl * f) / 2)) < 1e-4, "lacet")
	assert(math.abs(site - math.clamp(s + ds * f * (if inverse then -1 else 1), -math.rad(80), math.rad(80))) < 1e-3, "site")
end
local _, haut = Regard.ajuster(vers(0, 1.3), vers(0, 1.38), 3, false)
assert(haut <= math.rad(80) + 1e-6, "la vue passe par-dessus la tête")

-- Le viseur n'est jamais dans le robot : à toutes les hauteurs de regard et à toutes les distances, la tête, le canon et le corps
-- restent sous le centre de l'écran, vus de la caméra, avec de la place pour le plus grand viseur ordinaire.
local Plan = load("src/shared/Cartes/Plan.luau")
local Fiche = load("src/shared/Robots/ArachnideFiche.luau")
local Arachnide = load("src/shared/Robots/Arachnide.luau")
local Taille = load("src/shared/Robots/Taille.luau")
local Crete = load("src/shared/Robots/BossFiche.luau").Axes.Crete
local pire, pireGeant = math.huge, math.huge
for degres = -80, 80, 5 do
	local s = math.rad(degres)
	local c = Plan.carte("Essai", "", "", Vector3.zero, { Rayon = 10 }, 10, 10)
	Plan.robot(c, CFrame.new(), 1, { Site = s })
	local regard = CFrame.fromOrientation(s, 0, 0)
	for _, recul in { 16, 24, 34 } do
		-- Le géant : la pointe de ses lames, la plus haute de ses pièces.
		local k, loin = Taille.Boss, Taille.recul(Taille.Boss)
		local centre = Regard.point(Vector3.zero, regard.LookVector, recul * loin, k, loin)
		local lame = Crete * k - (centre - regard.LookVector * recul * loin)
		if lame:Dot(regard.LookVector) > 0.5 then
			pireGeant = math.min(pireGeant, -lame:Dot(regard.UpVector) / lame:Dot(regard.LookVector))
		end
		local point = Regard.point(Vector3.zero, regard.LookVector, recul)
		local camera = point - regard.LookVector * recul
		for _, x in c.Robots[1].Segments do
			for _, piece in Fiche.Pieces do
				if piece.Segment == x.Segment and not x.Segment:find("Pince") then
					for i = 0, 7 do
						local coin = piece.Centre + piece.Taille * Vector3.new(i % 2 - 0.5, i // 2 % 2 - 0.5, i // 4 - 0.5) * 0.92
						local p = x.Cadre * (if x.Segment == "Tete" then Arachnide.ReduireTete(coin) else coin) - camera
						local devant = p:Dot(regard.LookVector)
						if devant > 0.5 then
							pire = math.min(pire, -p:Dot(regard.UpVector) / devant)
						end
					end
				end
			end
		end
	end
end
-- À 70 degrés de champ de vision, l'écran monte à 0,7 : 0,04 fait 31 points sur un écran de 1080.
assert(pire > 0.04, `le robot monte jusqu'au viseur ({pire})`)
assert(pireGeant > 0.03, `les lames du géant montent jusqu'au viseur ({pireGeant})`)
print(`viseur : le robot reste au moins {math.floor(pire / 0.7 * 540)} points sous le centre (écran de 1080)`)

print("reglages : OK")
