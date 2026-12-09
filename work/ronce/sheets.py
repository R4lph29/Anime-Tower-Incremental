import glob, os, json
from PIL import Image, ImageDraw
H = os.path.dirname(os.path.abspath(__file__)); F = os.path.join(H, "attack_frames"); O = os.path.join(H, "renders")
LAB = {"marteau_abordage": "POINGS - Marteau d'abordage", "charge_scie": "SCIE - Charge de la scie", "saut_abyssal": "SAUT - Saut abyssal",
       "arret": "ARRET (boucle)", "marche": "MARCHE (boucle)"}
spec = json.load(open(os.path.join(H, "attacks.json")))["clips"]
for k, title in LAB.items():
    hit = spec[k].get("hit_frames")
    keys = sorted(glob.glob(os.path.join(F, f"{k}_key_*.png")))
    ims = [Image.open(p).convert("RGB").resize((500, 350), Image.LANCZOS) for p in keys]
    sheet = Image.new("RGB", (2000, 740), (40, 30, 48))
    d = ImageDraw.Draw(sheet); d.text((10, 12), title + "  (24 images/s" + (", impact images %d-%d)" % tuple(hit) if hit else ")"), fill=(255, 255, 255))
    for i, (im, p) in enumerate(zip(ims, keys)):
        x, y = (i % 4) * 500, 40 + (i // 4) * 350
        sheet.paste(im, (x, y)); fr = int(p[-7:-4])
        d.text((x + 8, y + 6), f"image {fr}" + ("  IMPACT" if hit and hit[0] <= fr <= hit[1] else ""), fill=(255, 255, 255))
    sheet.save(os.path.join(O, f"anim_{k}_sheet.png"))
    g = [Image.open(p).convert("P", palette=Image.ADAPTIVE, colors=128) for p in sorted(glob.glob(os.path.join(F, f"{k}_gif_*.png")))]
    g[0].save(os.path.join(O, f"anim_{k}.gif"), save_all=True, append_images=g[1:], duration=83, loop=0, optimize=True)
print("ok")
