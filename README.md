# vulnkb-local

One-shot local ingester that pulls vulnerability data for major
programming-language ecosystems into a local SQLite DB and rich JSON dumps.

No Azure. No API server. No daily cron. Just download → normalize → dump.

## What you get

- `out/vulnkb.db` — SQLite database with normalized tables
- `out/<ecosystem>.json` — rich per-vuln JSON (one file per ecosystem)
- `out/all.json` — combined dump
- `out/summary.txt` — counts and stats

Each vuln entry in the JSON dumps is fully joined: OSV core data + full CWE
descriptions (description, consequences, detection methods, mitigations) +
CAPEC attack patterns (steps, prerequisites, mitigations) + CISA KEV flag +
FIRST EPSS exploit-prediction score + affected package version ranges.

## Sources (all free, no API key required)

| Source | Used for | Mode |
|---|---|---|
| OSV.dev | Per-ecosystem vulns, affected ranges, GHSA prose, CVE cross-refs | bulk ZIP (daily) |
| NVD CVE 2.0 | Authoritative CVE record (description, CVSS, CWE refs, references) | **REST API** (delta with watermark) |
| MITRE CWE | Rich weakness descriptions | bulk XML (quarterly) |
| MITRE CAPEC | Attack patterns linked to CWEs | bulk XML (quarterly) |
| CISA KEV | Known-exploited flag | live JSON file |
| FIRST EPSS | Exploit-prediction score | daily CSV **or** REST API |

## Install

Requires Python 3.11+.

```powershell
cd C:\Users\sharmaanuj\Downloads\vulnkb-local
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
```

## One-shot refresh script

For convenience, `refresh_all.ps1` (PowerShell) and `refresh_all.sh` (bash) run
everything in a single command — bulk feeds + NVD CVE 2.0 API (delta with
watermark) + EPSS API filtered to the CVEs in your DB.

### Run it (Windows / PowerShell)

```powershell
cd C:\Users\sharmaanuj\Downloads\vulnkb-local
.\refresh_all.ps1
```

If PowerShell blocks the script with an execution-policy error, run once with:

```powershell
powershell -ExecutionPolicy Bypass -File .\refresh_all.ps1
```

### Run it (WSL / macOS / Linux)

```bash
cd ~/Downloads/vulnkb-local      # adjust path
chmod +x refresh_all.sh          # first time only
./refresh_all.sh
```

### Flags

```powershell
.\refresh_all.ps1                  # normal incremental refresh (default)
.\refresh_all.ps1 -Refresh         # also re-download every cached source file
.\refresh_all.ps1 -Clean           # wipe out/ and data/ first (full rebuild)
.\refresh_all.ps1 -WindowDays 30   # widen the NVD delta window (default 7)
.\refresh_all.ps1 -NvdApiKey "<k>" # override the baked-in NVD API key
```

Bash equivalents use env vars: `REFRESH=1 ./refresh_all.sh`, `CLEAN=1`,
`WINDOW_DAYS=30`, `NVD_API_KEY=<k>`.

### What it does

1. Sets `PYTHONPATH=src` and `NVD_API_KEY`.
2. `pip install -q -r requirements.txt` (idempotent).
3. Runs `python -m vulnkb_local.run --all --nvd-api --nvd-window-days N --epss-source api-filter` (plus `--refresh` if requested).
4. Prints `out/summary.txt` at the end so you can see counts at a glance.

> ⚠️ The NVD API key is currently hardcoded as the default parameter in both
> scripts. Don't commit these scripts to a public repo as-is — either remove
> the default and rely on `NVD_API_KEY` env var, or rotate the key.

## Run (manual / advanced)

```powershell
# All ecosystems, bulk-file mode (no API calls, no keys)
python -m vulnkb_local.run --all

# Subset
python -m vulnkb_local.run --ecosystems crates.io,PyPI

# Force re-download (ignore cached files)
python -m vulnkb_local.run --all --refresh
```

## Fresher data via APIs (recommended for production-quality)

Bulk feeds can lag (OSV is daily, EPSS CSV is daily, CWE/CAPEC are quarterly).
For fresher CVE data, layer the **NVD CVE 2.0 REST API** and/or the **EPSS API**
on top:

```powershell
# Pull CVEs modified in the last 7 days from NVD (no key — slow, ~5 req / 30s)
python -m vulnkb_local.run --all --nvd-api --nvd-window-days 7

# With a free NVD API key (request at https://nvd.nist.gov/developers/request-an-api-key)
$env:NVD_API_KEY = "<your-key>"
python -m vulnkb_local.run --all --nvd-api --nvd-window-days 30

# Or pass the key inline
python -m vulnkb_local.run --all --nvd-api --nvd-api-key "<your-key>"

# Use EPSS API instead of the CSV (live scores)
python -m vulnkb_local.run --all --epss-source api

# Or only fetch EPSS for CVEs already in your DB (much smaller, faster)
python -m vulnkb_local.run --all --epss-source api-filter
```

**Watermarking:** NVD API ingestion records a `last_modified` watermark in the
`source_state` table, so subsequent runs only pull deltas since the last call.
Re-running with `--nvd-window-days N` is safe and cheap.

**Notes:**
- NVD API without a key is limited to ~5 requests / 30 seconds. With a key
  it's ~50/30s. Full backfill of all CVEs is impractical without a key.
- KEV is already a live JSON file (updated multiple times per day), so no
  API layer is needed.
- CWE and CAPEC are quarterly XML catalogs — file-based is correct for those.

## Ecosystems

`npm`, `PyPI`, `Maven`, `NuGet`, `Go`, `crates.io`, `RubyGems`,
`Packagist`, `Pub`, `Hex`.

## Disk / runtime

- Raw downloads: ~1–2 GB total across all ecosystems
- SQLite DB: ~1–3 GB after ingestion
- JSON dumps: ~1–4 GB depending on selection
- Full run on a normal connection: ~10–30 min (download-bound)

## Layout

```
src/vulnkb_local/
├── run.py             # CLI entry point
├── config.py          # Ecosystems + source URLs
├── download.py        # HTTP downloads with cache
├── db.py              # SQLite schema + helpers
├── enrich.py          # Rich per-vuln record builder
├── dump.py            # JSON + summary writers
└── parsers/
    ├── osv.py
    ├── cwe.py
    ├── capec.py
    ├── kev.py
    ├── epss.py        # bulk CSV
    ├── epss_api.py    # EPSS REST API (alt)
    └── nvd_api.py     # NVD CVE 2.0 REST API
```
