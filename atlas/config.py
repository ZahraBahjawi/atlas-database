"""
Atlas — configuration loaded from environment variables.

The .env file in the project root is read at import time by python-dotenv.
Real values live in .env (gitignored); .env.example shows the schema.
"""
import os
from dotenv import load_dotenv

# Load .env from the project root (two levels up: atlas/ → project root).
load_dotenv()


class Config:
    # --- Flask ---
    SECRET_KEY = os.environ["FLASK_SECRET_KEY"]

    # Receptor PDBQT files can be a few MB; cap uploads at 16 MB.
    MAX_CONTENT_LENGTH = 16 * 1024 * 1024

    # --- PostgreSQL connection string (psycopg "key=value" form) ---
    DB_DSN = (
        f"host={os.environ['ATLAS_DB_HOST']} "
        f"port={os.environ.get('ATLAS_DB_PORT', '5432')} "
        f"dbname={os.environ['ATLAS_DB_NAME']} "
        f"user={os.environ['ATLAS_DB_USER']} "
        f"password={os.environ['ATLAS_DB_PASSWORD']}"
    )
