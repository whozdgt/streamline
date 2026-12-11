"""Pictures for the app: each pet at 512 px, plus happy, sleepy and worried versions (the shared face changes,
and every mood adds its own little sign: sparkles, z's, a sweat drop). Full colour, so the gradients stay smooth."""
import io, os, sys, cairosvg
from PIL import Image
import pets
out = sys.argv[1]
os.makedirs(out, exist_ok=True)
spark = lambda x, y, s, c="#ffe27a": f'<path d="M{x} {y-s} Q{x} {y} {x+s} {y} Q{x} {y} {x} {y+s} Q{x} {y} {x-s} {y} Q{x} {y} {x} {y-s}Z" fill="{c}"/>'
SIGN = {
    "happy": spark(16, 40, 6) + spark(104, 26, 5) + spark(26, 14, 3.5) + spark(108, 58, 3),
    "sleepy": ('<g fill="none" stroke="#b9c6ff" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round">'
               '<path d="M92 26 h9 l-9 10 h9"/><path d="M105 12 h6 l-6 7 h6"/></g>'),
    "worried": '<path d="M104 18 q-5 8 0 11 q5 -3 0 -11Z" fill="#8fd3ff"/>',
}
total = 0
for d in pets.PETS:
    for mood in ("normal", "happy", "sleepy", "worried"):
        pets.MOOD = mood
        svg = pets.svg(d, extra=SIGN.get(mood, ""))
        pets.MOOD = "normal"
        im = Image.open(io.BytesIO(cairosvg.svg2png(bytestring=svg.encode(), output_width=512, output_height=512))).convert("RGBA")
        q = im                      # full colour: a palette shows stripes across the gradients at this size
        name = d["id"] + ("" if mood == "normal" else "-" + mood) + ".png"
        q.save(os.path.join(out, name), optimize=False)
        total += os.path.getsize(os.path.join(out, name))
crate = open(os.path.join(os.path.dirname(__file__), "svg", "crate.svg")).read()
Image.open(io.BytesIO(cairosvg.svg2png(bytestring=crate.encode(), output_width=512, output_height=512))).save(os.path.join(out, "crate.png"))
print(len(os.listdir(out)), "files,", total // 1024, "KB")
