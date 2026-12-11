"""Streamline study pets: original vector art, 120x120 each.

Every pet shares one face (eyes with a white glint, pink cheeks, a small mouth) so the set reads as a family.
Writes pets/svg/<id>.svg and a contact sheet png for checking."""
import os, math

INK = "#1d1b26"
OUT = os.path.join(os.path.dirname(__file__), "svg")
os.makedirs(OUT, exist_ok=True)


MOOD = "normal"


def face(cx, cy, gap=10, r=4.6, light=False, mouth="smile", blush=True, cheek="#ff8fa3"):
    e = INK
    s = []
    if MOOD in ("sleepy", "happy"):
        for x in (cx - gap, cx + gap):
            d = (f"M{x-r} {cy} Q{x} {cy+r} {x+r} {cy}" if MOOD == "sleepy" else f"M{x-r} {cy+1.5} Q{x} {cy-r} {x+r} {cy+1.5}")
            s.append(f'<path d="{d}" fill="none" stroke="{'#fff' if light else e}" stroke-width="2.2" stroke-linecap="round"/>')
        if MOOD == "happy":
            mouth = "open"
        light = False
    elif light:  # white eyes with dark pupils, for dark bodies
        for x in (cx - gap, cx + gap):
            s.append(f'<ellipse cx="{x}" cy="{cy}" rx="{r+1.6}" ry="{r+2.2}" fill="#fff"/>')
            s.append(f'<ellipse cx="{x+0.6}" cy="{cy+0.8}" rx="{r-0.6}" ry="{r}" fill="{e}"/>')
            s.append(f'<circle cx="{x+1.8}" cy="{cy-1}" r="1.5" fill="#fff"/>')
    else:
        for x in (cx - gap, cx + gap):
            s.append(f'<ellipse cx="{x}" cy="{cy}" rx="{r}" ry="{r*1.18:.2f}" fill="{e}"/>')
            s.append(f'<circle cx="{x+1.5}" cy="{cy-1.8}" r="1.6" fill="#fff"/>')
    if MOOD == "worried":
        s.append(f'<path d="M{cx+gap+12} {cy-12} q-3 5 0 7 q3 -2 0 -7Z" fill="#8fd3ff"/>')
        for x, k in ((cx - gap, 1), (cx + gap, -1)):
            s.append(f'<path d="M{x-4*k} {cy-8} L{x+4*k} {cy-10}" stroke="{'#fff' if light else e}" stroke-width="1.8" stroke-linecap="round"/>')
    if blush:
        for x in (cx - gap - 7, cx + gap + 7):
            s.append(f'<ellipse cx="{x}" cy="{cy+6}" rx="4.2" ry="2.6" fill="{cheek}" opacity=".55"/>')
    my = cy + 7
    if MOOD == "worried":
        s.append(f'<path d="M{cx-5} {my+2} q2.5 -2.5 5 0 q2.5 2.5 5 0" fill="none" stroke="{e}" stroke-width="1.8" stroke-linecap="round"/>')
    elif mouth == "smile":
        s.append(f'<path d="M{cx-3.5} {my} Q{cx} {my+3.6} {cx+3.5} {my}" fill="none" stroke="{e}" stroke-width="1.8" stroke-linecap="round"/>')
    elif mouth == "w" and MOOD != "worried":
        s.append(f'<path d="M{cx-4} {my} q2 3 4 0 q2 3 4 0" fill="none" stroke="{e}" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/>')
    elif mouth == "open":
        s.append(f'<path d="M{cx-5} {my-1} Q{cx} {my+7} {cx+5} {my-1}Z" fill="{e}"/><path d="M{cx-2.5} {my+2.6} Q{cx} {my+4.6} {cx+2.5} {my+2.6}" fill="#ff7a8f"/>')
    elif mouth == "o":
        s.append(f'<ellipse cx="{cx}" cy="{my+1}" rx="2.2" ry="2.6" fill="{e}"/>')
    return "\n".join(s)


def shadow(cx=60, cy=108, rx=30):
    return f'<ellipse cx="{cx}" cy="{cy}" rx="{rx}" ry="4.5" fill="#000" opacity=".16"/>'


def grad(id, a, b, x1=0, y1=0, x2=0, y2=1):
    return (f'<linearGradient id="{id}" x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}">'
            f'<stop offset="0" stop-color="{a}"/><stop offset="1" stop-color="{b}"/></linearGradient>')


def rgrad(id, stops, cx=.5, cy=.5, r=.5):
    st = "".join(f'<stop offset="{o}" stop-color="{c}" stop-opacity="{op}"/>' for o, c, op in stops)
    return f'<radialGradient id="{id}" cx="{cx}" cy="{cy}" r="{r}">{st}</radialGradient>'


PETS = []


def pet(id, name, tier, blurb):
    def wrap(fn):
        PETS.append(dict(id=id, name=name, tier=tier, blurb=blurb, draw=fn))
        return fn
    return wrap


# ---------------- Common ----------------
@pet("inky", "Inky", "common", "A drop of ink that escaped a fountain pen. Leaves tiny dots on your notes.")
def inky(p):
    return f'''<defs>{grad(p+"b", "#4b63a8", "#1f2a52")}</defs>
{shadow(rx=26)}
<ellipse cx="60" cy="106" rx="22" ry="4" fill="#26335f" opacity=".85"/>
<path d="M60 14 C62 22 92 50 92 74 A32 32 0 0 1 28 74 C28 50 58 22 60 14Z" fill="url(#{p}b)"/>
<ellipse cx="42" cy="62" rx="4.5" ry="10" transform="rotate(25 42 62)" fill="#fff" opacity=".35"/>
<circle cx="88" cy="100" r="3" fill="#26335f"/><circle cx="96" cy="94" r="1.8" fill="#26335f"/>
{face(60, 76, light=True)}'''


@pet("pebble", "Pebble", "common", "Very calm, very round. Sits on your desk and never panics before exams.")
def pebble(p):
    return f'''<defs>{grad(p+"b", "#c3c7cc", "#8b9097")}</defs>
{shadow(rx=36)}
<path d="M22 80 C22 56 40 44 62 44 C86 44 99 58 98 78 C97 96 82 104 60 104 C36 104 22 96 22 80Z" fill="url(#{p}b)"/>
<circle cx="38" cy="90" r="2" fill="#777c83" opacity=".5"/><circle cx="84" cy="66" r="1.6" fill="#777c83" opacity=".5"/>
<circle cx="78" cy="94" r="2.4" fill="#777c83" opacity=".45"/>
<ellipse cx="40" cy="60" rx="9" ry="4" transform="rotate(-25 40 60)" fill="#fff" opacity=".35"/>
<path d="M50 47 C50 38 58 36 60 44 C62 34 72 36 70 46Z" fill="#6aa84f"/>
<circle cx="56" cy="42" r="2" fill="#8fd16a"/>
{face(60, 74)}'''


@pet("sprout", "Sprout", "common", "Grows one leaf for every week you keep your streak going.")
def sprout(p):
    return f'''<defs>{grad(p+"b", "#a7d98a", "#6fae52")}</defs>
{shadow(rx=28)}
<path d="M60 54 C58 44 60 36 60 28" stroke="#4f8a3a" stroke-width="3.2" fill="none" stroke-linecap="round"/>
<path d="M60 32 C48 18 32 24 34 32 C40 38 52 38 60 32Z" fill="#5fae4a"/>
<path d="M60 30 C70 14 90 18 88 28 C82 36 68 36 60 30Z" fill="#78c45e"/>
<path d="M60 30 C68 24 76 22 84 24" stroke="#4f8a3a" stroke-width="1.2" fill="none" opacity=".6"/>
<ellipse cx="60" cy="80" rx="31" ry="27" fill="url(#{p}b)"/>
<ellipse cx="46" cy="68" rx="7" ry="4" transform="rotate(-30 46 68)" fill="#fff" opacity=".35"/>
{face(60, 80, mouth="w")}'''


@pet("crumple", "Crumple", "common", "A page of notes you nearly threw away. Glad you didn't.")
def crumple(p):
    return f'''{shadow(rx=30)}
<path d="M30 70 L34 52 L48 42 L64 40 L80 46 L90 60 L92 78 L86 94 L70 102 L50 102 L36 94Z" fill="#f2f0e8" stroke="#cfcab9" stroke-width="1.5" stroke-linejoin="round"/>
<g stroke="#8fb5e8" stroke-width="1.2" opacity=".7"><path d="M34 62 L88 60"/><path d="M31 74 L92 72"/><path d="M33 86 L89 88"/></g>
<path d="M36 50 L44 40" stroke="#e86b6b" stroke-width="1.2" opacity=".6"/>
<g stroke="#c2bca8" stroke-width="1.3" fill="none" stroke-linejoin="round" opacity=".9">
<path d="M48 42 L54 56 L44 66"/><path d="M80 46 L72 58 L84 70"/><path d="M50 102 L58 90 L70 102"/><path d="M30 70 L40 72"/></g>
<path d="M46 102 L44 108 M74 102 L76 108" stroke="#cfcab9" stroke-width="5" stroke-linecap="round"/>
{face(60, 74)}'''


# ---------------- Uncommon ----------------
@pet("bookworm", "Bookworm", "uncommon", "Has read every book on your shelf. Twice. Wears the glasses to prove it.")
def bookworm(p):
    return f'''{shadow(rx=38)}
<path d="M20 92 L58 98 L58 106 L20 100Z" fill="#c24b4b"/><path d="M100 92 L62 98 L62 106 L100 100Z" fill="#a83c3c"/>
<path d="M22 86 L58 92 L58 100 L22 94Z" fill="#fbf7ee" stroke="#d6cfbd"/>
<path d="M98 86 L62 92 L62 100 L98 94Z" fill="#f3eee1" stroke="#d6cfbd"/>
<g stroke="#c9c1ac" stroke-width="1"><path d="M28 90 L52 94"/><path d="M68 94 L92 90"/></g>
<circle cx="56" cy="90" r="10" fill="#76c06a"/><circle cx="52" cy="76" r="11" fill="#85cc78"/>
<circle cx="56" cy="62" r="12" fill="#93d585"/><circle cx="64" cy="46" r="17" fill="#9fdc90"/>
<path d="M58 30 C56 22 52 20 50 22 M70 30 C72 22 76 20 78 22" stroke="#5f9f55" stroke-width="2" fill="none" stroke-linecap="round"/>
<circle cx="50" cy="22" r="2.6" fill="#5f9f55"/><circle cx="78" cy="22" r="2.6" fill="#5f9f55"/>
{face(64, 46, gap=8, r=3.6, mouth="smile")}
<g fill="none" stroke="{INK}" stroke-width="1.8"><circle cx="56" cy="46" r="6.4"/><circle cx="72" cy="46" r="6.4"/><path d="M62.4 45 Q64 43 65.6 45"/></g>'''


@pet("pip", "Pip", "uncommon", "A frog who takes very neat notes. Hops a little when you tick something off.")
def pip(p):
    return f'''<defs>{grad(p+"b", "#8fd88a", "#4fa65a")}</defs>
<ellipse cx="60" cy="104" rx="44" ry="9" fill="#3f8f55"/><path d="M60 104 L98 98" stroke="#2f7444" stroke-width="2"/>
<ellipse cx="60" cy="82" rx="33" ry="23" fill="url(#{p}b)"/>
<ellipse cx="60" cy="90" rx="20" ry="12" fill="#d6f2c8"/>
<circle cx="45" cy="60" r="11" fill="#7ccf7c"/><circle cx="75" cy="60" r="11" fill="#7ccf7c"/>
<circle cx="45" cy="60" r="7" fill="#fff"/><circle cx="75" cy="60" r="7" fill="#fff"/>
<circle cx="46" cy="61" r="4.2" fill="{INK}"/><circle cx="76" cy="61" r="4.2" fill="{INK}"/>
<circle cx="47.5" cy="59" r="1.5" fill="#fff"/><circle cx="77.5" cy="59" r="1.5" fill="#fff"/>
<ellipse cx="38" cy="76" rx="4.2" ry="2.6" fill="#ff8fa3" opacity=".55"/><ellipse cx="82" cy="76" rx="4.2" ry="2.6" fill="#ff8fa3" opacity=".55"/>
<path d="M50 74 Q60 82 70 74" stroke="{INK}" stroke-width="1.9" fill="none" stroke-linecap="round"/>
<g transform="rotate(-38 88 82)"><rect x="80" y="79" width="26" height="6" rx="1" fill="#f6c443"/>
<path d="M80 79 L73 82 L80 85Z" fill="#f2d7a7"/><path d="M75.5 81 L73 82 L75.5 83Z" fill="{INK}"/>
<rect x="104" y="79" width="5" height="6" rx="1.5" fill="#f08a9b"/></g>
<ellipse cx="90" cy="86" rx="6" ry="4.5" fill="#6cc070"/>'''


@pet("tab", "Tab", "uncommon", "A tabby kitten who naps on your keyboard and wakes up when a card is due.")
def tab(p):
    return f'''{shadow(rx=36)}
<path d="M96 96 C110 92 110 76 100 72" stroke="#e0913f" stroke-width="8" fill="none" stroke-linecap="round"/>
<path d="M28 100 C24 76 30 52 60 50 C90 52 96 76 92 100Z" fill="#f2a855"/>
<path d="M36 56 L34 32 L54 48Z" fill="#f2a855"/><path d="M84 56 L86 32 L66 48Z" fill="#f2a855"/>
<path d="M38 50 L37 38 L48 47Z" fill="#ffc9b5"/><path d="M82 50 L83 38 L72 47Z" fill="#ffc9b5"/>
<g stroke="#d4782e" stroke-width="3" stroke-linecap="round"><path d="M60 52 L60 60"/><path d="M52 53 L53 59"/><path d="M68 53 L67 59"/>
<path d="M28 86 L36 86"/><path d="M84 86 L92 86"/><path d="M29 78 L36 79"/></g>
<path d="M34 100 Q60 108 86 100" fill="#f7e3cf"/>
<ellipse cx="46" cy="100" rx="8" ry="5" fill="#f7e3cf"/><ellipse cx="74" cy="100" rx="8" ry="5" fill="#f7e3cf"/>
{face(60, 72, gap=11, mouth="w")}
<path d="M58 77 L62 77 L60 79Z" fill="#e2687d"/>'''


@pet("hoot", "Hoot", "uncommon", "Stays up late so you don't have to. Gently hoots when it's bedtime.")
def hoot(p):
    return f'''{shadow(rx=30)}
<path d="M34 38 L40 24 L48 36Z" fill="#7a5a3f"/><path d="M86 38 L80 24 L72 36Z" fill="#7a5a3f"/>
<ellipse cx="60" cy="70" rx="31" ry="37" fill="#8f6a4b"/>
<ellipse cx="60" cy="82" rx="20" ry="22" fill="#e8d2b4"/>
<g fill="none" stroke="#c9ad88" stroke-width="1.5" stroke-linecap="round"><path d="M52 78 q3 3 6 0"/><path d="M62 78 q3 3 6 0"/><path d="M56 88 q3 3 6 0"/><path d="M50 96 q3 3 6 0"/><path d="M64 96 q3 3 6 0"/></g>
<path d="M30 68 C26 80 30 94 40 98 C38 86 38 76 30 68Z" fill="#7a5a3f"/><path d="M90 68 C94 80 90 94 80 98 C82 86 82 76 90 68Z" fill="#7a5a3f"/>
<circle cx="48" cy="56" r="12" fill="#f6ead6"/><circle cx="72" cy="56" r="12" fill="#f6ead6"/>
<circle cx="49" cy="57" r="6" fill="{INK}"/><circle cx="73" cy="57" r="6" fill="{INK}"/>
<circle cx="51" cy="54.5" r="2" fill="#fff"/><circle cx="75" cy="54.5" r="2" fill="#fff"/>
<path d="M56 64 L64 64 L60 71Z" fill="#f2a33a"/>
<path d="M50 106 l-3 3 M54 106 l0 4 M66 106 l0 4 M70 106 l3 3" stroke="#f2a33a" stroke-width="2.2" stroke-linecap="round"/>'''


# ---------------- Rare ----------------
@pet("lumen", "Lumen", "rare", "A moth drawn to desk lamps. Glows brighter the longer you study.")
def lumen(p):
    return f'''<defs>{rgrad(p+"g", [(0, "#fff6c8", .9), (.5, "#bfe3ff", .35), (1, "#bfe3ff", 0)])}
{rgrad(p+"s", [(0, "#fffbe0", 1), (1, "#ffd76a", 1)])}{grad(p+"w", "#d7ecff", "#86c2f5")}</defs>
<circle cx="60" cy="62" r="54" fill="url(#{p}g)"/>
{shadow(rx=20)}
<path d="M58 54 C40 26 12 26 12 46 C12 64 36 70 56 62Z" fill="url(#{p}w)"/>
<path d="M62 54 C80 26 108 26 108 46 C108 64 84 70 64 62Z" fill="url(#{p}w)"/>
<path d="M56 66 C38 70 24 86 34 96 C44 102 56 86 58 72Z" fill="#a9d4fa"/>
<path d="M64 66 C82 70 96 86 86 96 C76 102 64 86 62 72Z" fill="#a9d4fa"/>
<circle cx="32" cy="46" r="7" fill="url(#{p}s)"/><circle cx="88" cy="46" r="7" fill="url(#{p}s)"/>
<circle cx="40" cy="88" r="4" fill="url(#{p}s)"/><circle cx="80" cy="88" r="4" fill="url(#{p}s)"/>
<rect x="49" y="46" width="22" height="50" rx="11" fill="#4b5f96"/>
<g stroke="#4b5f96" stroke-width="2" fill="none" stroke-linecap="round"><path d="M54 48 C50 34 44 28 38 26"/><path d="M66 48 C70 34 76 28 82 26"/></g>
<g stroke="#4b5f96" stroke-width="1.3" stroke-linecap="round"><path d="M46 34 l-4 -2 M42 30 l-3 -3 M74 34 l4 -2 M78 30 l3 -3"/></g>
<g stroke="#3a4a78" stroke-width="1.5" opacity=".6"><path d="M51 80 L69 80"/><path d="M52 88 L68 88"/></g>
{face(60, 62, gap=5.6, r=2.8, light=True, blush=False, mouth="o")}'''


@pet("bramble", "Bramble", "rare", "A hedgehog whose spines are pencils. Never runs out of something to write with.")
def bramble(p):
    cols = ["#e86b6b", "#f6c443", "#6cc070", "#5ea2ef", "#a77bf0", "#f39a4a", "#ef7fb4"]
    pens = []
    for i, a in enumerate(range(-150, -10, 20)):
        r = math.radians(a)
        bx, by = 54 + 22 * math.cos(r), 78 + 20 * math.sin(r)
        rot = a + 90
        c = cols[i % len(cols)]
        pens.append(f'<g transform="translate({bx:.1f} {by:.1f}) rotate({rot})">'
                    f'<rect x="-3.6" y="-26" width="7.2" height="22" rx="1" fill="{c}"/>'
                    f'<path d="M-3.6 -26 L0 -34 L3.6 -26Z" fill="#f2d7a7"/><path d="M-1.2 -31.5 L0 -34 L1.2 -31.5Z" fill="{INK}"/></g>')
    return f'''{shadow(rx=36)}
{"".join(pens)}
<path d="M24 92 C20 70 36 56 58 56 C78 56 92 68 96 84 C98 96 88 102 60 102 C38 102 26 100 24 92Z" fill="#8a6446"/>
<path d="M62 64 C80 62 100 74 104 86 C106 96 94 102 76 102 C66 102 60 96 60 86Z" fill="#e6c49d"/>
<circle cx="105" cy="86" r="4" fill="{INK}"/>
<ellipse cx="72" cy="76" rx="3.6" ry="4.4" fill="{INK}"/><circle cx="73.4" cy="74.4" r="1.4" fill="#fff"/>
<ellipse cx="84" cy="94" rx="4.2" ry="2.6" fill="#ff8fa3" opacity=".55"/>
<path d="M92 94 Q96 97 100 94" stroke="{INK}" stroke-width="1.7" fill="none" stroke-linecap="round"/>
<path d="M40 102 l0 5 M70 102 l0 5" stroke="#6e4e36" stroke-width="5" stroke-linecap="round"/>'''


@pet("margin", "Margin", "rare", "A fox who scribbles little notes in the margins. Mostly encouragement.")
def margin(p):
    return f'''{shadow(rx=36)}
<path d="M70 98 C96 104 112 88 104 70 C100 60 90 62 92 72 C94 82 84 88 72 86Z" fill="#e8823a"/>
<path d="M104 70 C100 60 90 62 92 72 C96 70 100 70 104 70Z" fill="#fff4e6"/>
<path d="M34 104 C30 84 38 66 60 64 C80 66 86 84 82 104Z" fill="#e8823a"/>
<path d="M48 104 C46 90 52 78 60 76 C68 78 74 90 72 104Z" fill="#fff4e6"/>
<path d="M30 48 C28 30 34 20 38 22 L50 40Z" fill="#e8823a"/><path d="M90 48 C92 30 86 20 82 22 L70 40Z" fill="#e8823a"/>
<path d="M34 42 C34 32 36 28 38 28 L45 38Z" fill="#3b2a22"/><path d="M86 42 C86 32 84 28 82 28 L75 38Z" fill="#3b2a22"/>
<path d="M28 52 C30 36 46 32 60 32 C74 32 90 36 92 52 C92 64 76 74 60 76 C44 74 28 64 28 52Z" fill="#f08f45"/>
<path d="M36 56 C44 56 52 62 60 76 C68 62 76 56 84 56 C84 66 72 76 60 78 C48 76 36 66 36 56Z" fill="#fff4e6"/>
<circle cx="60" cy="68" r="3.2" fill="{INK}"/>
{face(60, 54, gap=12, r=3.8, mouth="none", cheek="#ff7a8f")}
<g transform="translate(84 32) rotate(30)"><rect x="-2.5" y="-14" width="5" height="22" rx="1" fill="#5ea2ef"/><path d="M-2.5 8 L0 14 L2.5 8Z" fill="#f2d7a7"/></g>'''


# ---------------- Epic ----------------
@pet("ember", "Ember", "epic", "A tiny dragon whose tail flame burns brighter as your to-dos heat up.")
def ember(p):
    return f'''<defs>{grad(p+"b", "#a885ff", "#6d3fe0")}{grad(p+"f", "#ffe48a", "#ff6a2b")}</defs>
{shadow(rx=34)}
<path d="M78 92 C96 96 104 84 100 72" stroke="#7a4ce8" stroke-width="9" fill="none" stroke-linecap="round"/>
<path d="M100 72 C92 64 96 50 104 44 C104 54 114 56 110 68 C108 74 104 76 100 72Z" fill="url(#{p}f)"/>
<path d="M102 66 C100 62 102 56 105 53 C106 58 108 62 105 66Z" fill="#fff3c2"/>
<path d="M38 60 C24 46 14 52 18 62 C22 58 26 60 28 64 C30 60 34 62 36 66Z" fill="#8f66f5"/>
<path d="M82 60 C96 46 106 52 102 62 C98 58 94 60 92 64 C90 60 86 62 84 66Z" fill="#8f66f5"/>
<ellipse cx="60" cy="76" rx="30" ry="30" fill="url(#{p}b)"/>
<ellipse cx="60" cy="88" rx="18" ry="16" fill="#d9c9ff"/>
<g stroke="#b9a3f5" stroke-width="1.4" stroke-linecap="round"><path d="M50 84 L70 84"/><path d="M48 92 L72 92"/><path d="M51 100 L69 100"/></g>
<path d="M44 52 L40 38 L52 48Z" fill="#ffd36a"/><path d="M76 52 L80 38 L68 48Z" fill="#ffd36a"/>
<path d="M60 46 L56 40 L64 40Z" fill="#c2a8ff"/>
{face(60, 68, gap=11, light=True, mouth="smile")}
<path d="M46 104 l0 4 M74 104 l0 4" stroke="#5a2fc8" stroke-width="6" stroke-linecap="round"/>'''


@pet("atlas", "Atlas", "epic", "A slow, wise turtle who carries the whole world on its back. Loves geography.")
def atlas(p):
    return f'''<defs><clipPath id="{p}c"><path d="M26 82 A34 34 0 0 1 94 82Z"/></clipPath>{grad(p+"o", "#6cc3f0", "#2f7fc4")}</defs>
{shadow(rx=40)}
<path d="M36 90 l-2 10 M52 92 l0 10 M70 92 l0 10 M86 90 l2 10" stroke="#79bd7e" stroke-width="9" stroke-linecap="round"/>
<path d="M96 86 L106 90 L96 92Z" fill="#79bd7e"/>
<path d="M22 88 L98 88" stroke="#6aaa6f" stroke-width="8" stroke-linecap="round"/>
<path d="M26 82 A34 34 0 0 1 94 82Z" fill="url(#{p}o)"/>
<g clip-path="url(#{p}c)" fill="#7fcf7a">
<path d="M34 64 C40 56 50 58 50 66 C48 72 40 74 36 82 C32 78 30 70 34 64Z"/>
<path d="M58 54 C66 50 74 54 72 60 C68 62 64 60 60 64 C56 62 56 58 58 54Z"/>
<path d="M66 70 C74 66 84 70 86 78 C84 82 76 82 72 80 C68 78 64 74 66 70Z"/></g>
<g clip-path="url(#{p}c)" fill="none" stroke="#fff" stroke-opacity=".35" stroke-width="1.2">
<path d="M60 48 L60 84"/><ellipse cx="60" cy="82" rx="16" ry="34"/><path d="M26 70 L94 70"/><path d="M34 58 L86 58"/></g>
<path d="M26 82 A34 34 0 0 1 94 82" fill="none" stroke="#2a6aa6" stroke-width="2"/>
<ellipse cx="46" cy="60" rx="8" ry="3.5" transform="rotate(-35 46 60)" fill="#fff" opacity=".35"/>
<path d="M30 86 C24 84 20 80 18 76" stroke="#86c98a" stroke-width="9" stroke-linecap="round" fill="none"/>
<ellipse cx="16" cy="70" rx="13" ry="12" fill="#86c98a"/>
{face(15, 69, gap=5, r=2.8, blush=False, mouth="smile")}
<ellipse cx="7" cy="74" rx="2.6" ry="1.8" fill="#ff8fa3" opacity=".55"/>'''


# ---------------- Legendary ----------------
@pet("sage", "Sage", "legendary", "An axolotl wizard. Knows a spell for every subject, but only casts them on Fridays.")
def sage(p):
    gills = []
    for side in (-1, 1):
        for i, (dy, ln) in enumerate(((-10, 16), (0, 19), (10, 16))):
            x0 = 60 + side * 26
            gills.append(f'<path d="M{x0} {66+dy} Q{x0+side*ln*.6} {62+dy-6} {x0+side*ln} {66+dy-2}" stroke="#e8638f" stroke-width="6" fill="none" stroke-linecap="round"/>')
    return f'''<defs>{grad(p+"b", "#ffc2d6", "#f28fb1")}{grad(p+"h", "#6a4fd8", "#3a2a8f")}</defs>
{shadow(rx=34)}
<path d="M84 96 C100 100 108 90 104 80" stroke="#f4a3c0" stroke-width="10" fill="none" stroke-linecap="round"/>
{"".join(gills)}
<ellipse cx="60" cy="86" rx="28" ry="20" fill="url(#{p}b)"/>
<ellipse cx="60" cy="68" rx="28" ry="22" fill="url(#{p}b)"/>
<path d="M30 54 C34 48 86 48 90 54 C84 58 36 58 30 54Z" fill="url(#{p}h)"/>
<path d="M38 54 C46 34 56 18 72 10 C70 22 74 38 82 54Z" fill="url(#{p}h)"/>
<path d="M72 10 C76 12 78 8 80 10" stroke="#ffd24a" stroke-width="2" fill="none"/><circle cx="81" cy="10" r="3" fill="#ffd24a"/>
<path d="M58 30 l1.6 3.4 3.6.4 -2.7 2.4.8 3.6 -3.3-1.9 -3.3 1.9.8-3.6 -2.7-2.4 3.6-.4Z" fill="#ffd24a"/>
<circle cx="70" cy="44" r="1.8" fill="#ffd24a"/><circle cx="50" cy="46" r="1.4" fill="#ffd24a"/>
<path d="M32 54 C40 57 80 57 88 54" stroke="#ffd24a" stroke-width="2" fill="none"/>
{face(60, 70, gap=12, mouth="smile", cheek="#ff5f8a")}
<path d="M48 102 l0 4 M72 102 l0 4" stroke="#e88aac" stroke-width="6" stroke-linecap="round"/>'''


@pet("quill", "Quill", "legendary", "A firebird whose tail feathers are writing quills. Rises again after every bad mock exam.")
def quill(p):
    return f'''<defs>{grad(p+"b", "#ffd46a", "#f0742e")}{grad(p+"t", "#ffe9a8", "#e8572a", 0, 0, 1, 0)}</defs>
{shadow(rx=30)}
<g>
<path d="M70 84 C88 92 104 96 114 112 C100 108 84 102 70 92Z" fill="url(#{p}t)"/>
<path d="M68 80 C90 80 108 78 118 90 C104 92 86 92 68 88Z" fill="url(#{p}t)"/>
<path d="M68 76 C86 70 104 62 116 66 C106 76 88 82 68 82Z" fill="url(#{p}t)"/>
<path d="M114 112 l-4 -1 2 -3Z M118 90 l-4 1 1 -4Z M116 66 l-3 3 -1 -4Z" fill="{INK}"/>
<g stroke="#b8441c" stroke-width="1" opacity=".6"><path d="M72 88 L112 109"/><path d="M70 84 L116 90"/><path d="M70 79 L114 67"/></g>
</g>
<g transform="translate(-4 12)"><path d="M50 34 C46 20 52 12 56 14 C54 22 60 24 62 30 C64 22 70 20 72 26 C68 30 66 36 64 40Z" fill="#ff8a3d"/>
<path d="M54 30 C53 24 55 20 57 20 C57 26 60 28 60 32Z" fill="#ffe08a"/></g>
<ellipse cx="56" cy="76" rx="24" ry="28" fill="url(#{p}b)"/>
<path d="M68 78 C76 70 76 60 68 58 C60 66 58 80 62 92 C66 90 68 84 68 78Z" fill="#f59a3a"/>
<ellipse cx="56" cy="86" rx="13" ry="14" fill="#fff1c9"/>
<path d="M38 60 L27 63 L38 66Z" fill="#f2b33a"/><path d="M38 63 L27 63" stroke="#b86d1c" stroke-width="1"/>
<ellipse cx="46" cy="58" rx="3.6" ry="4.2" fill="{INK}"/><circle cx="47.4" cy="56.4" r="1.4" fill="#fff"/>
<ellipse cx="46" cy="67" rx="3.6" ry="2.2" fill="#ff6f8a" opacity=".5"/>
<path d="M50 104 l0 4 M60 104 l0 4" stroke="#e08a2c" stroke-width="2.6" stroke-linecap="round"/>'''


# ---------------- Transcendent ----------------
@pet("halcyon", "Halcyon", "transcendent", "A whale made of night sky that swims between stars. About one crate in ten thousand.")
def halcyon(p):
    stars = [(40, 66, 1.6), (52, 58, 1.2), (66, 62, 1.8), (78, 70, 1.3), (46, 80, 1.1), (72, 84, 1.5), (58, 74, 1.0), (88, 78, 1.2)]
    st = "".join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="#fff"/>' for x, y, r in stars)
    spark = lambda x, y, s: f'<path d="M{x} {y-s} Q{x} {y} {x+s} {y} Q{x} {y} {x} {y+s} Q{x} {y} {x-s} {y} Q{x} {y} {x} {y-s}Z" fill="#fff"/>'
    return f'''<defs>
<linearGradient id="{p}b" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#3b2b8f"/><stop offset=".45" stop-color="#2b6fd6"/><stop offset=".8" stop-color="#2fc4c0"/><stop offset="1" stop-color="#ff9ad5"/></linearGradient>
{rgrad(p+"g", [(0, "#c7b6ff", .55), (.6, "#7fe3ff", .18), (1, "#7fe3ff", 0)])}
<linearGradient id="{p}r" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#ff7ad1"/><stop offset=".33" stop-color="#ffd36a"/><stop offset=".66" stop-color="#6affc9"/><stop offset="1" stop-color="#7aa8ff"/></linearGradient></defs>
<circle cx="60" cy="66" r="56" fill="url(#{p}g)"/>
{shadow(rx=34, cy=110)}
<path d="M88 66 C98 56 106 42 116 40 C112 50 112 56 116 62 C108 62 100 68 94 76Z" fill="url(#{p}b)"/>
<path d="M14 72 C14 50 36 40 60 42 C82 44 96 56 96 72 C96 90 78 100 56 100 C32 100 14 92 14 72Z" fill="url(#{p}b)"/>
<path d="M18 80 C26 94 46 98 60 98 C78 98 90 90 94 80 C80 88 40 90 18 80Z" fill="#cfe9ff" opacity=".85"/>
<g stroke="#9fc3ff" stroke-width="1" opacity=".55"><path d="M26 86 L86 86"/><path d="M30 92 L80 92"/></g>
<g stroke="#fff" stroke-opacity=".5" stroke-width=".9" fill="none"><path d="M40 66 L52 58 L66 62 L78 70 L72 84"/><path d="M52 58 L58 74 L46 80"/></g>
{st}
<path d="M44 86 C46 94 56 96 58 90" fill="#2f7fd8" opacity=".7"/>
<ellipse cx="30" cy="70" rx="3.4" ry="4.2" fill="{INK}"/><circle cx="31.3" cy="68.4" r="1.4" fill="#fff"/>
<ellipse cx="28" cy="78" rx="4" ry="2.4" fill="#ff9ad5" opacity=".7"/>
<path d="M18 80 Q24 84 30 82" stroke="{INK}" stroke-width="1.7" fill="none" stroke-linecap="round"/>
<path d="M40 40 C38 30 44 24 48 28 C50 22 58 24 56 32" stroke="url(#{p}r)" stroke-width="3" fill="none" stroke-linecap="round"/>
{spark(46, 18, 5)}{spark(98, 28, 4)}{spark(16, 44, 3.5)}{spark(104, 96, 3)}'''


@pet("bao", "Bao", "transcendent", "A panda who meditates on a cloud under a paper lantern. Even the longest revision feels calm beside Bao.")
def bao(p):
    spark = lambda x, y, s: f'<path d="M{x} {y-s} Q{x} {y} {x+s} {y} Q{x} {y} {x} {y+s} Q{x} {y} {x-s} {y} Q{x} {y} {x} {y-s}Z" fill="#fff"/>'
    return f"""<defs>
{rgrad(p+"g", [(0, "#ffd1f0", .6), (.55, "#a9f0ff", .2), (1, "#a9f0ff", 0)])}
<linearGradient id="{p}c" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#ffc6ec"/><stop offset=".5" stop-color="#d6f6ff"/><stop offset="1" stop-color="#d9ccff"/></linearGradient>
{rgrad(p+"l", [(0, "#fff7c2", 1), (.7, "#ffb347", 1), (1, "#ff7a3d", 1)])}
<linearGradient id="{p}r" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#ff7ad1"/><stop offset=".33" stop-color="#ffd36a"/><stop offset=".66" stop-color="#6affc9"/><stop offset="1" stop-color="#7aa8ff"/></linearGradient></defs>
<circle cx="60" cy="62" r="56" fill="url(#{p}g)"/>
<path d="M14 104 C10 96 18 88 26 92 C28 84 40 82 44 90 C50 84 62 86 62 94 C68 88 80 88 82 96 C88 90 102 92 102 100 C110 100 112 108 104 110 L20 110 C12 110 10 106 14 104Z" fill="url(#{p}c)"/>
<ellipse cx="60" cy="88" rx="26" ry="16" fill="#fbfbfb"/>
<ellipse cx="38" cy="92" rx="9" ry="7" fill="#26242e"/><ellipse cx="82" cy="92" rx="9" ry="7" fill="#26242e"/>
<ellipse cx="60" cy="74" rx="22" ry="18" fill="#fbfbfb"/>
<path d="M80 84 L100 28" stroke="#6fae52" stroke-width="2.6" stroke-linecap="round"/><path d="M86.5 66 l3 1 M93 48 l3 1" stroke="#4f8a3a" stroke-width="1.4"/>
<path d="M40 72 C34 76 34 86 40 90 L46 86 C44 80 44 76 46 72Z" fill="#26242e"/><path d="M80 72 C86 76 86 86 80 90 L74 86 C76 80 76 76 74 72Z" fill="#26242e"/>
<path d="M42 70 Q60 64 78 70" stroke="url(#{p}r)" stroke-width="3.2" fill="none" stroke-linecap="round"/>
<circle cx="60" cy="46" r="24" fill="#fbfbfb"/>
<circle cx="40" cy="28" r="8.5" fill="#26242e"/><circle cx="80" cy="28" r="8.5" fill="#26242e"/>
<circle cx="40" cy="28" r="1.4" fill="#ffd36a"/><circle cx="82" cy="26" r="1.1" fill="#a9f0ff"/>
<ellipse cx="50" cy="46" rx="7" ry="8.5" transform="rotate(25 50 46)" fill="#26242e"/>
<ellipse cx="70" cy="46" rx="7" ry="8.5" transform="rotate(-25 70 46)" fill="#26242e"/>
{face(60, 46, gap=10, r=3, light=True, mouth="smile", cheek="#ff9ad5")}
<ellipse cx="60" cy="50" rx="2.6" ry="1.8" fill="#26242e"/>
<path d="M100 28 L100 44" stroke="#8a6b3a" stroke-width="1.2"/>
<path d="M94 46 C94 42 106 42 106 46 L107 60 C107 64 93 64 93 60Z" fill="url(#{p}l)"/>
<rect x="94" y="44" width="12" height="2.5" rx="1" fill="#c4452a"/><rect x="93" y="60" width="14" height="2.5" rx="1" fill="#c4452a"/>
<path d="M100 63 L100 68" stroke="#ff7a3d" stroke-width="1.5"/>
{spark(20, 40, 5)}{spark(30, 16, 3)}{spark(106, 82, 3.5)}{spark(14, 70, 2.8)}"""


TIERS = {
    "common": ("Common", 50.0, "#9aa3ad"),
    "uncommon": ("Uncommon", 25.0, "#4cc36a"),
    "rare": ("Rare", 15.0, "#3d8ef0"),
    "epic": ("Epic", 8.0, "#9a6bff"),
    "legendary": ("Legendary", 1.99, "#f2b33a"),
    "transcendent": ("Transcendent", 0.01, "url"),
}


def svg(petd, size=120, extra=""):
    p = petd["id"][:3]
    body = petd["draw"](p)
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 120 120" width="{size}" height="{size}">{body}{extra}</svg>'


def silhouette(petd):
    p = petd["id"][:3] + "s"
    body = petd["draw"](p)
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 120 120"><defs><filter id="{p}f">'
            f'<feColorMatrix type="matrix" values="0 0 0 0 1  0 0 0 0 1  0 0 0 0 1  0 0 0 1 0"/></filter></defs>'
            f'<g filter="url(#{p}f)">{body}</g></svg>')


if __name__ == "__main__":
    for d in PETS:
        open(os.path.join(OUT, d["id"] + ".svg"), "w").write(svg(d))
        open(os.path.join(OUT, d["id"] + "-shadow.svg"), "w").write(silhouette(d))
    print(len(PETS), "pets")
