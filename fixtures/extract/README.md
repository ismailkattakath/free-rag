# Extraction snapshot fixtures

Each `<name>.html` is a saved page; `<name>.md` is what `ingest.py` makes of it
(`render_body(extract(html, url))`), recorded. `check_extract.py` re-extracts every fixture and
fails on any difference, so a flake.lock bump that moves trafilatura turns CI red instead of
silently changing what a re-ingest uploads.

**When it goes red:** the extractor changed. Run the bench, re-ingest, run the bench again
(CLAUDE.md § Verifying a change), and only then re-record:

```bash
nix develop --command python3 check_extract.py --update
```

The URL each fixture is extracted under is the `Source:` line of its `.md`.

**Source and licence:** `event-objects.html` is
<https://developers.google.com/workspace/add-ons/studio/event-objects>, saved 2026-12-28 with
`<script>`, `<style>`, `<svg>` and `<noscript>` blocks removed (the extracted output is
byte-identical to the full page's). Google's page content is licensed under
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/); code samples under
[Apache 2.0](https://www.apache.org/licenses/LICENSE-2.0).
