"""
Atlas — PostgreSQL connection helper.

Pattern: open one connection per HTTP request, store it on flask.g, and
close it when the request finishes. Keeps things simple, avoids leaks.
"""
import psycopg
from psycopg.rows import dict_row
from flask import current_app, g


def get_conn() -> psycopg.Connection:
    """Return the per-request connection, opening it lazily."""
    if "db" not in g:
        g.db = psycopg.connect(
            current_app.config["DB_DSN"],
            row_factory=dict_row,            # rows come back as dicts
            autocommit=False,
        )
    return g.db


def close_conn(error=None) -> None:
    """Called automatically at the end of each request."""
    db = g.pop("db", None)
    if db is not None:
        db.close()


def init_app(app) -> None:
    app.teardown_appcontext(close_conn)
