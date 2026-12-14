"""Draw a small mechanical courier in eight headings, split into seven planes."""
from math import cos, sin, tau
from pathlib import Path
from PIL import Image, ImageDraw
import json

dest = Path("out/generated")
dest.mkdir(parents=True,exist_ok=True)
planes = ["left_boot", "right_boot", "jacket", "near_glove", "far_glove", "visor", "cap"]
motions = {"hover": 110, "stride": 70, "pulse": 65}
ink, aqua, gold, ivory = "#112636", "#54d3b9", "#ffc16b", "#fff1cf"
span = 128
catalog = {}
for motion, delay in motions.items():
    strips = {key: Image.new("RGBA", (span * 8, span * 8)) for key in planes}
    poses = []
    for octant in range(8):
        bearing = tau * octant / 8
        dx, dy = -sin(bearing), cos(bearing)
        for beat in range(8):
            swing = sin(tau * beat / 8)
            step = swing * 9 if motion == "stride" else 0
            reach = sin(beat * tau / 16) * 26 if motion == "pulse" else 0
            lift = round(3 * abs(swing) if step else 2 * swing)
            middle = 64 - lift
            def oval(part, cx, cy, rx, ry, color, border=3):
                brush = ImageDraw.Draw(strips[part])
                u, v = beat * span + round(cx), octant * span + round(cy)
                brush.ellipse((u-rx, v-ry, u+rx, v+ry), color, outline=ink, width=border)
            for sign, boot, glove in [(-1,planes[0],planes[3]), (1,planes[1],planes[4])]:
                oval(boot,64+sign*(12*dy+step*dx),99+sign*(6*dx+step*dy),10,8,ink)
                oval(glove,64+sign*(26*dy-step*dx)+reach*dx,middle+11+sign*(12*dx-step*dy)+reach*dy,10,11,gold)
            oval("jacket",64,middle+10,25,25,aqua)
            oval("jacket",64,middle+8,16,14,"#238c91",2)
            oval("visor",64,middle-18,32,27,ivory)
            if dy >= -0.01:
                oval("visor",64+15*dx,middle-15,19 if abs(dx)<0.9 else 12,13,ink)
                for offset in [-6,6]:
                    oval("visor",64+15*dx+offset*dy,middle-15,3,5,aqua,0)
            oval("cap",64,middle-38,25,10,gold)
            oval("cap",64,middle-49,6,6,ivory,2)
            depth = [planes[3],planes[4]] if dx >= 0 else [planes[4],planes[3]]
            stack = [*planes[:2],depth[0],"jacket","visor","cap",depth[1]]
            if reach and dy > 0:
                stack = [*planes[:3],"visor","cap",*depth]
            poses.append(dict(source=octant*8+beat, rect=[beat*span,octant*span,span,span], stack=stack))
    for key, bitmap in strips.items():
        bitmap.save(dest/f"{motion}_{key}.png")
    catalog[motion] = dict(anchor=[64,104], ticks=delay, poses=poses)
(dest/"motion.json").write_text(json.dumps(catalog,separators=(",",":")))
print("Generated",len(catalog)*64,"poses across",len(planes),"planes")
