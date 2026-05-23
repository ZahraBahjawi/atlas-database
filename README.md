# Atlas — Flora & Drug Discovery Database

A relational database and Flask web application for AUI's School of Science
and Engineering. Catalogs Moroccan medicinal plants, their extracted
chemical compounds, and the protein docking simulations performed against
neurodegenerative-disease targets.

**Course:** CSC 3326 — Database Systems — Spring 2026
**Authors:** FatimaZahra Bahjawi · Rania Ettair · Salma Abdelhak
**Instructor:** Dr. Lamiae Bouanane

## Stack

- **Database:** PostgreSQL 16+ (tested on 18)
- **Backend:** Python 3.13 + Flask 3.0 + psycopg 3
- **Frontend:** Server-rendered Jinja2 templates + Bootstrap 5.3
- **Auth:** Flask-Login + bcrypt; credentials stored in a separate
  `app_credential` table (BR-2: not on the business `researcher` entity).

## Project layout

```
Atlas Database/
├── schema.sql              13-table normalized schema (3NF / BCNF / 4NF)
├── seed.sql                Lookup-table values (roles, regions, diseases…)
├── app_credential.sql      Application-layer auth-store migration
├── sample_data.sql         Realistic demo data: 10 plants, 12 compounds,
│                           5 proteins, 29 docking simulations
├── requirements.txt        Python dependencies
├── .env.example            Config template (copy to .env, fill in)
├── run.py                  Application entry point
└── atlas/                  Flask application package
    ├── __init__.py         App factory
    ├── config.py           Reads .env into Flask config
    ├── db.py               Per-request psycopg connection helper
    ├── auth.py             FR-a: login / signup / logout
    ├── plants.py           FR-b: add/list plants (with M:N regions)
    ├── compounds.py        Add/list compounds
    ├── proteins.py         Add/list proteins (with M:N diseases)
    ├── docking.py          FR-c: log docking simulations
    ├── search.py           FR-d: query compound efficacy
    ├── routes.py           Top-level "/" dashboard
    ├── templates/          Jinja2 templates
    └── static/css/         Custom styles
```

## First-time setup

### 1. Install prerequisites

| Tool | Version | Notes |
|---|---|---|
| PostgreSQL | 16+ | Includes pgAdmin 4. During install, set a password for the `postgres` superuser. |
| Python | 3.12+ | Tick "Add Python to PATH" in the installer. |
| VS Code | latest | Optional but recommended. |

### 2. Create the database

Open psql and create the empty database, then load schema and seed:

```bash
psql -U postgres
postgres=# CREATE DATABASE atlas;
postgres=# \c atlas
atlas=# \i 'C:/path/to/Atlas Database/schema.sql'
atlas=# \i 'C:/path/to/Atlas Database/seed.sql'
atlas=# \i 'C:/path/to/Atlas Database/app_credential.sql'
atlas=# \q
```

Or use pgAdmin's Query Tool with the same files.

### 3. Set up the Python environment

In PowerShell, from the project folder:

```powershell
Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned    # one time
python -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install --upgrade pip
python -m pip install -r requirements.txt
```

### 4. Configure secrets

```powershell
copy .env.example .env
```

Open `.env` in VS Code and set:

- `ATLAS_DB_PASSWORD` to your `postgres` password.
- `FLASK_SECRET_KEY` to the output of:
  ```powershell
  python -c "import secrets; print(secrets.token_hex(32))"
  ```

### 5. Run the dev server

```powershell
python run.py
```

Open **http://127.0.0.1:5000** in a browser.

### 6. Create your account

Click **Register**, fill the form, then **Sign in**. Your credentials are
hashed with bcrypt and stored in `app_credential`.

### 7. (Optional) Load demo data

After signing up at least one researcher, run:

```bash
psql -U postgres -d atlas -f "C:/path/to/Atlas Database/sample_data.sql"
```

This loads 10 Moroccan plants, 12 compounds, 5 proteins, and 29 docking
simulations. Refresh the home page — every counter should jump.

## Daily workflow

After the initial setup, restart the dev server with:

```powershell
.\.venv\Scripts\Activate.ps1
python run.py
```

The auto-reloader picks up changes to `.py` and template files
automatically; you only need to restart for changes to `.env` or
dependencies.

## Functional requirements implemented

| Ref | Requirement | URL |
|---|---|---|
| FR-a | Researcher login & authentication | `/auth/login`, `/auth/signup` |
| FR-b | Add new plant species | `/plants/new` |
| FR-c | Log computational interaction | `/docking/new` |
| FR-d | Query compound efficacy | `/search/efficacy` |

## Resetting the database

Re-running `schema.sql` drops and recreates every table. Then re-run
`seed.sql`, `app_credential.sql`, and `sample_data.sql` to repopulate.

## Troubleshooting

**`pip not recognized`** — use `python -m pip` instead, or re-run the
Python installer with "Add Python to PATH" ticked under Advanced Options.

**`psycopg.OperationalError: password authentication failed`** — the
`ATLAS_DB_PASSWORD` in `.env` doesn't match your postgres password. Edit
and re-run.

**`KeyError: 'FLASK_SECRET_KEY'`** — `.env` is missing or wasn't saved.
Confirm the file exists in the project root, not in `atlas/`.

**Page renders but counters show errors** — confirm `ATLAS_DB_NAME=atlas`
in `.env` and that `\c atlas` was used before running `schema.sql`.
