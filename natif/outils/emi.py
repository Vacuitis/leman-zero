#!/usr/bin/env python3
# Fabrique pour chaque modèle Meshy une carte de lumière : <texture de couleur>_emi.webp.
# Les zones vives et très claires (néons, yeux, écrans, flammes) y brillent fort, le reste à peine.
# usage : python3 outils/emi.py [noms...]   (sans nom : tous les modèles de tiers/meshy)
import json, struct, sys, os, glob
import numpy as np
from PIL import Image
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'tiers', 'meshy')
def couleur(glb):
    b = open(glb, 'rb'); b.read(12); n, = struct.unpack('<I', b.read(4)); b.read(4); j = json.loads(b.read(n))
    t = j['materials'][0]['pbrMetallicRoughness']['baseColorTexture']['index']; tx = j['textures'][t]
    src = tx.get('source', tx.get('extensions', {}).get('EXT_texture_webp', {}).get('source'))
    nom = j['images'][src].get('name') or str(src)
    return os.path.splitext(glb)[0] + '_' + nom + '.webp'
def lisse(x, a, b): 
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
noms = sys.argv[1:] or [os.path.basename(f)[:-4] for f in sorted(glob.glob(os.path.join(D, '*.glb')))]
for nom in noms:
    f = couleur(os.path.join(D, nom + '.glb'))
    if not os.path.exists(f): print('ABSENT', f); continue
    im = np.asarray(Image.open(f).convert('RGB').resize((512, 512), Image.LANCZOS)).astype(np.float32) / 255
    v = im.max(2); s = (v - im.min(2)) / np.maximum(v, 1e-3)
    m = lisse(s, 0.55, 0.85) * lisse(v, 0.72, 0.95)
    if os.path.exists(os.path.join(D, nom + '.os.tres')):
        # personnages : seuils plus sévères et teintes de peau (orangé) écartées, sinon la peau brille
        r, g, b_ = im[..., 0], im[..., 1], im[..., 2]
        peau = (r >= g) & (g >= b_) & ((g - b_) / np.maximum(r - b_, 1e-3) > 0.12) & ((g - b_) / np.maximum(r - b_, 1e-3) < 0.75)
        m = lisse(s, 0.7, 0.9) * lisse(v, 0.82, 0.97) * (~peau)
    out = np.clip(im * (0.14 + 0.86 * m[..., None]), 0, 1)
    Image.fromarray((out * 255).astype(np.uint8)).save(f[:-5] + '_emi.webp', quality=85)
    print(nom, 'part lumineuse %.1f %%' % (100 * (m > 0.5).mean()))
