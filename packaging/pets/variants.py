import os, io, cairosvg
from PIL import Image
import pets
OUT = pets.OUT
ember = [d for d in pets.PETS if d["id"] == "ember"][0]
spark = lambda x, y, s, c="#ffe27a": f'<path d="M{x} {y-s} Q{x} {y} {x+s} {y} Q{x} {y} {x} {y+s} Q{x} {y} {x-s} {y} Q{x} {y} {x} {y-s}Z" fill="{c}"/>'
scarf = ('<path d="M34 80 C46 88 74 88 86 80 L87 87 C74 95 46 95 33 87Z" fill="#ff6a2b"/>'
         '<path d="M72 88 L80 104 L71 106 L66 91Z" fill="#f2541a"/>'
         '<g stroke="#ffd36a" stroke-width="1.6" opacity=".9"><path d="M42 85 L42 91"/><path d="M52 87 L52 93"/><path d="M62 87 L62 93"/><path d="M76 85 L75 91"/></g>')
crown = '<path d="M49 44 L52 34 L57 41 L60 31 L63 41 L68 34 L71 44Z" fill="#ffd24a" stroke="#e0a520" stroke-width="1"/><circle cx="60" cy="31" r="2" fill="#ff7ad1"/>'
aura = ('<defs><radialGradient id="aur" cx=".5" cy=".55" r=".5"><stop offset="0" stop-color="#c7a6ff" stop-opacity=".75"/>'
        '<stop offset=".6" stop-color="#9a6bff" stop-opacity=".25"/><stop offset="1" stop-color="#9a6bff" stop-opacity="0"/></radialGradient></defs>'
        '<circle cx="60" cy="68" r="58" fill="url(#aur)"/>')

def make(name, mood="normal", before="", after=""):
    pets.MOOD = mood
    body = ember["draw"]("emb")
    pets.MOOD = "normal"
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 120 120" width="120" height="120">{before}{body}{after}</svg>'
    open(os.path.join(OUT, name + ".svg"), "w").write(svg)
    return svg

zz = '<g fill="#b9a3f5" font-family="sans-serif" font-weight="700"><text x="86" y="40" font-size="13">z</text><text x="96" y="28" font-size="9">z</text></g>'
zz = ('<g fill="none" stroke="#c9b6ff" stroke-width="2.2" stroke-linejoin="round" stroke-linecap="round">'
      '<path d="M84 34 h9 l-9 10 h9"/><path d="M98 20 h6 l-6 7 h6"/></g>')
cheer = spark(20, 40, 6) + spark(102, 30, 5) + spark(28, 18, 3.5) + spark(96, 54, 3)
svgs = {
 "ember-happy": make("ember-happy", "happy", after=cheer),
 "ember-sleepy": make("ember-sleepy", "sleepy", after=zz),
 "ember-worried": make("ember-worried", "worried"),
 "ember-lv2": make("ember-lv2", after=scarf),
 "ember-lv3": make("ember-lv3", before=aura, after=scarf + crown + spark(18, 50, 5) + spark(104, 40, 4.5) + spark(96, 100, 3.5) + spark(24, 96, 3)),
}
# the crate: a chunky study crate with a latch shaped like the S badge's star
crate = '''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 160 160" width="160" height="160">
<defs><linearGradient id="cf" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#3a4150"/><stop offset="1" stop-color="#1f242e"/></linearGradient>
<linearGradient id="cl" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#4a5366"/><stop offset="1" stop-color="#323947"/></linearGradient>
<linearGradient id="cb" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#35d07a"/><stop offset="1" stop-color="#1fa55a"/></linearGradient></defs>
<ellipse cx="80" cy="146" rx="56" ry="7" fill="#000" opacity=".35"/>
<rect x="26" y="62" width="108" height="80" rx="12" fill="url(#cf)"/>
<g stroke="#2b313d" stroke-width="2"><path d="M30 88 H130"/><path d="M30 114 H130"/></g>
<rect x="72" y="62" width="16" height="80" fill="url(#cb)"/>
<rect x="20" y="42" width="120" height="28" rx="10" fill="url(#cl)"/>
<rect x="70" y="42" width="20" height="28" fill="url(#cb)"/>
<path d="M24 48 H136" stroke="#5d6880" stroke-width="2" opacity=".7"/>
<rect x="64" y="62" width="32" height="30" rx="8" fill="#ffd24a" stroke="#e0a520" stroke-width="2"/>
<path d="M80 68 l2.6 5.4 5.8.8 -4.2 4 1 5.8 -5.2-2.8 -5.2 2.8 1-5.8 -4.2-4 5.8-.8Z" fill="#fff6d0"/>
<g fill="#5d6880"><circle cx="36" cy="74" r="3"/><circle cx="124" cy="74" r="3"/><circle cx="36" cy="130" r="3"/><circle cx="124" cy="130" r="3"/></g>
</svg>'''
open(os.path.join(OUT, "crate.svg"), "w").write(crate)
S=200
sheet=Image.new("RGB",(6*S,S),(18,18,22))
for i,(k,v) in enumerate(list(svgs.items())+[("crate",crate)]):
    im=Image.open(io.BytesIO(cairosvg.svg2png(bytestring=v.encode(),output_width=S,output_height=S))).convert("RGBA")
    sheet.paste(im,(i*S,0),im)
sheet.save("variants.png")
