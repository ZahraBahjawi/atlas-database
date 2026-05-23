"""
Atlas — plants blueprint.
Implements FR-b: Add New Plant Species (with M:N collection regions).
"""
import psycopg
from flask import Blueprint, render_template, redirect, url_for, flash
from flask_login import login_required
from flask_wtf import FlaskForm
from wtforms import (
    StringField, SelectField, SelectMultipleField, SubmitField,
)
from wtforms.validators import DataRequired, Length, Optional
from wtforms.widgets import CheckboxInput, ListWidget

from .db import get_conn

bp = Blueprint("plants", __name__,
               template_folder="templates", url_prefix="/plants")


# IUCN Red List categories — matches the CHECK constraint in schema.sql.
CONSERVATION_STATUS_CHOICES = [
    ("",  "— Not specified —"),
    ("Least Concern",          "Least Concern"),
    ("Near Threatened",        "Near Threatened"),
    ("Vulnerable",             "Vulnerable"),
    ("Endangered",             "Endangered"),
    ("Critically Endangered",  "Critically Endangered"),
    ("Data Deficient",         "Data Deficient"),
]


class MultiCheckboxField(SelectMultipleField):
    """SelectMultipleField rendered as Bootstrap-style checkbox list."""
    widget = ListWidget(prefix_label=False)
    option_widget = CheckboxInput()


class PlantForm(FlaskForm):
    scientific_name     = StringField("Scientific name",
                                      validators=[DataRequired(), Length(max=120)])
    common_name         = StringField("Common name",
                                      validators=[Optional(), Length(max=120)])
    conservation_status = SelectField("Conservation status",
                                      choices=CONSERVATION_STATUS_CHOICES,
                                      validators=[Optional()])
    region_ids          = MultiCheckboxField("Collection regions", coerce=int)
    submit              = SubmitField("Save plant")


@bp.route("/")
@login_required
def index():
    with get_conn().cursor() as cur:
        cur.execute("""
            SELECT  p.plt_id,
                    p.plt_scientific_name,
                    p.plt_common_name,
                    p.plt_conservation_status,
                    STRING_AGG(r.reg_name, ', ' ORDER BY r.reg_name) AS regions
            FROM    plant p
            LEFT JOIN plant_region pr ON pr.plt_id = p.plt_id
            LEFT JOIN region       r  ON r.reg_id  = pr.reg_id
            GROUP BY p.plt_id
            ORDER BY p.plt_scientific_name;
        """)
        plants = cur.fetchall()
    return render_template("plants/list.html", plants=plants)


@bp.route("/new", methods=["GET", "POST"])
@login_required
def new():
    form = PlantForm()
    conn = get_conn()

    # Populate the region checkbox list from the REGION lookup.
    with conn.cursor() as cur:
        cur.execute("SELECT reg_id, reg_name FROM region ORDER BY reg_name;")
        form.region_ids.choices = [(r["reg_id"], r["reg_name"]) for r in cur.fetchall()]

    if form.validate_on_submit():
        try:
            with conn.cursor() as cur:
                cur.execute(
                    """
                    INSERT INTO plant
                        (plt_scientific_name, plt_common_name, plt_conservation_status)
                    VALUES (%s, %s, %s)
                    RETURNING plt_id;
                    """,
                    (form.scientific_name.data.strip(),
                     (form.common_name.data or "").strip() or None,
                     form.conservation_status.data or None),
                )
                new_plt_id = cur.fetchone()["plt_id"]

                # Bridge inserts for each selected region.
                for reg_id in form.region_ids.data:
                    cur.execute(
                        "INSERT INTO plant_region (plt_id, reg_id) VALUES (%s, %s);",
                        (new_plt_id, reg_id),
                    )

            conn.commit()
            flash(f"Plant '{form.scientific_name.data}' added.", "success")
            return redirect(url_for("plants.index"))

        except psycopg.errors.UniqueViolation:
            conn.rollback()
            form.scientific_name.errors.append(
                "A plant with that scientific name already exists."
            )

    return render_template("plants/new.html", form=form)
