# Inspiration art

Generated vector placeholders (`tools/art/make_inspiration_art.py`) that show
the size, anchor and mood each piece needs. Open the SVGs in Inkscape or
import them into Krita as a reference layer, then paint the real piece on the
matching template in `art_templates/`.

Rebuild after changing the generator:

    python3 tools/art/make_inspiration_art.py
    python3 tools/art/make_location_art.py
    node tools/art/render_svgs.js --sheet /tmp/sheet.png

The PNGs land in `assets/Images/explore/`; see `docs/ART_PIPELINE.md`.
