"""
Atlas — top-level URL handlers.

Phase 4 only registers a welcome page that proves the app, the DB, and
the templates all work end-to-end. Phase 5 will add the four functional
requirements (login, add plant, log docking, query efficacy).
"""
from flask import Blueprint, render_template

from .db import get_conn

bp = Blueprint("main", __name__)


@bp.route("/")
def index():
    conn = get_conn()
    with conn.cursor() as cur:
        cur.execute("SELECT rol_label FROM role ORDER BY rol_label;")
        roles = [r["rol_label"] for r in cur.fetchall()]

        cur.execute("SELECT reg_name FROM region ORDER BY reg_name;")
        regions = [r["reg_name"] for r in cur.fetchall()]

        cur.execute("""
            SELECT
                (SELECT COUNT(*) FROM plant)              AS plants,
                (SELECT COUNT(*) FROM compound)           AS compounds,
                (SELECT COUNT(*) FROM protein)            AS proteins,
                (SELECT COUNT(*) FROM docking_simulation) AS simulations;
        """)
        counts = cur.fetchone()

    return render_template("index.html", roles=roles, regions=regions, counts=counts)
