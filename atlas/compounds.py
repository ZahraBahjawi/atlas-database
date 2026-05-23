"""
Atlas — compounds blueprint.
Simple list + add for chemical compounds. No PLANT_COMPOUND linking
in the UI yet — that bridge can be exercised via SQL in pgAdmin.
"""
import psycopg
from flask import Blueprint, render_template, redirect, url_for, flash
from flask_login import login_required
from flask_wtf import FlaskForm
from wtforms import StringField, DecimalField, SubmitField
from wtforms.validators import DataRequired, Length, Optional, NumberRange

from .db import get_conn

bp = Blueprint("compounds", __name__,
               template_folder="templates", url_prefix="/compounds")


class CompoundForm(FlaskForm):
    chemical_name      = StringField("Chemical name",
                                     validators=[DataRequired(), Length(max=200)])
    smiles             = StringField("SMILES string",
                                     validators=[DataRequired(), Length(max=2000)])
    molecular_formula  = StringField("Molecular formula",
                                     validators=[Optional(), Length(max=80)])
    molecular_weight   = DecimalField("Molecular weight (g/mol)",
                                      places=3,
                                      validators=[Optional(),
                                                  NumberRange(min=0, max=10000)])
    submit             = SubmitField("Save compound")


@bp.route("/")
@login_required
def index():
    with get_conn().cursor() as cur:
        cur.execute("""
            SELECT cmp_id, cmp_chemical_name, cmp_molecular_formula,
                   cmp_molecular_weight, cmp_smiles
            FROM   compound
            ORDER BY cmp_chemical_name;
        """)
        compounds = cur.fetchall()
    return render_template("compounds/list.html", compounds=compounds)


@bp.route("/new", methods=["GET", "POST"])
@login_required
def new():
    form = CompoundForm()
    conn = get_conn()
    if form.validate_on_submit():
        try:
            with conn.cursor() as cur:
                cur.execute(
                    """
                    INSERT INTO compound
                        (cmp_chemical_name, cmp_smiles,
                         cmp_molecular_formula, cmp_molecular_weight)
                    VALUES (%s, %s, %s, %s);
                    """,
                    (form.chemical_name.data.strip(),
                     form.smiles.data.strip(),
                     (form.molecular_formula.data or "").strip() or None,
                     form.molecular_weight.data),
                )
            conn.commit()
            flash(f"Compound '{form.chemical_name.data}' added.", "success")
            return redirect(url_for("compounds.index"))
        except psycopg.errors.UniqueViolation:
            conn.rollback()
            form.smiles.errors.append(
                "A compound with that SMILES string already exists."
            )
    return render_template("compounds/new.html", form=form)
