import glob, os, json
from PIL import Image, ImageDraw
H = os.path.dirname(os.path.abspath(__file__)); F = os.path.join(H, "attack_frames"); O = os.path.join(H, "renders_v2")
LAB = {"lame_des_dunes": "1. LAME DES DUNES - cone devant lui", "sables_mouvants": "2. SABLES MOUVANTS - trois fosses en chaine",
       "plongee": "3. PLONGEE - la zone suit le joueur puis se fige", "oeil_du_cyclone": "4. OEIL DU CYCLONE - seul le centre est sur",
       "arret": "ARRET (boucle)", "marche": "MARCHE (boucle)"}
spec = json.load(open(os.path.join(H, "attacks.json")))["clips"]
for k, title in LAB.items():
    hits = [z["hit_frames"] for z in spec[k]["zones"]]
    keys = sorted(glob.glob(os.path.join(F, f"{k}_key_*.png")))
    ims = [Image.open(p).convert("RGB").resize((500, 350), Image.LANCZOS) for p in keys]
    sheet = Image.new("RGB", (2000, 740), (40, 30, 48))
    d = ImageDraw.Draw(sheet); d.text((10, 12), title + "  (24 images/s)", fill=(255, 255, 255))
    for i, (im, p) in enumerate(zip(ims, keys)):
        x, y = (i % 4) * 500, 40 + (i // 4) * 350
        sheet.paste(im, (x, y)); fr = int(p[-7:-4])
        d.text((x + 8, y + 6), f"image {fr}" + ("  IMPACT" if any(a <= fr <= b for a, b in hits) else ""), fill=(255, 255, 255))
    sheet.save(os.path.join(O, f"anim_{k}_sheet.png"))
    gifs = sorted(glob.glob(os.path.join(F, f"{k}_gif_*.png")))
    if gifs:
        g = [Image.open(p).convert("P", palette=Image.ADAPTIVE, colors=128) for p in gifs]
        g[0].save(os.path.join(O, f"anim_{k}.gif"), save_all=True, append_images=g[1:], duration=125, loop=0, optimize=True)
print("ok")
