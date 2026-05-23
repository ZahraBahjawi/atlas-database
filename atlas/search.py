"""
Atlas — search blueprint.
Implements FR-d: Query Compound Efficacy.

The flagship query: for a chosen protein and a binding-score threshold,
return every compound whose docking results meet the threshold, plus the
parent plant species (via PLANT_COMPOUND), the software used, the
researcher, and the simulation timestamp. Ranked by score (most negative
first = strongest binding).
"""
from decimal import Decimal, InvalidOperation

from flask import Blueprint, render_template, request
from flask_login import login_required

from .db import get_conn

bp = Blueprint("search", __name__,
               template_folder="templates", url_prefix="/search")


@bp.route("/efficacy", methods=["GET"])
@login_required
def efficacy():
    conn = get_conn()

    # Build protein dropdown.
    with conn.cursor() as cur:
        cur.execute("""
            SELECT prt_id, prt_pdb_code, prt_name
            FROM   protein
            ORDER BY prt_name;
        """)
        protein_choices = cur.fetchall()

    # Read query string.
    raw_protein_id = request.args.get("protein_id", type=int)
    raw_threshold  = request.args.get("threshold", default="-8.0")

    threshold = None
    try:
        threshold = Decimal(raw_threshold)
    except (InvalidOperation, TypeError):
        threshold = Decimal("-8.0")

    results = None
    selected_protein = None

    if raw_protein_id is not None:
        # Look up the chosen protein for the page header.
        with conn.cursor() as cur:
            cur.execute("""
                SELECT prt_id, prt_pdb_code, prt_name
                FROM   protein
                WHERE  prt_id = %s;
            """, (raw_protein_id,))
            selected_protein = cur.fetchone()

        if selected_protein is not None:
            with conn.cursor() as cur:
                cur.execute("""
                    SELECT  s.sim_id,
                            s.sim_docking_score_kcal_mol AS score,
                            s.sim_datetime,
                            s.sim_notes,
                            c.cmp_chemical_name          AS compound_name,
                            c.cmp_molecular_formula      AS formula,
                            c.cmp_molecular_weight       AS mw,
                            sw.sw_name || ' ' || sw.sw_version AS software_label,
                            r.res_first_name || ' ' || r.res_last_name AS researcher,
                            STRING_AGG(DISTINCT pl.plt_scientific_name,
                                       ', ' ORDER BY pl.plt_scientific_name) AS source_plants
                    FROM    docking_simulation s
                    JOIN    compound      c   ON c.cmp_id  = s.sim_cmp_id
                    JOIN    software_tool sw  ON sw.sw_id  = s.sim_sw_id
                    JOIN    researcher    r   ON r.res_id  = s.sim_res_id
                    LEFT JOIN plant_compound pc ON pc.cmp_id = c.cmp_id
                    LEFT JOIN plant          pl ON pl.plt_id  = pc.plt_id
                    WHERE   s.sim_prt_id                  = %s
                      AND   s.sim_docking_score_kcal_mol <= %s
                    GROUP BY s.sim_id, c.cmp_id, sw.sw_id, r.res_id
                    ORDER BY s.sim_docking_score_kcal_mol ASC,
                             s.sim_datetime DESC;
                """, (raw_protein_id, threshold))
                results = cur.fetchall()

    return render_template(
        "search/efficacy.html",
        protein_choices=protein_choices,
        selected_protein=selected_protein,
        threshold=threshold,
        results=results,
    )
