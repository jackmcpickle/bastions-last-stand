"""Render original, nearest-neighbour sprites and the dusk valley. Run from repo root."""

from random import Random

from PIL import Image, ImageDraw

rng = Random(43)
out = "assets/pixel/"
sky = Image.new("RGB", (320, 180))
d = ImageDraw.Draw(sky)
for y in range(180):
    t = min(1, (y // 3) * 3 / 94)
    d.line(
        (0, y, 319, y),
        tuple(
            int(a + (b - a) * t)
            for a, b in zip((34, 30, 70), (255, 148, 104), strict=True)
        ),
    )
for _ in range(100):
    d.point((rng.randrange(320), rng.randrange(54)), "#fed9b1")
d.ellipse((21, 23, 54, 56), "#ffe1a0")
for _ in range(42):
    x, y = rng.randrange(320), rng.randrange(35, 77)
    d.rectangle((x, y, x + rng.randrange(5, 38), y + 1), "#ee9285")
for i, c in enumerate(["#985679", "#653f69", "#41355d", "#242744", "#12192f"]):
    y = 78 + i * 20
    for x in range(0, 320, 2):
        y = min(97 + i * 20, max(51 + i * 20, y + rng.randint(-2, 2)))
        d.rectangle((x, y, x + 1, 179), c)
        if i > 1 and rng.random() < 0.55:
            h = rng.randrange(8, 34)
            for j in range(3):
                w = 2 + j
                top = y - h + j * h // 4
                d.polygon([(x, top), (x - w, top + h // 2), (x + w, top + h // 2)], c)
sky.save(out + "valley.png")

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
