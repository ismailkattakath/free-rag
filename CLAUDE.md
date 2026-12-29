# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

A web-documentation ingestion pipeline. It fetches pages, keeps only the article body, and
uploads each page as ONE item to the operator's **private Cloudflare AI Search instance** `rag`
(namespace `default`), which chunks and embeds it server-side. Seeded with the Google Workspace
Studio developer docs and the nix-darwin option manual.

The operator's motto (`~/.claude/CLAUDE.md` § Motto) governs work here — **referenced, not
restated**, because a second copy of a rule is exactly what that rule forbids.

## Commands

**The commands live in [README.md § Usage](README.md#usage)** (dry run, ingest, parallel
ingest, contract tests, bench), not here, so there is one copy. Two rules on top:

- **Dry-run first** (`--dry-run` needs no credentials and uploads nothing).
- **`nix develop` is the shell for anything ad-hoc.** `ingest.py` is not runnable under a bare
  `python3` (trafilatura comes from the flake). `test_ingest.py` is the whole suite; there is
  no test runner.

## Architecture

| Layer | Implementation | Owned here? |
|---|---|---|
| fetch | `urllib` + retry (`fetch()`) | yes |
| extract | **trafilatura** → markdown, article body only | no |
| item | `item_key()` + `render_body()` — the corpus export's key and body format | **yes — must match the export byte for byte** |
| upload | stdlib multipart POST to `.../instances/rag/items`, retry 429/5xx (`upload()`) | yes |
| chunk + embed + index | **AI Search**, server-side (pinned embedding model, hybrid index) | no |

**The instance is not this repo's to define.** It is declared in nix-config's
`infra/cloudflare/ai-search.nix` (stack `cf-ai-search`): managed upload storage, five
filterable metadata fields (`corpus`, `source`, `url`, `repo`, `title`), public endpoint off.
Content never enters a repo; it arrives through the items API.

**Credentials.** Token: `$CLOUDFLARE_AI_SEARCH_TOKEN`, else the macOS login Keychain item
`cf:cloudflare.com:ai-search` (read to USE it — never print or log it). Account id:
`$CF_ACCOUNT_ID`, required for a real run; it is per-person data and is never hardcoded.

`sources/*.txt` is one URL per line, `#` comments allowed. Its header records the command that
derived it, so the list is reproducible rather than hand-maintained.

## Gotchas

- **Never change `item_key()` or `render_body()`.** They are the export's formula verbatim. A
  key that differs by one byte makes a re-ingest ADD a second item for the page instead of
  replacing it, and the stale copy keeps answering queries. `test_ingest.py` pins a verified
  example.
- **The instance IS SHARED.** Other corpora (`ircc`, `repo`, `misc`, ...) live in it. Every item
  here is `corpus=web`, and queries should filter on `corpus`. `collection` is not a filterable
  field; it survives only as the name of a source list and its probe file.
- **Metadata is the filterable fields only**, each ≤256 chars. Any other key is not filterable.
- **Never chunk or embed here.** AI Search does both with one pinned model on the ingest and
  query side; a second path would only re-chunk the chunks. The old hand-rolled chunker shipped
  an infinite loop and a fragment explosion before it was replaced — the lesson stands.
- **Tests must never reach the API.** `test_ingest.py` replaces `urllib.request.urlopen` and
  `subprocess.run` with stubs that raise, so a test that forgets its fake fails closed instead
  of uploading with a real token.
- **developers.google.com has no `llms.txt`** (404) and the `.md` suffix returns the same HTML.
  HTML extraction is the only route for that source; re-probe before assuming it for a new one.

## Verifying a change

**Retrieval quality is the only thing that matters here, and it is invisible in a diff.** After
touching extraction (a flake.lock bump that moves trafilatura counts): re-ingest, run the
bench ([how-to § Benchmark retrieval](docs/how-to/add-a-collection.md#benchmark-retrieval)),
and compare the score AND the page each probe lands on with the previous run. A score that
barely moves while the page changes is still a regression.

**The `extract-snapshot` check catches an extractor move offline:** it re-extracts saved pages
in `fixtures/extract/` and goes red on any difference, so a lock-bump PR that moves
trafilatura stops there. Re-record only after the re-bench (`fixtures/extract/README.md`).

**Each probe file's `# ai-search-baseline: mean X` line is the AI Search baseline**
(recorded 2026-12-28), and `bench` prints its delta. The older numbers in `probes/*.txt` are
pgvector cosine scores and do not compare. Update the line when a change is accepted.

**Search and upload share one route builder and one token path** (`instance_url()`,
`resolve_token()` in `ingest.py`); `bench.sh` is a shim for `ingest.py bench`. Keep it that way.
