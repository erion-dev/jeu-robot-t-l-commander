"""Fabrique les sons du combat par calcul (aucun son emprunté) : assets/sons/<Nom>.ogg.
  python3 tools/sons.py, puis python3 tools/envoyer_modele.py --sons"""
import os, subprocess
import numpy as np

F = 44100
DOSSIER = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "sons")
rng = np.random.default_rng(7)


def temps(d):
    return np.arange(int(F * d)) / F


def filtre(x, bas, haut):
    s = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / F)
    s *= 1 / (1 + (bas / np.maximum(f, 1)) ** 4) / (1 + (f / haut) ** 4)
    return np.fft.irfft(s, len(x))


def souffle(t, bas, haut, chute, attaque=0.002):
    x = filtre(rng.normal(size=len(t)), bas, haut)
    return x / np.abs(x).max() * np.exp(-t / chute) * np.minimum(t / attaque, 1)


def glisse(t, f0, f1, vitesse, chute):
    f = f1 + (f0 - f1) * np.exp(-t / vitesse)
    return np.sin(2 * np.pi * np.cumsum(f) / F) * np.exp(-t / chute)


def metal(t, base, chute):
    return sum(np.sin(2 * np.pi * base * r * t + i) * np.exp(-t / (chute / (1 + i * 0.5))) / (1 + i * 0.6)
               for i, r in enumerate((1, 1.48, 2.09, 2.76, 3.91, 5.43)))


def enregistrer(nom, x, boucle=False):
    x = np.tanh(x * 1.6)
    x = x / np.abs(x).max() * 0.85
    n = int(F * 0.02)
    if not boucle:
        x[-n:] *= np.linspace(1, 0, n)
    os.makedirs(DOSSIER, exist_ok=True)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(F), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "5", os.path.join(DOSSIER, nom + ".ogg")],
                   input=x.astype(np.float32).tobytes(), check=True)


t = temps(0.9)
enregistrer("Tir", glisse(t, 190, 42, 0.05, 0.22) + 0.7 * souffle(t, 200, 5000, 0.07) + 0.25 * glisse(t, 1500, 200, 0.05, 0.09))
t = temps(0.6)
enregistrer("Impact", 0.6 * metal(t, 310, 0.16) + 0.8 * souffle(t, 300, 7000, 0.04) + 0.6 * glisse(t, 160, 60, 0.03, 0.08))
t = temps(1.3)  # tôle déchirée : rafale de petits craquements, puis chute métallique
craque = souffle(t, 700, 9000, 0.3) * (rng.random(len(t) // 400 + 1).repeat(400)[: len(t)] ** 2)
enregistrer("Arrache", 1.3 * craque + 0.5 * metal(t, 170, 0.4) + 0.6 * glisse(t, 120, 45, 0.08, 0.2))
t = temps(2.2)
enregistrer("Explosion", glisse(t, 110, 28, 0.15, 0.55) + 0.9 * souffle(t, 30, 900, 0.5) + 0.5 * souffle(t, 400, 6000, 0.12) + 0.12 * metal(t, 130, 0.7))
t = temps(0.32)  # un coup de rafale
enregistrer("Rafale", glisse(t, 1700, 260, 0.05, 0.07) + 0.5 * glisse(t, 260, 70, 0.04, 0.09) + 0.35 * souffle(t, 900, 7000, 0.03))
t = temps(0.5)  # le canon chauffe : monte
monte = np.sin(2 * np.pi * np.cumsum(180 + 1100 * (t / 0.5) ** 2) / F)
enregistrer("Charge", (monte + 0.4 * np.sin(2 * np.pi * np.cumsum(361 + 2210 * (t / 0.5) ** 2) / F)) * (t / 0.5) ** 1.3)
t = temps(1.9)  # rayon continu : bourdonnement qui vibre
bourdon = sum(np.sin(2 * np.pi * f * t + 1.5 * np.sin(2 * np.pi * 23 * t)) / (i + 1) for i, f in enumerate((110, 221, 442, 1320)))
enregistrer("Rayon", (bourdon + 0.25 * filtre(rng.normal(size=len(t)), 1200, 8000)) * np.minimum(t / 0.05, 1) * np.minimum((1.9 - t) / 0.2, 1))
t = temps(0.55)
enregistrer("Dash", souffle(t, 250, 4500, 0.16, 0.03) + 0.5 * glisse(t, 320, 70, 0.12, 0.16))
t = temps(1.5)  # turbos, en boucle : la fin est fondue dans le début
x = filtre(rng.normal(size=len(t)), 60, 1300); x = x / np.abs(x).max() + 0.25 * np.sin(2 * np.pi * 74 * t)
n = int(F * 0.5); k = np.linspace(0, 1, n); x[:n] = x[:n] * np.sqrt(k) + x[-n:] * np.sqrt(1 - k)
enregistrer("Turbo", x[:-n], boucle=True)
t = temps(1.1)
enregistrer("Ecrase", 1.2 * glisse(t, 95, 26, 0.09, 0.3) + 0.7 * souffle(t, 60, 2200, 0.16) + 0.3 * metal(t, 150, 0.35))
t = temps(1.0)  # série de destructions : trois notes qui montent
enregistrer("Serie", sum((np.sin(2 * np.pi * f * (t - d)) + 0.35 * np.sin(4 * np.pi * f * (t - d))) * np.exp(-(t - d) / 0.25) * (t >= d)
                         for f, d in ((523, 0), (659, 0.09), (1046, 0.18))) * 0.6)
t = temps(3.4)  # grenade : claquement, très grave, long roulement
enregistrer("Grenade", 1.4 * glisse(t, 95, 21, 0.22, 1.0) + 0.9 * souffle(t, 700, 9000, 0.06) + 1.1 * souffle(t, 25, 600, 1.0) + 0.35 * souffle(t, 200, 3000, 0.45))
t = temps(0.6)  # laser sur du métal : claquement sec, tôle qui sonne, grésillement qui retombe
gresille = souffle(t, 2500, 11000, 0.16) * (rng.random(len(t) // 180 + 1).repeat(180)[: len(t)] ** 1.5)
enregistrer("LaserTouche", 1.1 * glisse(t, 900, 70, 0.025, 0.1) + 0.55 * metal(t, 540, 0.12) + 0.8 * souffle(t, 600, 9000, 0.03) + 0.8 * gresille)
t = temps(0.12)  # notre coup porte : petit clic
enregistrer("Marque", glisse(t, 2300, 1500, 0.012, 0.022) + 0.35 * souffle(t, 3000, 12000, 0.008))
t = temps(0.55)  # épée : souffle vibrant
enregistrer("Lame", souffle(t, 700, 5200, 0.12, 0.06) + 0.7 * glisse(t, 620, 210, 0.12, 0.16) * (1 + 0.5 * np.sin(2 * np.pi * 38 * t)) * np.minimum(t / 0.05, 1))
t = temps(0.6)  # masse, hache : grand souffle grave
enregistrer("Fauche", souffle(t, 120, 1700, 0.15, 0.09) + 0.4 * glisse(t, 170, 60, 0.15, 0.18) * np.minimum(t / 0.08, 1))
t = temps(1.0)  # lame de plasma qui part
enregistrer("Plasma", glisse(t, 1500, 130, 0.09, 0.3) + 0.6 * glisse(t, 420, 55, 0.12, 0.35) + 0.6 * souffle(t, 500, 8000, 0.14, 0.01))
t = temps(0.9)  # patte remise : verrou, puis soudure
soude = souffle(t, 1800, 9000, 0.3, 0.05) * (rng.random(len(t) // 260 + 1).repeat(260)[: len(t)] ** 1.2)
enregistrer("Soudure", 0.8 * metal(t, 240, 0.12) + 0.9 * glisse(t, 180, 60, 0.03, 0.09) + 1.0 * soude)
t = temps(1.2)  # bouclier brisé : claquement, verre qui tombe en morceaux, énergie qui s'effondre
verre = sum(np.sin(2 * np.pi * f * (t - d)) * np.exp(-np.maximum(t - d, 0) / 0.07) * (t >= d) * k
            for f, d, k in zip(rng.uniform(1700, 6200, 26), rng.uniform(0, 0.55, 26) ** 1.4, rng.uniform(0.2, 0.7, 26)))
enregistrer("Brise", 1.2 * glisse(t, 1300, 60, 0.06, 0.22) + 0.9 * souffle(t, 1500, 11000, 0.07) + 0.55 * verre + 0.5 * glisse(t, 150, 40, 0.1, 0.25))
