# ian — personal site

One page. Static HTML, CSS and one plain JS file — no framework, no build step,
no dependencies. The only external request is the webfont stylesheet from Google
Fonts (Fraunces, Newsreader, IBM Plex Mono); drop those two `<link>` tags from
`index.html` and everything falls back to system serif and mono. Open
`index.html` in a browser, or serve the folder with `python3 -m http.server`.

**Domain:** `ianthinks.com` — available as of 2026-11-25, not yet registered.

## files
| file | what it is |
|---|---|
| `index.html` | the whole site: hero, intro, filter chips, every entry |
| `style.css`  | everything visual; the whole palette is variables in the first ~200 lines |
| `app.js`     | theme toggle, filtering, reveal, parallax, progress — then the interactive layer: search palette, sortable tables, charts, code blocks |
| `assets/`    | images you add (the two grid tiles in there are unused now) |
| `build.py`   | optional: bundles the site into one file at `dist/page.html` |
| `make-og.py` | redraws `og.png`, the link-preview card, from the hero itself |
| `og.png`     | generated — don't edit it by hand, re-run `make-og.py` |

## one-file build
The site needs no build step — `index.html`, `style.css` and `app.js` are served
as they are, and that is the normal way to deploy it. But if you want a single
file to email, hand over, or drop into a host that takes one document:

```
python3 build.py
```

That inlines the CSS and JS into `dist/page.html`. The only thing it
still fetches is the webfont stylesheet; delete the font `<link>`s first if you
want a file that touches the network not at all. It opens straight from disk
with no server.

Re-run it after any change to the three source files — `dist/page.html` is
generated, so don't edit it by hand.

The build refuses to write a file that has lost its doctype, charset, viewport
or closing tags, because a hand-made bundle previously had exactly that damage:
it rendered in quirks mode, guessed windows-1252, and printed `Â·` in the
footer. Better to fail the build than to ship that quietly.

## topics
One chronological feed, filterable. Three topics:

| topic | `data-cat` | classes |
|---|---|---|
| Current events | `current` | `c-current` / `d-current` |
| Capital markets | `markets` | `c-markets` / `d-markets` |
| Miscellaneous   | `misc`    | `c-misc` / `d-misc`       |
| Code           | `code`    | `c-code` / `d-code` |

## to add an entry
1. Copy the top `<li class="entry-item">` in `index.html`'s `#feed`.
2. Set `data-cat` to `current`, `markets` or `code`, and match the `cat` span's
   `c-` / `d-` classes to the table above.
3. Write the summary line in `.entry-note` and the whole piece in `.entry-body`.
4. Keep newest first.

A long piece can say more in the closed row: `<b class="entry-hint">` ends the
note with one italic line about what's inside, and a `<span class="entry-tags">`
of 3–6 short `<span>`s sits under it as subject chips (the first picks up the
topic's grey). Both hide themselves once the entry is open, and the narrow
layout drops all but the first three tags.

Everything opens in place — there are no other pages to link to. Chip counts
update themselves, and a topic with no entries greys its chip out.

### what you can put in an entry body
- Paragraphs, links, lists — styled already.
- `<pre><code>…</code></pre>` for a code block. It gets a language label, a copy
  button and light syntax highlighting automatically. Add `data-lang="shell"`
  (or `js`, `python`) on the `<pre>` to skip the guess.
- `<table class="mini">` for a small numbers table. Any table with 2+ body rows
  becomes sortable — click a header to sort, click again to reverse. Numeric
  columns sort as numbers, and blanks or em-dashes always sink to the bottom.
- `<div class="chart">` for an inline chart, configured with data attributes:
  ```html
  <div class="chart" data-kind="line"
       data-values="18,21,19,26,24,31"
       data-labels="Q1,Q2,Q3,Q4,Q1,Q2"
       data-unit="%" data-caption="Revenue growth, year on year"></div>
  ```
  `data-kind` is `line` or `bar`; everything else is optional. It draws in the
  page's ink, reads out values on hover, and is keyboard-navigable with the
  arrow keys. Needs at least two values.
- `<p class="disclaimer">` for the not-advice line on a stocks entry. Add
  `is-top` to move it to the head of the piece instead: it loses the italic
  fine-print look and becomes a bordered note, because a disclaimer the reader
  is meant to read *first* can't look like something to skip.

### long pieces
A piece with sections takes `class="entry-body is-long"` — a wider measure —
and `<h3>` for each section heading (they get a short rule above them in the
topic's grey). `<p class="lede">` sets the opening paragraph slightly larger.

A piece can also open with a display title, which is worth it once the entry is
long enough that the summary row has scrolled out of sight:

```html
<header class="post-header">
  <h2>The title again, big</h2>
  <p class="tagline"><span>Current events</span><span>29 November 2026</span></p>
</header>
```

It's an `<h2>`, not an `<h1>`, so the page keeps exactly one `<h1>` (the hero).
That means `.post-header h2` has to undo the small letterspaced uppercase label
styling that bare `h2` carries everywhere else — it does, so don't restyle it
inline.

Sources normally sit after the `.disclaimer`, and the CSS separates them on
that basis. If the disclaimer has moved to the top, the `Sources` heading
follows `.dateline` instead, and `.entry-body .dateline + h3` gives it the same
rule above.

### the routing figure
The export-controls entry carries `<figure class="route-fig">`, a schematic of
one sale splitting into a paper trail and a physical shipment. It follows the
same rule as everything else here: the three kinds of path differ by **dash
pattern** — solid, long-dash, dotted — not by shade. Below ~560px it scrolls
sideways rather than shrinking, because at full-page scale the 8–10px labels
stop being readable. Don't lower `.route-svg`'s `min-width` to make it fit.

### the CPO diagram
`index.html` carries one hand-drawn interactive figure, `<figure class="cpo">`,
in the optical networking entry. It's a schematic of a co-packaged optics
switch: click any block for an explanation, or run the transmit / receive
buttons to walk a dot through the package step by step. Three rules if you
touch it:
- Every description lives once, in `<dl class="cpo-key">` at the bottom of the
  figure. JS reads it into the read-out panel; with JS off it renders as a
  plain key. Edit the copy there, nowhere else.
- The two invisible `<path class="cpo-rail">` elements (`#cpo-tx`, `#cpo-rx`)
  are what the dot travels along. The step boundaries in `CPO_FLOWS` in
  `app.js` are fractions of those paths — move a block and they need redoing.
- Below ~560px the drawing scrolls sideways and the stage pans itself to
  follow the signal, so don't shrink the SVG's `min-width` to make it fit.

## what's interactive
- **Search** (`⌘K` / `Ctrl K`, or `/`, or the button in the top bar) opens a
  command palette that searches titles, topics, dates, summaries and the full
  body text of every entry. `↑` `↓` move, `↵` opens — which un-filters if
  needed, expands the entry, scrolls to it and flashes it. `?q=export` in the
  URL opens the palette primed with that search, so a search is linkable. The
  button only appears once there is at least one entry.
- **Theme toggle** (top right) cycles Auto → Light → Dark. Auto follows the OS.
  The choice is remembered per browser, and applied before first paint so there's
  no flash of the wrong theme on reload.
- **Filter chips** fade the feed, update the counts, and write the topic to the
  URL — so `…/#markets` is a linkable filtered view. Arrow keys move between chips.
- **Entries open in place** via `<details>`, so they work with JS off and are
  linkable, findable with Cmd+F when open, and printable.
- **Scroll reveal** fades entries in as they arrive, staggered.
- **Hero parallax** separates the ridges as you scroll. The wafer halo breathes,
  the vias pulse, and stars twinkle in dark mode only.
- **Reading progress** bar across the top of the page.
- **Entry open/close is animated** — the height is driven from JS, because
  `<details>` can't animate on its own. With JS off it still opens, instantly.
- **Filtering uses View Transitions** where the browser supports them, so rows
  cross-fade and slide to their new positions instead of snapping. Browsers
  without it fall back to the old fade.

All of it is switched off automatically for anyone with "reduce motion" set in
their OS accessibility settings.

## adding a fourth topic
1. Add `--c-newthing` to the `:root`, `prefers-color-scheme` and
   `:root[data-theme="dark"]` token blocks in `style.css` — all three need it.
   It is a grey, not a hue: pick a step that is not already taken and that is
   not the ink value itself, or the label will compete with the title.
2. Add `.d-newthing` and `.c-newthing` rules next to the others, plus the
   `.entry-item[data-cat="newthing"] .entry { --tint: … }` line. Give
   `.d-newthing` a shape of its own — the four in use are a disc, a diamond,
   a ring and a bar — because the grey alone is not enough to tell topics
   apart, and is no help at all to a reader who cannot separate two greys.
3. Add one `<button class="chip" data-filter="newthing">` to `.filters`.

## the palette
There are two colours on this site: the page and the ink. Light mode is white
paper with near-black ink; dark mode is the same drawing with the two swapped.
Nothing is tinted — every "accent", every topic mark, every chart bar and every
line in the CPO diagram is a step on that one grey ramp, mixed out of `--ink`
and `--bg` so it flips with the theme without a second set of values.

That costs the page its easiest way to tell things apart, so the things that
used to differ by hue now differ by form instead:

| was a colour | is now |
|---|---|
| topic dots | four shapes — disc, diamond, ring, bar |
| links | the rule under them: thin and faint, thick and solid on hover |
| code keywords / strings / numbers | weight, and a faint ground behind strings |
| the diagram's three signal kinds | solid, long-dash, dotted |

Keep that rule when you add anything: if two things need telling apart, give
them different shapes, weights or dash patterns, not two greys.

The toggle in the top bar cycles **auto → light → dark**, with auto following
the OS setting, and remembers the choice in `localStorage`. The disc on the
button is the page in miniature — split for auto, all paper for light, all ink
for dark. A tiny inline script in `<head>` applies a stored choice before first
paint so the page never flashes the wrong polarity.

## the artwork
All original SVG — no stock photos, no licensing, no external requests.
The hero is inlined in `index.html` and drawn with CSS classes rather than fixed
fills, so it repaints for dark mode: in light it reads as a silver-gelatin print
(pale sky, white sun, black ridges), in dark as the same scene at night. Ridge
shapes are the `<path class="ridge-N">` lines. The `.hero-scrim` div keeps the
title legible — don't remove it.

## the link-preview card
`og.png` is the 1200x630 image that Slack, iMessage and every social site show
when someone pastes a link. It is generated, not drawn:

```
python3 make-og.py
```

That lifts the hero straight out of `index.html`, inlines `style.css`, forces
dark mode and photographs the result with headless Chrome. `--light` draws the
other polarity, and `--out somewhere.png` writes elsewhere so you can look
before overwriting. It needs Chrome (or Chromium, Edge, Brave) installed, and
the network, because the title is set in a webfont.

Re-run it after any change to the hero artwork or the palette. The reason it
exists is that the hand-made card did not get re-run: `og.png` was still warm
and orange a whole redesign after the page had gone black and white, so every
link preview advertised a site that no longer existed.

## before going public
- [ ] Register `ianthinks.com` (Cloudflare Registrar, at cost, ~$10/yr)
- [ ] Set up `Inquiry@ianthinks.com` — `./setup-email-routing.sh`, see **email**
      below (needs the domain registered first, so it waits on the line above)
- [ ] Paste real entries into `#feed` (patterns in `_entry-examples.html`)
- [ ] Delete `<meta name="robots" content="noindex, nofollow">`
- [ ] Uncomment the canonical/og block in `index.html`

## deploying
Cloudflare Pages, free:
1. Register the domain at Cloudflare Registrar — DNS lands in the right account.
2. Pages → Create → "Upload assets" → drag this folder in.
3. Custom domains → add `ianthinks.com`.

**Keep it private:** Cloudflare Access (Zero Trust) puts a login in front of the
whole site — free tier, allow-list your own email. Set it up before attaching the
domain if you want zero public exposure.

## email
`Inquiry@ianthinks.com` forwards to the Gmail account through Cloudflare Email
Routing — free, and there is no mailbox to run. `setup-email-routing.sh` does
the whole setup against the API rather than the dashboard, so it is repeatable
and the settings are written down somewhere:

```
export CF_API_TOKEN='...'
./setup-email-routing.sh
```

The token is a custom one from the Cloudflare dashboard, scoped to this zone
and this account, carrying four permissions: Email Routing Addresses Edit,
Email Routing Rules Edit, Zone Settings Edit, Zone Read. The script reads it
from the environment and never writes it anywhere.

It takes two passes. The first adds the destination address and enables
routing, then stops — Cloudflare rejects a forward rule to an address nobody
has verified yet. Click the link in the verification email that lands in the
Gmail account, then run it again. Every step checks the current state before it
acts, so a second run changes nothing that is already done.

It also stops and asks if the zone already carries MX records pointing anywhere
other than Cloudflare, because enabling Email Routing takes ownership of the
zone's MX records and would otherwise silently break whatever receives mail for
the domain today.

Routing is receive-only: mail arrives in Gmail, but replies leave as the Gmail
address unless Gmail's "Send mail as" is set up with an SMTP relay on top. That
is a separate job and this script does not do it.

## notes
- Type is Fraunces (titles), Newsreader (body) and IBM Plex Mono (labels),
  loaded from Google Fonts. Remove the two font `<link>` tags in `index.html`
  to go fully request-free; the stack falls back to Georgia and the system mono.
- The interactive layer is defensive: no entries means no search button, a
  table with one row isn't made sortable, a chart with fewer than two values is
  left alone, and the copy button falls back to selecting the text if the
  clipboard API is blocked.
- If a CSS edit doesn't show up locally, it's browser cache — hard-refresh
  (Cmd+Shift+R). Cloudflare handles this correctly on deploy.
