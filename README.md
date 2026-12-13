<div align="center">

# Workholic

### Job-market intelligence: from job postings to decisions

Explore job opportunities and understand the market behind them, through a **read API** and an **interactive dashboard** built on a deduplicated, normalised dataset of postings from 10 sources.

[![Backend image](https://img.shields.io/docker/v/magdy288/workholic-backend/demo?label=backend%20image&logo=docker&logoColor=white&color=2496ED)](https://hub.docker.com/r/magdy288/workholic-backend)
[![Frontend image](https://img.shields.io/docker/v/magdy288/workholic-frontend/demo?label=dashboard%20image&logo=docker&logoColor=white&color=2496ED)](https://hub.docker.com/r/magdy288/workholic-frontend)
![Docker Compose](https://img.shields.io/badge/run%20with-Docker%20Compose-2496ED?logo=docker&logoColor=white)
![Endpoints](https://img.shields.io/badge/API-10%20read%20endpoints-4c1)
![Dashboard](https://img.shields.io/badge/dashboard-9%20pages-4c1)

[Quick start](#quick-start) · [Features](#what-you-can-do-with-workholic) · [Dashboard](#dashboard-pages) · [API](#api-overview) · [Configuration](#configuration) · [Troubleshooting](#troubleshooting)

</div>

<!--
  Add a hero image or GIF here once you have one, for example:
  ![Workholic dashboard](docs/images/command-center.gif)
-->

---

## Quick start

You need **Docker** with Compose and **Git**. No build step, no source code, no account on any registry.

```bash
git clone https://github.com/magdy288/workholic-demo.git
cd workholic-demo
./run-demo.sh
```

When the script finishes, open **<http://localhost:3000>** and create an account.

The script prepares the dataset, pulls the images from Docker Hub, starts the stack, and waits until it is healthy. See [What the runner does](#what-the-runner-does) for details.

> **Windows:** run the script from **WSL** or **Git Bash**. Docker Desktop must be running.

---

## About this repository

`workholic-demo` is the public **deployment and demonstration** repository for Workholic. It contains everything needed to run the platform locally from pre-built Docker Hub images:

| Item | Purpose |
|---|---|
| `run-demo.sh` | One-command runner: dataset preparation, image pull, startup, health checks |
| `docker-compose.hub.yaml` | Runs the published backend and dashboard images |
| `demo-data/` | The demo dataset (`jobs-market-normalized.parquet`) mounted into the backend |
| `.env.example` | Optional configuration template |

The production source code and data-collection implementation are maintained separately and are not part of this repository.

---

## What you can do with Workholic

Workholic answers questions that are hard to answer from individual job boards:

- What roles are employers advertising, and where?
- Which skills appear most often, and which ones are gaining or losing share?
- What compensation is advertised for a role, skill, seniority level or location?
- Which employers hire the most, pay the most, or offer the most remote work?
- Is hiring volume speeding up, slowing down, or flat?
- How complete, recent and representative is the data behind a number?

### Capabilities

| | Capability | Description |
|---|---|---|
| 🔎 | **Job discovery** | Search and filter by keyword, skills, location, source, seniority, workplace, employment type, salary and date. Open the full normalised record of any posting. |
| 🧭 | **Similar jobs** | Find related postings by similarity over skills and title words, with a score from 0 to 1. |
| 💰 | **Salary intelligence** | Distributions instead of averages: median with 95% interval, percentiles, typical posted floor and ceiling, grouped by seniority, source, location or workplace. |
| 🧠 | **Skills intelligence** | Demand, pay premium versus postings without the skill, and co-occurring skills with lift. |
| 📈 | **Skill momentum** | Rising, declining, stable and new skills, decided with a two-proportion z-test (not raw counts). |
| 🏢 | **Employer rankings** | Rank by posting volume, median salary or remote ratio, with top skills and sample postings. |
| 👥 | **Workforce mix** | Seniority and workplace composition, with salary summaries per segment. |
| 🗓️ | **Hiring trends** | Daily, weekly or monthly posting volume, zero-filled, with incomplete periods clearly marked. |

### Design principles

- **Comparable money.** One currency and one pay period per result. Currencies are never blended.
- **Visible uncertainty.** Sample size and a confidence label (`high`, `medium`, `low`, `insufficient`) accompany every statistic. Groups below the minimum sample are suppressed rather than shown as unreliable numbers.
- **Traceable analysis.** Every analytics response carries a `meta` block (dataset snapshot, coverage, filters, caveats, methodology) and a `signal` block (headline, interpretation, confidence).
- **Drill-down.** Aggregate results link back to sample postings, so each number is one click from the postings behind it.
- **Strict inputs.** Unknown or invalid parameters return `422` instead of being silently ignored, so a typo can never quietly produce an unfiltered answer.

---

## Architecture

```mermaid
flowchart LR
    S[10 job sources] --> P[Collection, cleaning,<br/>deduplication, enrichment]
    P --> D[(Normalised dataset<br/>Parquet)]
    D --> API[Workholic API<br/>10 read endpoints]
    API --> UI[Workholic dashboard<br/>9 pages]
    API --> EXT[Your own tools<br/>via personal API keys]
```

Postings are collected from **Workday, Dice, Built In, Bulldogjobs, SimplyHired, We Work Remotely, Wellfound, Newsletter Jobs, AnyworkAnywhere and No Fluff Jobs**. They are then:

1. cleaned and normalised (titles, seniority, workplace type, employment type);
2. deduplicated across sources;
3. enriched with skills (matched against a skills ontology) and resolved locations;
4. salary-normalised across pay periods.

> **Coverage note:** source availability, listing volume and the completeness of individual postings vary. Check the dataset metadata (`/analytics/overview`) before drawing conclusions about a specific market or time period.

### How the demo runs locally

```mermaid
flowchart TB
    subgraph Repo[This repository]
        SH[run-demo.sh]
        DC[docker-compose.hub.yaml]
        DD[demo-data/<br/>jobs-market-normalized.parquet]
    end

    subgraph Hub[Docker Hub]
        BI[workholic-backend:demo]
        FI[workholic-frontend:demo]
    end

    subgraph Local[Your machine]
        BE[backend :8000]
        FE[workholic dashboard :3000]
        VOL[(workholic_data volume<br/>accounts and API keys)]
        BR[Browser]
    end

    SH --> DC
    BI -->|pull| BE
    FI -->|pull| FE
    DD -->|read-only mount at /data| BE
    FE -->|http://backend:8000| BE
    FE --- VOL
    BR -->|localhost:3000| FE
```

---

## Dashboard pages

Every analytics page exposes the full parameter set of its endpoint as page controls, so changing a control re-runs the analysis.

| Page | What it provides | Endpoint(s) |
|---|---|---|
| **Command center** | Market KPIs, analyst signal cards, hiring momentum, salary box plot, 3D skill galaxy, employers, source and workplace mix. Renders what it can if one panel fails to load. | `/analytics/*` (all seven) |
| **Market overview** | Dataset size, freshness, source and country coverage, currencies, salary disclosure and completeness. Read this first to judge how far to trust the data. | `/analytics/overview` |
| **Job explorer** (with posting detail) | Search and filter postings, paginate, and export the visible page to CSV. Open any posting for its full record: normalised salary in every period, responsibilities, qualifications and benefits, skill confidence, data lineage and similar postings. | `/jobs`, `/jobs/{job_id}`, `/jobs/similar/{job_id}` |
| **Salary** | Distribution, confidence interval, group comparison and top-paying postings. | `/analytics/salary` |
| **Skills** | Demand, pay premium, related skills (lift) and sample postings. | `/analytics/skills` |
| **Skill momentum** | Statistically significant rises and declines between a recent window and a baseline. | `/analytics/skill-trends` |
| **Employers** | Rank by hiring volume, median salary or remote ratio. | `/analytics/companies` |
| **Workforce** | Seniority and workplace mix with pay for each segment. | `/analytics/workforce` |
| **Hiring trends** | Posting volume over time with period-over-period change and recent postings. | `/analytics/posting-trends` |

The filters on the Job explorer, Salary and Skills pages share one filter panel, so a market slice you define on one page carries over to the others.

---

## API overview

The API exposes **ten read endpoints**: three for individual postings and seven for market analytics.

| Endpoint | Purpose |
|---|---|
| `GET /jobs` | Search and list postings. Pagination info is returned in the `X-Total-Count`, `X-Page` and `X-Page-Size` headers. |
| `GET /jobs/{job_id}` | Full normalised record of one posting. |
| `GET /jobs/similar/{job_id}` | Similar postings, ranked by Jaccard similarity over skills and title words. |
| `GET /analytics/overview` | Dataset size, freshness, source and country coverage, currencies, completeness. |
| `GET /analytics/salary` | Salary distributions, percentiles, confidence intervals, optional grouping. |
| `GET /analytics/skills` | Skill demand, salary statistics, pay premium and related skills. |
| `GET /analytics/skill-trends` | Rising and declining skills (z-test on recent vs baseline share). |
| `GET /analytics/companies` | Employer rankings. |
| `GET /analytics/workforce` | Seniority and workplace composition. |
| `GET /analytics/posting-trends` | Posting volume by day, week or month. |

### Shared filters

`/jobs`, `/analytics/salary` and `/analytics/skills` share one filter vocabulary:

| Parameter | Description |
|---|---|
| `q` | Free-text search across titles, descriptions, companies and skills |
| `skills`, `skills_match`, `skills_scope` | Skill filter. `any` / `all` matching. Ontology-resolved, so aliases like `py` or `k8s` work |
| `location`, `location_radius_km` | Country, region, city or macro-region in any common spelling, optionally with a radius |
| `include_worldwide_remote` | Include fully remote worldwide postings when a location is set (default `true`) |
| `source` | One or more providers |
| `seniority` | `junior` · `mid` · `senior` · `lead` |
| `workplace_type` | `remote` · `hybrid` · `onsite` |
| `employment_type` | `full_time` · `part_time` · `contract` · `b2b` · `internship` |
| `salary_currency` | ISO 4217 code. Its role depends on the endpoint (filter, or the single currency to analyse) |

List parameters accept both styles: `?skills=python,sql` and `?skills=python&skills=sql`.

### Example

```bash
curl "http://localhost:8000/analytics/salary?skills=python&seniority=senior&workplace_type=remote&salary_currency=USD&period=year&group_by=source&min_sample=10"
```

Analytics responses return the data together with:

- **`meta`**: `generated_at`, `dataset_version`, `data_as_of`, `jobs_matched`, `jobs_with_salary`, `jobs_analyzed`, `salary_coverage_pct`, `currency`, `salary_period`, `duplicates_removed`, `filters_applied`, `notes` and `methodology`.
- **`signal`**: a `headline`, an `interpretation` and a `confidence` label.

### Errors

| Status | Meaning |
|---|---|
| `404` | Posting not found |
| `422` | Invalid, misspelled or out-of-range parameter |
| `503` | Dataset not loaded yet |

Errors use a single shape: `{ "detail": "human-readable reason" }`.

---

## Data quality and interpretation

- **Salary coverage.** Not every posting discloses pay. Salary statistics use only postings with usable salary data; check `salary_coverage_pct` and the sample size beside each figure.
- **Currency and period.** Results use one currency and one pay period (`hour`, `day`, `week`, `month`, `year`). Changing the period re-expresses the same postings; changing the currency changes which postings are analysed.
- **Small samples.** Groups below `min_sample` return only a count. Confidence for salary distributions is `high` at 50+ postings, `medium` at 15+, and `low` at the configured minimum.
- **Freshness.** Use `data_as_of` and the overview freshness fields to know which snapshot you are looking at. The current, incomplete bucket in hiring trends is excluded from comparisons.
- **Skill momentum.** A skill is `rising` or `declining` only if the change is statistically significant (|z| ≥ 1.96) **and** at least 15% in relative terms. Skills absent from the baseline are `new`.

---

## Repository structure

```text
workholic-demo/
├── run-demo.sh                  # one-command runner
├── docker-compose.hub.yaml      # backend + dashboard from Docker Hub
├── .env.example                 # optional configuration template
├── .gitignore
├── .gitattributes
├── README.md
└── demo-data/
    └── jobs-market-normalized.parquet
```

---

## Running the demo

### What the runner does

`./run-demo.sh` performs these steps and stops with a clear message if one fails:

1. **Checks Docker.** Confirms Docker and Docker Compose are installed and the daemon is running.
2. **Prepares the dataset.** Uses `demo-data/jobs-market-normalized.parquet`. If it is elsewhere in the repository, the script copies it into `demo-data/`. If it is missing and you pass `--dataset-url`, it downloads it.
3. **Validates the file.** Checks that it is not empty, that it is a real Parquet file, and that it is not an unresolved Git LFS pointer. Optionally verifies a SHA-256 checksum.
4. **Checks ports** `3000` and `8000` are free.
5. **Pulls the images** from Docker Hub and **starts** the services with `docker-compose.hub.yaml`.
6. **Waits for health.** The backend must report healthy before the dashboard starts; then the script confirms the dashboard answers and prints the URLs.

### Commands

```bash
./run-demo.sh              # prepare data, pull images, start (default)
./run-demo.sh status       # show service status
./run-demo.sh logs         # follow logs
./run-demo.sh restart      # restart services
./run-demo.sh update       # pull the latest images and recreate services
./run-demo.sh down         # stop and remove containers (keeps accounts)
./run-demo.sh reset        # stop and delete saved accounts (asks first)
./run-demo.sh data         # only prepare and validate the dataset
```

### Options

| Option | Description |
|---|---|
| `--no-pull` | Skip pulling images and use the ones already on your machine |
| `--dataset-url URL` | Download the dataset from `URL` if no local copy exists |
| `--sha256 HASH` | Verify the dataset against a SHA-256 checksum |
| `-h`, `--help` | Show help |

Environment variables `DATASET_URL`, `DATASET_SHA256`, `COMPOSE_FILE`, `DATA_DIR`, `DATASET_NAME`, `FRONTEND_PORT`, `BACKEND_PORT` and `WAIT_SECONDS` can be used instead of options.

### Manual setup (without the script)

```bash
# 1. Make sure demo-data/jobs-market-normalized.parquet exists
# 2. Start the stack
docker compose -f docker-compose.hub.yaml pull
docker compose -f docker-compose.hub.yaml up -d
docker compose -f docker-compose.hub.yaml ps
```

### Using the app

| Service | URL |
|---|---|
| Dashboard | <http://localhost:3000> |
| API health check | <http://localhost:8000/health> |

Sign-up is enabled in the demo: create an account on your first visit. From the API keys page you can create a personal key to call the same data from your own tools.

---

## Configuration

Defaults are defined in `docker-compose.hub.yaml`. To change a value, copy the template and edit it:

```bash
cp .env.example .env
```

| Variable | Default | Description |
|---|---|---|
| `API_KEY` | *(empty)* | Optional shared key between the dashboard and the API. Leave empty for a local, open demo. Set a long random string to require it. |

### Services

| Service | Image | Port | Notes |
|---|---|---|---|
| `backend` | `magdy288/workholic-backend:demo` | `8000` | Reads `/data/jobs-market-normalized.parquet`. Health check on `/health`. |
| `workholic` | `magdy288/workholic-frontend:demo` | `3000` | Dashboard. Starts after the backend is healthy. Accounts are stored in the `workholic_data` volume. |

`./demo-data` is mounted **read-only** into the backend at `/data`. If port `3000` or `8000` is taken on your machine, change the **left** side of the port mapping in `docker-compose.hub.yaml` (for example `"3001:3000"`) and set `FRONTEND_PORT` / `BACKEND_PORT` when running the script so its messages stay accurate.

---

## Troubleshooting

<details>
<summary><b>"Docker is installed but not running"</b></summary>

Start Docker Desktop (or the Docker service on Linux) and run the script again. On Linux, make sure your user can run `docker` without `sudo`.
</details>

<details>
<summary><b>"Dataset not found"</b></summary>

Make sure `demo-data/jobs-market-normalized.parquet` exists in your clone, or run `./run-demo.sh --dataset-url <URL>`.
</details>

<details>
<summary><b>"… is a Git LFS pointer, not the real dataset"</b></summary>

The dataset is stored with Git LFS. Run `git lfs install && git lfs pull`, then start the script again.
</details>

<details>
<summary><b>"Port 3000 / 8000 is already in use"</b></summary>

Stop the program using the port, or change the host port in `docker-compose.hub.yaml` as described under [Configuration](#configuration).
</details>

<details>
<summary><b>The backend is unhealthy or restarting</b></summary>

Run `./run-demo.sh logs` and look at the backend output. The most common causes are a missing or corrupted dataset file, or a file that is not readable. The runner sets the correct permissions, but if you copied the file manually, make sure it is readable by all users (`chmod 644 demo-data/jobs-market-normalized.parquet`).
</details>

<details>
<summary><b>The dashboard opens but shows no data</b></summary>

Check that the backend is healthy with `./run-demo.sh status`, and open <http://localhost:8000/health>. Then review `./run-demo.sh logs`.
</details>

<details>
<summary><b>An API request returns 503 or 422</b></summary>

`503` means the dataset is not loaded: check the backend logs and the dataset file. `422` means a parameter name, value or range is invalid. The API rejects unknown parameters on purpose.
</details>

<details>
<summary><b>Docker cannot pull an image</b></summary>

Check your internet connection and that Docker is logged in or can reach Docker Hub. The images are `magdy288/workholic-backend:demo` and `magdy288/workholic-frontend:demo`.
</details>

<details>
<summary><b>"bad interpreter" or "\r: command not found" on Windows</b></summary>

The script was checked out with Windows line endings. Run `git config core.autocrlf false`, re-clone the repository (the included `.gitattributes` keeps `*.sh` on LF), and run the script from WSL or Git Bash.
</details>

---

## Security and data use

- This is a **demo deployment**. Do not expose ports `3000` or `8000` to the public internet without adding authentication, TLS and a reverse proxy.
- Sign-up is enabled in the demo configuration. Disable it by setting `WORKHOLIC_ALLOW_SIGNUP` to `"false"` in `docker-compose.hub.yaml` if you share the machine or network.
- Keep local settings in `.env`. Never commit secrets; only `.env.example` belongs in Git.
- The dataset is a **snapshot**. Use `dataset_version` and `data_as_of` in API responses to understand its coverage and freshness.
- Job postings originate from third-party sources. Review each source's terms before reusing or republishing source-derived data.
- Statistics are descriptive. Interpret them together with their sample sizes, coverage, confidence labels and methodology.

---

## License

See the [`LICENSE`](LICENSE) file for the terms that apply to this repository, the Docker images and the demo dataset.

---

<div align="center">

**Workholic: from job postings to job-market intelligence.**

</div>
