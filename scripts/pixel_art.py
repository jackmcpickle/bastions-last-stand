"""Render original, nearest-neighbour sprites and the dusk valley. Run from repo root."""

from random import Random

from PIL import Image, ImageDraw

out = "assets/pixel/"


def landscape(dark: bool) -> None:
    rng = Random(43)
    sky = Image.new("RGB", (320, 180))
    d = ImageDraw.Draw(sky, "RGBA")
    zenith, horizon = (
        ((12, 15, 47), (179, 68, 124)) if dark else ((30, 40, 86), (255, 163, 95))
    )
    glow = "#ad98ff" if dark else "#ffdb83"
    for y in range(180):
        t = min(1, (y // 2) * 2 / 88)
        d.line(
            (0, y, 319, y),
            tuple(int(a + (b - a) * t) for a, b in zip(zenith, horizon, strict=True)),
        )
    for _ in range(160):
        d.point((rng.randrange(320), rng.randrange(64)), "#fff3d8aa")
    for radius in range(76, 23, -4):
        d.circle((160, 43), radius, glow + "0d")
    d.circle((160, 43), 32, outline=glow + "90")
    d.circle((160, 43), 26, "#efe1ff" if dark else "#fff3b7")
    if dark:
        d.circle((167, 38), 23, "#392753")
    for _ in range(42):
        x, y = rng.randrange(-20, 320), rng.randrange(34, 83)
        width = rng.randrange(8, 43)
        d.rectangle((x, y, x + width, y + 1), glow + "40")
        d.line((x + 6, y - 1, x + width // 2 + 6, y - 1), glow + "54")
    layers = (
        ["#703967", "#462955", "#2c214a", "#191934", "#0d1025"]
        if dark
        else ["#af6076", "#794970", "#48365d", "#252744", "#10182e"]
    )
    for i, c in enumerate(layers):
        ridge = 0
        for x in range(0, 320, 2):
            ridge = max(-13, min(13, ridge + rng.randint(-2, 2)))
            y = 89 + i * 19 - abs(x - 160) // 6 + ridge
            d.rectangle((x, y, x + 1, 179), c)
            if i >= 2 and rng.random() < 0.47:
                h = rng.randrange(10, 10 + i * 7)
                for j in range(3):
                    w = 2 + j
                    top = y - h + j * h // 4
                    d.polygon(
                        [(x, top), (x - w, top + h // 2), (x + w, top + h // 2)], c
                    )
        if i == 1:
            for x in [32, 42, 50, 262, 277, 286]:
                y = rng.randrange(46, 70)
                d.rectangle((x - 4, y, x + 4, 105), c)
                d.polygon([(x - 6, y), (x, y - 15), (x + 6, y)], c)
                for k in range(3):
                    d.rectangle((x - 1, y + 3 + k * 6, x, y + 5 + k * 6), glow)
    sky.save(out + ("night.png" if dark else "valley.png"))


def battlefield(dark: bool) -> None:
    # One static texture replaces hundreds of per-frame grass and tile draws.
    rng = Random(52)
    board = Image.new("RGB", (680, 680), "#18172b")
    d = ImageDraw.Draw(board, "RGBA")
    shades = ("#39435c", "#414b65") if dark else ("#325953", "#3b6359")
    for x in range(0, 680, 68):
        for y in range(0, 680, 68):
            d.rectangle((x, y, x + 66, y + 66), shades[((x + y) // 68) % 2])
            d.line((x, y, x + 66, y), "#ffefcc28", 2)
            d.rectangle((x, y + 63, x + 66, y + 66), "#10132844")
            for _ in range(5):
                a, b = x + rng.randrange(6, 59), y + rng.randrange(8, 59)
                d.rectangle((a - 3, b, a + 4, b + 1), "#10132839")
                d.line([(a - 2, b - 3), (a, b), (a + 3, b - 5)], "#fffab729", 2)
    board.save(out + ("slate.png" if dark else "meadow.png"))


for night in (False, True):
    landscape(night)
    battlefield(night)

palette = dict(
    zip(
        "kshwrgypbt",
        [
            "#16162e",
            "#384061",
            "#8486a2",
            "#fff1cd",
            "#be425e",
            "#f68251",
            "#ffd462",
            "#784782",
            "#37afb7",
            "#89f8df",
        ],
        strict=True,
    )
)


def sprite(name, rows):
    im = Image.new("RGBA", (16, 16))
    for y, row in enumerate(rows.strip().splitlines()):
        for x, key in enumerate(row):
            if key in palette:
                im.putpixel(
                    (x + (16 - len(row)) // 2, y + 16 - len(rows.strip().splitlines())),
                    (*bytes.fromhex(palette[key][1:]), 255),
                )
    im.save(out + name + ".png")


sprite(
    "keep",
    """
.......kyyyyyk..
.......krrrgk...
.......krkk.....
......kyyk......
..k..kgyygk..k..
.kykkgrrrrgkkyk.
kgrgkkkkkkkkgrgk
krrrkwhhhsskrrrk
kkkkswskkhsskkkk
kwhskwhyyhsskhsk
kwkskkhhhhkkkskk
kwhhwkkkkkkhhssk
kwhhkkgyygkkhhsk
khhhksgwwgkshhsk
kssskkgyygkksssk
kkkkkkkkkkkkkkkk
""",
)
# Each side's own castle. Same canvas, anchor and single frame as the keep above.
sprite(
    "keep_light",
    """
.....yyyyyy.....
....y..tt..y....
.....yytwyy.....
......kwwk......
.....kywwyk.....
.....kwwwhk.....
.....kwbwhk.....
.k...kwbwhk...k.
kyk.kyyyyyyk.kyk
kwk.kwwwwwhk.khk
kwk.kwwbbwhk.khk
kwhkkwwbbwhkkwhk
kwhykwwwwwhkywhk
kwhykwwkkwhkywhk
kyyyywwkkwhyyyyk
kkkkkkkkkkkkkkkk
""",
)
sprite(
    "keep_dark",
    """
......yyy.......
.....yy.........
.k....yyy.....k.
.k.....kk.....k.
kpk...kppk...kpk
kpk..kppssk..kpk
kpsk.kprrsk.kpsk
kpsk.kprrsk.kpsk
krskkkpssskkkrsk
kpskpkpssskskpsk
kpskskprrskskpsk
kpsskpssssskpssk
kpssspskkspssssk
kprsspkrrkssrssk
kpssspkrrkpssssk
kkkkkkkkkkkkkkkk
""",
)
base = """
.khhhhhhhhhhk.
.kssshhhhsssk.
..kwhhkkhhsk..
..kwhskkhhsk..
..khhhhhsssk..
.kwhhshhhsssk.
.khhhshhssssk.
kkkkkkkkkkkkkk"""
caps = {
    "archer": """
......kyk.....
.....kgygk....
....kggrrgk...
...kggrrrrgk..
..kggrrrprrgk.
.kggrrrppprrgk
kkkkkkkkkkkkkk
kwhhkkkkhhsssk""",
    "cannon": """
.......kkkkk..
......khwwhsk.
.....khskkkhsk
....khhskkkssk
..kkhhsskkksk.
.kgyghsssssk..
kgyyygssssk...
.krgrkkkkkk...""",
    "support": """
...kykkkkkkk..
...kyktttttbk.
...kykbbwtbbk.
...kykbwwwbbk.
...kykbbwtbbk.
...kykbbkkbbk.
...kykkk..kk..
..khhhhhhhhk..""",
    "flame": """
.......krk....
......kggk....
....kkgygkk...
...krgyyygrk..
...kgywwyygk..
...krgyyygrk..
..kykkkkkkkyk.
..kgyyyyyygk..""",
    "lightning": """
........kyyk..
.......kyyk...
......kywk....
.....kyyyyyk..
.......kyyk...
......kyyk....
..kppkykpppk..
.khwwhwwhwwhk.""",
    "frost": """
......ktk.....
.....ktwtk....
..k.kttwtbk.k.
.ktkktwwtbkktk
.kbtktwtbktbk.
..kbktttbkbk..
...kbbbbbbk...
..kttttttttk..""",
}
for name, cap in caps.items():
    sprite(name, cap + base)
sprite(
    "wall",
    """
kkkkkkkkkkkkkk
kwwwwwwhhhhhhk
khhhhhhssssssk
kkkkkkkkkkkkkk
kwhskwhhhskhsk
khsskhhhsskhsk
kkkkkkkkkkkkkk
kwhhhhskwhhhsk
kshhssskshhssk
kkkkkkkkkkkkkk""",
)
sprite(
    "grunt",
    """
..k.......k..
.kwk.kkk.kwk.
.khyrrrrryhk.
..krgggrrrk..
..krkkkkkrk..
..kkyykyykk..
.krrkkkkkrrk.
kgrrgyyygrrrk
.kkrrrprrrkk.
..ksskkkssk..
..kkk...kkk..""",
)
sprite(
    "runner",
    """
.........kkk.
..kk...kggk..
...kgkkgyyk..
...kggggggrk.
..kgyykkkrrk.
kkkgkkwwkgrrk
.krrrgkkkrrk.
..kkrrgggkk..
..kgkkkkrk...
.kkk...kkk...""",
)
sprite(
    "swarm",
    """
ktk...ktk
kbtkrktbk
.krryrrk.
..kyyyk..
..krrrk..
...kkk...""",
)
sprite(
    "swarm_queen",
    """
...ky..yy..yk...
...kyyyyyyyyk...
....krrrrrrk....
k..kgrrrrrrgk..k
kwkkkyykkyykkkwk
ktbkrrrrrrrrkctk
kttkkgyyyygkkttk
.kbkppgyygppkbk.
..kgpppyypppgk..
.krrgyyyyyygrrk.
kkrkppprrpppkrkk
..kkgyyyyyygkk..
...kkppppppkk...
....kkrrrrkk....
......kyyk......
.......kk.......""".replace("c", "b"),
)

# Campaign variants share silhouettes by movement class and use distinct crest colours.
for name, source, accent in [
    ("tank", "grunt", "8895b0"),
    ("shielded", "grunt", "5576e8"),
    ("breaker", "grunt", "ff772b"),
    ("healer", "grunt", "26d991"),
    ("stealth", "runner", "8167b3"),
    ("flyer", "swarm", "8cdcff"),
    ("mini", "swarm", "ff985d"),
    ("splitter", "grunt", "acdf59"),
    ("regen", "grunt", "4accc7"),
    ("siege_golem", "grunt", "a36a45"),
    ("battering_ram", "runner", "be885b"),
    ("frost_wyrm", "swarm_queen", "57ceff"),
    ("phase_phantom", "swarm_queen", "be84f8"),
    ("boss_golem", "grunt", "ffb639"),
    ("iron_colossus", "grunt", "d6e3f4"),
    ("necromancer", "swarm_queen", "84ef96"),
]:
    im = Image.open(out + source + ".png").convert("RGBA")
    ink = bytes.fromhex(accent)
    for x in range(16):
        for y in range(16):
            pixel = im.getpixel((x, y))
            assert isinstance(pixel, tuple)
            if bytes(pixel[:3]).hex() in ("be425e", "f68251"):
                im.putpixel((x, y), (*ink, 255))
    if name == "healer":
        pen = ImageDraw.Draw(im)
        pen.rectangle((7, 3, 8, 8), "white")
        pen.rectangle((5, 5, 10, 6), "white")
    im.save(out + name + ".png")
