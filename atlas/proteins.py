"""
Atlas — proteins blueprint.
Add proteins with M:N disease associations (PROTEIN_DISEASE bridge).
"""
import psycopg
from flask import Blueprint, render_template, redirect, url_for, flash
from flask_login import login_required
from flask_wtf import FlaskForm
from wtforms import StringField, SelectMultipleField, SubmitField
from wtforms.validators import DataRequired, Length, Regexp
from wtforms.widgets import CheckboxInput, ListWidget

from .db import get_conn

bp = Blueprint("proteins", __name__,
               template_folder="templates", url_prefix="/proteins")


class MultiCheckboxField(SelectMultipleField):
    widget = ListWidget(prefix_label=False)
    option_widget = CheckboxInput()


class ProteinForm(FlaskForm):
    pdb_code   = StringField("PDB code",
                             validators=[DataRequired(),
                                         Length(min=4, max=4),
                                         Regexp(r"^[A-Za-z0-9]{4}$",
                                                message="Exactly 4 alphanumeric characters.")])
    name       = StringField("Protein name",
                             validators=[DataRequired(), Length(max=200)])
    disease_ids = MultiCheckboxField("Associated diseases", coerce=int)
    submit     = SubmitField("Save protein")


@bp.route("/")
@login_required
def index():
    with get_conn().cursor() as cur:
        cur.execute("""
            SELECT  p.prt_id, p.prt_pdb_code, p.prt_name,
                    STRING_AGG(d.dis_name, ', ' ORDER BY d.dis_name) AS diseases
            FROM    protein p
            LEFT JOIN protein_disease pd ON pd.prt_id = p.prt_id
            LEFT JOIN disease         d  ON d.dis_id  = pd.dis_id
            GROUP BY p.prt_id
            ORDER BY p.prt_name;
        """)
        proteins = cur.fetchall()
    return render_template("proteins/list.html", proteins=proteins)


@bp.route("/new", methods=["GET", "POST"])
@login_required
def new():
    form = ProteinForm()
    conn = get_conn()

    with conn.cursor() as cur:
        cur.execute("SELECT dis_id, dis_name FROM disease ORDER BY dis_name;")
        form.disease_ids.choices = [(r["dis_id"], r["dis_name"]) for r in cur.fetchall()]

    if form.validate_on_submit():
        try:
            with conn.cursor() as cur:
                cur.execute(
                    """
                    INSERT INTO protein (prt_pdb_code, prt_name)
                    VALUES (%s, %s)
                    RETURNING prt_id;
                    """,
                    (form.pdb_code.data.upper().strip(),
                     form.name.data.strip()),
                )
                new_prt_id = cur.fetchone()["prt_id"]

                for dis_id in form.disease_ids.data:
                    cur.execute(
                        "INSERT INTO protein_disease (prt_id, dis_id) VALUES (%s, %s);",
                        (new_prt_id, dis_id),
                    )

            conn.commit()
            flash(f"Protein '{form.name.data}' added.", "success")
            return redirect(url_for("proteins.index"))
        except psycopg.errors.UniqueViolation:
            conn.rollback()
            form.pdb_code.errors.append("That PDB code is already registered.")

    return render_template("proteins/new.html", form=form)
