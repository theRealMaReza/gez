#!/usr/bin/env python3
"""Builds the website trailer from the paintings and CI's game footage.

    python3 tools/trailer/assemble.py <footage-dir> <out.mp4>

<footage-dir> holds the clips from the `trailer-footage` branch, which CI's
"Record trailer footage" job makes (gh workflow run ci.yml -f only=trailer):
01_chart_zoom.mp4 ... 10_timelapse.mp4. Needs ffmpeg and Pillow.

About 10 seconds of the owner's paintings, then the real game with short
captions, then an end card; the choir and sound effects run underneath
(choir: "Touchstone (vocals only)" by SondreDrakensson, CC BY 4.0).
"""
import os
import subprocess
import sys
import tempfile

from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.join(HERE, "assets")
FONTS = os.path.join(HERE, "..", "..", "godot", "assets", "fonts")
W, H, FPS = 1920, 1080, 30
GOLD = (225, 190, 123)

# (kind, source, seconds, eyebrow, title)
PLAN = [
    ("paint", "painting_01_boy.jpg", 2.4, "Edirne · Childhood", "A boy studies a dream."),
    ("paint", "painting_02_sultan.jpg", 2.3, "Spring 1453", "No longer a game."),
    ("paint", "painting_03_walls.jpg", 2.1, "The Theodosian Walls", "The walls shatter."),
    ("paint", "painting_04_city.jpg", 2.1, "30 May 1453", "The city falls."),
    ("paint", "painting_05_throne.jpg", 2.4, "", "And the world is open."),
    ("clip", "01_chart_zoom", 6.5, "The World of 1453", "415 realms, from Portugal to Japan"),
    ("clip", "02_constantinople", 4.5, "Konstantiniyye", "Rule every province"),
    ("clip", "03_venice", 3.6, "Venice", "Trade by land and sea"),
    ("clip", "04_cologne", 2.8, "The Holy Roman Empire", "Seven electors choose an emperor"),
    ("clip", "05_imperial_diet", 4.0, "", ""),
    ("clip", "06_kyoto", 2.8, "Japan", "Keep the shugo loyal to the Bakufu"),
    ("clip", "07_bakufu", 4.0, "", ""),
    ("clip", "08_beijing", 2.8, "Ming China", "The Son of Heaven receives tribute"),
    ("clip", "09_tributary_court", 4.0, "", ""),
    ("clip", "10_timelapse", 6.5, "1453 – 1600", "^Write your own history"),
    ("end", "painting_05_throne.jpg", 4.5, "", ""),
]
XFADE = 0.45


def font(name, size):
    return ImageFont.truetype(os.path.join(FONTS, name), size)



def caption_png(path, eyebrow, title):
    """Bottom-left caption on a soft dark gradient (transparent elsewhere).
    A title starting with ^ goes at the top instead (below the game's top bar)."""
    top = title.startswith("^")
    title = title.lstrip("^")
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    grad = Image.new("L", (W, 360))
    gd = ImageDraw.Draw(grad)
    for y in range(360):
        gd.line([(0, y), (W, y)], fill=int(215 * (y / 359) ** 1.5))
    shade = Image.new("RGBA", (W, 360), (8, 6, 7, 255))
    shade.putalpha(grad)
    if top:
        shade = shade.transpose(Image.FLIP_TOP_BOTTOM)
        img.alpha_composite(shade, (0, 60))
        x, y = 110, 240
    else:
        img.alpha_composite(shade, (0, H - 360))
        x, y = 110, H - 150
    ef, tf = font("Cinzel.ttf", 30), font("EBGaramond.ttf", 66)
    # A soft shadow under the words so they read over bright land.
    sh = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sd = ImageDraw.Draw(sh)
    if eyebrow:
        sd.text((x, y - 58), eyebrow.upper(), font=ef, fill=(0, 0, 0, 230))
    sd.text((x, y - 12), title, font=tf, fill=(0, 0, 0, 230))
    img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(7)))
    d = ImageDraw.Draw(img)
    if eyebrow:
        d.text((x, y - 58), eyebrow.upper(), font=ef, fill=GOLD + (255,))
    d.text((x, y - 12), title, font=tf, fill=(255, 255, 255, 255))
    img.save(path)


def end_card(path, painting):
    bg = Image.open(os.path.join(ASSETS, painting)).convert("RGB").resize((W, H))
    bg = bg.filter(ImageFilter.GaussianBlur(6))
    bg = Image.blend(bg, Image.new("RGB", (W, H), (10, 8, 9)), 0.72)
    d = ImageDraw.Draw(bg)

    def centre(text, f, y, fill):
        w = d.textlength(text, font=f)
        d.text(((W - w) / 2, y), text, font=f, fill=fill)

    centre("G E Z", font("Cinzel.ttf", 190), 300, (255, 255, 255))
    d.line([(W / 2 - 160, 545), (W / 2 + 160, 545)], fill=GOLD, width=2)
    centre("Grand strategy from 30 May 1453", font("EBGaramond.ttf", 56), 580, (240, 236, 230))
    centre("FREE ALPHA  ·  MAC  ·  WINDOWS  ·  LINUX", font("Cinzel.ttf", 34), 690, GOLD)
    centre("therealmareza.github.io", font("EBGaramond.ttf", 44), 770, (200, 194, 198))
    bg.save(path, quality=95)


def run(args):
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y"] + args, check=True)


def segment(tmp, i, kind, src, secs, eyebrow, title, footage):
    out = os.path.join(tmp, f"seg{i:02d}.mp4")
    n = int(round(secs * FPS))
    norm = f"scale={W}:{H}:force_original_aspect_ratio=increase,crop={W}:{H},fps={FPS},format=yuv420p,setsar=1"
    if kind == "paint":
        # Slow push-in: upscale first so the zoom does not jitter.
        zoom = (f"scale=3840:2160,zoompan=z='1.0+0.07*on/{n}':x='iw/2-(iw/zoom/2)':"
                f"y='ih/2-(ih/zoom/2)':d={n}:s={W}x{H}:fps={FPS}")
        inputs = ["-loop", "1", "-framerate", str(FPS), "-i", os.path.join(ASSETS, src)]
        base = f"[0]{zoom},format=yuv420p,setsar=1[v]"
    elif kind == "end":
        card = os.path.join(tmp, "end.jpg")
        end_card(card, src)
        inputs = ["-loop", "1", "-framerate", str(FPS), "-i", card]
        base = f"[0]{norm}[v]"
    else:
        clip = os.path.join(footage, src + ".mp4")
        inputs = ["-i", clip]
        base = f"[0]{norm},trim=duration={secs},setpts=PTS-STARTPTS[v]"
    filt = base
    if title:
        cap = os.path.join(tmp, f"cap{i:02d}.png")
        caption_png(cap, eyebrow, title)
        inputs += ["-loop", "1", "-framerate", str(FPS), "-i", cap]
        filt += (f";[1]format=rgba,fade=in:st=0.35:d=0.45:alpha=1,"
                 f"fade=out:st={secs - 0.75:.2f}:d=0.4:alpha=1[c];[v][c]overlay=format=auto,format=yuv420p[o]")
        last = "[o]"
    else:
        last = "[v]"
    run(inputs + ["-filter_complex", filt, "-map", last, "-t", f"{secs}", "-r", str(FPS),
                  "-c:v", "libx264", "-preset", "medium", "-crf", "15", "-pix_fmt", "yuv420p", out])
    return out


def main():
    footage, out = sys.argv[1], sys.argv[2]
    with tempfile.TemporaryDirectory() as tmp:
        segs = [segment(tmp, i, *p, footage) for i, p in enumerate(PLAN)]
        # Chain crossfades: paintings dissolve, painting to game dips to black.
        inputs, parts, t = [], [], 0.0
        for s in segs:
            inputs += ["-i", s]
        prev = "[0:v]"
        t = PLAN[0][2]
        for i in range(1, len(segs)):
            kind_prev, kind = PLAN[i - 1][0], PLAN[i][0]
            trans = "fadeblack" if kind_prev != kind else "fade"
            dur = 0.7 if trans == "fadeblack" else XFADE
            off = t - dur
            lab = f"[x{i}]"
            parts.append(f"{prev}[{i}:v]xfade=transition={trans}:duration={dur}:offset={off:.3f}{lab}")
            prev = lab
            t = off + PLAN[i][2]
        total = t
        # Sound: the 40 s choir track, then its middle again, crossfaded, faded out at the end.
        audio = os.path.join(ASSETS, "choir_and_sfx.m4a")
        inputs += ["-i", audio, "-i", audio]
        a0, a1 = len(segs), len(segs) + 1
        parts.append(f"[{a0}:a]atrim=0:39.2,asetpts=PTS-STARTPTS[a0]")
        parts.append(f"[{a1}:a]atrim=12:39.2,asetpts=PTS-STARTPTS[a1]")
        parts.append(f"[a0][a1]acrossfade=d=2.5[am];[am]atrim=0:{total:.3f},"
                     f"afade=t=in:d=0.6,afade=t=out:st={total - 3.0:.3f}:d=3.0[a]")
        run(inputs + ["-filter_complex", ";".join(parts), "-map", prev, "-map", "[a]",
                      "-c:v", "libx264", "-preset", "slow", "-crf", "23", "-maxrate", "4M", "-bufsize", "8M", "-pix_fmt", "yuv420p",
                      "-movflags", "+faststart", "-c:a", "aac", "-b:a", "160k", "-t", f"{total:.3f}", out])
        print(f"trailer: {out} ({total:.1f} s)")


if __name__ == "__main__":
    main()
