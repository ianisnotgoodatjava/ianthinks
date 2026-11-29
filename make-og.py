#!/usr/bin/env python3
"""Redraw og.png — the 1200x630 card that link previews show.

    python3 make-og.py

It does not draw anything of its own. It lifts the hero straight out of
index.html, inlines style.css, forces dark mode, and photographs the result
with headless Chrome, so the card cannot drift away from the site the way the
hand-made one did: the old og.png was still warm and orange a whole redesign
after the page had gone black and white.

Re-run it whenever the hero artwork or the palette changes.

    --light   draw the light polarity instead
    --out F   write somewhere else (handy for a look before overwriting)
"""

import io
import os
import re
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
WIDTH, HEIGHT = 1200, 630

CHROMES = (
    "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
    "/Applications/Chromium.app/Contents/MacOS/Chromium",
    "/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge",
    "/Applications/Brave Browser.app/Contents/MacOS/Brave Browser",
)

# The hero is drawn to a 800x400 viewBox and the card is wider than that, so
# the drawing covers the frame and gives up a little off the top and bottom
# rather than sitting letterboxed in it.
FRAME = """
  html, body {
    margin: 0;
    width: %(w)spx;
    height: %(h)spx;
    overflow: hidden;
    background: var(--bg);
  }
  .hero {
    position: relative;
    margin: 0;
    width: %(w)spx;
    height: %(h)spx;
    border-radius: 0;
    box-shadow: none;
  }
  .hero::after { display: none; }       /* no inner hairline on a full bleed */
  .hero svg { width: 100%%; height: 100%%; }

  /* A screenshot catches one frame of an animation, and which frame is
     anybody's guess. Hold every element at its resting state instead. */
  *, *::before, *::after { animation: none !important; }

  /* The ping ring only exists mid-flight; frozen at its start radius it
     just doubles the inner ring, so drop it from the still. */
  .h-ping { display: none; }

  .hero-text { bottom: 3.2rem; left: 3.6rem; right: 3.6rem; }
  .hero-text h1 { font-size: 7.4rem; margin-bottom: .75rem; }
  .tagline { font-size: .95rem; gap: .4rem 1.1rem; }
  .tagline span:not(:last-child)::after { right: -.72rem; width: 4px; height: 4px; }
""" % {"w": WIDTH, "h": HEIGHT}


def read(name):
    with io.open(os.path.join(HERE, name), encoding="utf-8") as fh:
        return fh.read()


def hero_markup(html):
    """Everything from <div class="hero"> to the <div> that closes it."""
    start = html.index('<div class="hero"')
    depth, i = 0, start
    for m in re.finditer(r"<(/?)div\b", html[start:]):
        depth += -1 if m.group(1) else 1
        if depth == 0:
            i = start + m.end()
            break
    else:
        sys.exit("make-og: could not find the end of the hero block")
    block = html[start:html.index(">", i) + 1]

    # cover the frame instead of fitting inside it
    if "preserveAspectRatio" not in block:
        block = block.replace("<svg ", '<svg preserveAspectRatio="xMidYMid slice" ', 1)
    return block


def find_chrome():
    for path in CHROMES:
        if os.path.exists(path):
            return path
    found = shutil.which("chromium") or shutil.which("google-chrome")
    if found:
        return found
    sys.exit("make-og: no Chrome-family browser found to render with.\n"
             "        Install Google Chrome, or render og.html by hand.")


def main():
    args = sys.argv[1:]
    theme = "light" if "--light" in args else "dark"
    out = os.path.join(HERE, "og.png")
    if "--out" in args:
        out = os.path.abspath(args[args.index("--out") + 1])

    html = read("index.html")
    fonts = re.search(r'<link rel="stylesheet" href="https://fonts\.googleapis[^>]*>', html)

    page = (
        '<!doctype html>\n<html lang="en" data-theme="%s">\n<head>\n'
        '<meta charset="utf-8">\n%s\n<style>\n%s\n%s\n</style>\n</head>\n'
        '<body>\n%s\n</body>\n</html>\n'
        % (theme, fonts.group(0) if fonts else "",
           read("style.css").strip(), FRAME, hero_markup(html))
    )

    work = tempfile.mkdtemp(prefix="og-")
    try:
        src = os.path.join(work, "og.html")
        with io.open(src, "w", encoding="utf-8") as fh:
            fh.write(page)

        shot = os.path.join(work, "shot.png")
        subprocess.check_call([
            find_chrome(),
            "--headless=new",
            "--disable-gpu",
            "--hide-scrollbars",
            "--force-device-scale-factor=1",
            # the webfonts come off the network; give them time to arrive
            "--virtual-time-budget=8000",
            "--user-data-dir=" + os.path.join(work, "profile"),
            "--window-size=%d,%d" % (WIDTH, HEIGHT),
            "--screenshot=" + shot,
            "file://" + src,
        ], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

        if not os.path.exists(shot) or os.path.getsize(shot) < 4096:
            sys.exit("make-og: Chrome wrote no usable screenshot")
        shutil.move(shot, out)
    finally:
        shutil.rmtree(work, ignore_errors=True)

    print("wrote %s  (%dx%d, %s, %.0f KB)"
          % (os.path.relpath(out, HERE), WIDTH, HEIGHT, theme,
             os.path.getsize(out) / 1024.0))


if __name__ == "__main__":
    main()
