"""
Atlas — docking-simulation blueprint.

Three flows:
  - /docking/                    : list of all simulations.
  - /docking/<sim_id>/view       : detail page + 3D viewer (3Dmol.js).
  - /docking/new                 : manual entry (FR-c as originally proposed).
  - /docking/run                 : in-app docking via Vina (Option C upgrade).

All flows insert into the same docking_simulation table.
"""
import shutil
import tempfile
from pathlib import Path

from flask import (
    Blueprint, render_template, redirect, url_for, flash, abort, current_app,
)
from flask_login import login_required, current_user
from flask_wtf import FlaskForm
from flask_wtf.file import FileField, FileRequired, FileAllowed
from werkzeug.utils import secure_filename
from wtforms import (
    SelectField, DecimalField, TextAreaField, SubmitField, FloatField,
)
from wtforms.validators import DataRequired, NumberRange, Optional, Length

from .db import get_conn
from .vina import run_docking_pipeline, DockingError

bp = Blueprint("docking", __name__,
               template_folder="templates", url_prefix="/docking")


# =====================================================================
#  Helpers
# =====================================================================

def _sim_files_dir(sim_id: int) -> Path:
    """Disk path of the persisted PDBQT files for a simulation."""
    return Path(current_app.static_folder) / "docking" / str(sim_id)


def _has_structural_files(sim_id: int) -> bool:
    d = _sim_files_dir(sim_id)
    return (d / "receptor.pdbqt").exists() and (d / "docked.pdbqt").exists()


# =====================================================================
#  Forms
# =====================================================================

class SimulationForm(FlaskForm):
    """Manual entry (existing)."""
    cmp_id = SelectField("Compound",       coerce=int, validators=[DataRequired()])
    prt_id = SelectField("Target protein", coerce=int, validators=[DataRequired()])
    sw_id  = SelectField("Software tool",  coerce=int, validators=[DataRequired()])
    score  = DecimalField(
        "Binding score (kcal/mol)", places=3,
        validators=[DataRequired(),
                    NumberRange(min=-25, max=5,
                                message="Typical Vina range is −25 to 5 kcal/mol.")],
    )
    notes  = TextAreaField("Notes", validators=[Optional(), Length(max=2000)])
    submit = SubmitField("Log simulation")


class RunDockingForm(FlaskForm):
    """In-app docking (Option C)."""
    cmp_id        = SelectField("Compound (its SMILES will be used)",
                                coerce=int, validators=[DataRequired()])
    prt_id        = SelectField("Target protein (for record-keeping)",
                                coerce=int, validators=[DataRequired()])
    receptor_file = FileField(
        "Prepared receptor PDBQT",
        validators=[FileRequired(),
                    FileAllowed(["pdbqt"], "Only .pdbqt files are accepted.")],
    )
    center_x = FloatField("Center X (Å)", validators=[DataRequired()])
    center_y = FloatField("Center Y (Å)", validators=[DataRequired()])
    center_z = FloatField("Center Z (Å)", validators=[DataRequired()])
    size_x   = FloatField("Size X (Å)", default=25.0,
                          validators=[DataRequired(), NumberRange(min=1, max=80)])
    size_y   = FloatField("Size Y (Å)", default=25.0,
                          validators=[DataRequired(), NumberRange(min=1, max=80)])
    size_z   = FloatField("Size Z (Å)", default=25.0,
                          validators=[DataRequired(), NumberRange(min=1, max=80)])
    notes    = TextAreaField("Notes", validators=[Optional(), Length(max=2000)])
    submit   = SubmitField("Run docking")


# =====================================================================
#  Routes
# =====================================================================

@bp.route("/")
@login_required
def index():
    with get_conn().cursor() as cur:
        cur.execute("""
            SELECT  s.sim_id,
                    s.sim_docking_score_kcal_mol AS score,
                    s.sim_datetime,
                    s.sim_notes,
                    r.res_first_name || ' ' || r.res_last_name AS researcher_name,
                    c.cmp_chemical_name                       AS compound_name,
                    p.prt_pdb_code,
                    p.prt_name                                AS protein_name,
                    sw.sw_name || ' ' || sw.sw_version        AS software_label
            FROM    docking_simulation s
            JOIN    researcher    r  ON r.res_id  = s.sim_res_id
            JOIN    compound      c  ON c.cmp_id  = s.sim_cmp_id
            JOIN    protein       p  ON p.prt_id  = s.sim_prt_id
            JOIN    software_tool sw ON sw.sw_id  = s.sim_sw_id
            ORDER BY s.sim_datetime DESC, s.sim_id DESC;
        """)
        sims = cur.fetchall()

    # Tag each row with whether it has structural files for 3D viewing.
    for s in sims:
        s["has_3d"] = _has_structural_files(s["sim_id"])

    return render_template("docking/list.html", sims=sims)


@bp.route("/<int:sim_id>/view")
@login_required
def view(sim_id):
    """Detail page with 3D molecular viewer when structural files exist."""
    with get_conn().cursor() as cur:
        cur.execute("""
            SELECT  s.sim_id, s.sim_docking_score_kcal_mol AS score,
                    s.sim_datetime, s.sim_notes,
                    c.cmp_chemical_name       AS compound_name,
                    c.cmp_smiles,
                    c.cmp_molecular_formula,
                    c.cmp_molecular_weight,
                    p.prt_pdb_code,
                    p.prt_name                AS protein_name,
                    sw.sw_name || ' ' || sw.sw_version AS software_label,
                    r.res_first_name || ' ' || r.res_last_name AS researcher_name
            FROM    docking_simulation s
            JOIN    compound      c  ON c.cmp_id = s.sim_cmp_id
            JOIN    protein       p  ON p.prt_id = s.sim_prt_id
            JOIN    software_tool sw ON sw.sw_id = s.sim_sw_id
            JOIN    researcher    r  ON r.res_id = s.sim_res_id
            WHERE   s.sim_id = %s;
        """, (sim_id,))
        sim = cur.fetchone()

    if sim is None:
        abort(404)

    if _has_structural_files(sim_id):
        receptor_url = url_for("static", filename=f"docking/{sim_id}/receptor.pdbqt")
        ligand_url   = url_for("static", filename=f"docking/{sim_id}/docked.pdbqt")
    else:
        receptor_url = None
        ligand_url   = None

    return render_template(
        "docking/view.html", sim=sim,
        receptor_url=receptor_url, ligand_url=ligand_url,
    )


@bp.route("/new", methods=["GET", "POST"])
@login_required
def new():
    """Manual-entry flow (FR-c)."""
    form = SimulationForm()
    conn = get_conn()
    with conn.cursor() as cur:
        cur.execute("SELECT cmp_id, cmp_chemical_name FROM compound ORDER BY cmp_chemical_name;")
        form.cmp_id.choices = [(r["cmp_id"], r["cmp_chemical_name"]) for r in cur.fetchall()]
        cur.execute("SELECT prt_id, prt_pdb_code, prt_name FROM protein ORDER BY prt_name;")
        form.prt_id.choices = [(r["prt_id"], f"{r['prt_pdb_code']} — {r['prt_name']}")
                               for r in cur.fetchall()]
        cur.execute("SELECT sw_id, sw_name, sw_version FROM software_tool ORDER BY sw_name, sw_version;")
        form.sw_id.choices = [(r["sw_id"], f"{r['sw_name']} {r['sw_version']}")
                              for r in cur.fetchall()]

    if not form.cmp_id.choices:
        flash("Add at least one compound before logging a simulation.", "warning")
        return redirect(url_for("compounds.new"))
    if not form.prt_id.choices:
        flash("Add at least one protein before logging a simulation.", "warning")
        return redirect(url_for("proteins.new"))

    if form.validate_on_submit():
        with conn.cursor() as cur:
            cur.execute(
                """
                INSERT INTO docking_simulation
                    (sim_res_id, sim_cmp_id, sim_prt_id, sim_sw_id,
                     sim_docking_score_kcal_mol, sim_notes)
                VALUES (%s, %s, %s, %s, %s, %s);
                """,
                (current_user.res_id,
                 form.cmp_id.data,
                 form.prt_id.data,
                 form.sw_id.data,
                 form.score.data,
                 (form.notes.data or "").strip() or None),
            )
        conn.commit()
        flash("Simulation logged.", "success")
        return redirect(url_for("docking.index"))

    return render_template("docking/new.html", form=form)


@bp.route("/run", methods=["GET", "POST"])
@login_required
def run():
    """In-app docking via Vina."""
    form = RunDockingForm()
    conn = get_conn()
    with conn.cursor() as cur:
        cur.execute("SELECT cmp_id, cmp_chemical_name, cmp_smiles "
                    "FROM compound ORDER BY cmp_chemical_name;")
        form.cmp_id.choices = [(r["cmp_id"], r["cmp_chemical_name"]) for r in cur.fetchall()]
        cur.execute("SELECT prt_id, prt_pdb_code, prt_name FROM protein ORDER BY prt_name;")
        form.prt_id.choices = [(r["prt_id"], f"{r['prt_pdb_code']} — {r['prt_name']}")
                               for r in cur.fetchall()]

    if not form.cmp_id.choices:
        flash("Add at least one compound before running docking.", "warning")
        return redirect(url_for("compounds.new"))
    if not form.prt_id.choices:
        flash("Add at least one protein before running docking.", "warning")
        return redirect(url_for("proteins.new"))

    if form.validate_on_submit():
        work_dir = Path(tempfile.mkdtemp(prefix="atlas_dock_"))
        try:
            # 1. Save receptor upload to the temp work dir.
            file_storage = form.receptor_file.data
            recv_name = secure_filename(file_storage.filename or "receptor.pdbqt")
            recv_path = work_dir / recv_name
            file_storage.save(str(recv_path))

            # 2. Look up compound SMILES.
            with conn.cursor() as cur:
                cur.execute("SELECT cmp_smiles, cmp_chemical_name "
                            "FROM compound WHERE cmp_id = %s;", (form.cmp_id.data,))
                cmp_row = cur.fetchone()
            if not cmp_row:
                raise DockingError("Selected compound not found.")
            smiles = cmp_row["cmp_smiles"]
            cmp_name = cmp_row["cmp_chemical_name"]

            # 3. Run the pipeline.
            center = (form.center_x.data, form.center_y.data, form.center_z.data)
            size   = (form.size_x.data,   form.size_y.data,   form.size_z.data)
            result = run_docking_pipeline(smiles, recv_path, center, size,
                                          work_dir=work_dir)

            # 4. Find or create the SOFTWARE_TOOL row.
            with conn.cursor() as cur:
                cur.execute(
                    "SELECT sw_id FROM software_tool "
                    "WHERE sw_name = %s AND sw_version = %s;",
                    (result.software_name, result.software_version),
                )
                sw_row = cur.fetchone()
                if sw_row is not None:
                    sw_id = sw_row["sw_id"]
                else:
                    cur.execute(
                        """
                        INSERT INTO software_tool (sw_name, sw_version, sw_vendor)
                        VALUES (%s, %s, 'Scripps Research / CCSB')
                        RETURNING sw_id;
                        """,
                        (result.software_name, result.software_version),
                    )
                    sw_id = cur.fetchone()["sw_id"]

                # 5. Insert simulation row, capture sim_id.
                user_notes = (form.notes.data or "").strip()
                box_summary = (
                    f"box center=({center[0]:.1f}, {center[1]:.1f}, {center[2]:.1f}), "
                    f"size=({size[0]:.0f}, {size[1]:.0f}, {size[2]:.0f})"
                )
                full_notes = (
                    "Run via Atlas in-app docking. "
                    f"Receptor: {recv_name}. {box_summary}."
                    + (f" — {user_notes}" if user_notes else "")
                )
                cur.execute(
                    """
                    INSERT INTO docking_simulation
                        (sim_res_id, sim_cmp_id, sim_prt_id, sim_sw_id,
                         sim_docking_score_kcal_mol, sim_notes)
                    VALUES (%s, %s, %s, %s, %s, %s)
                    RETURNING sim_id;
                    """,
                    (current_user.res_id, form.cmp_id.data, form.prt_id.data,
                     sw_id, result.score_kcal_mol, full_notes),
                )
                new_sim_id = cur.fetchone()["sim_id"]

            conn.commit()

            # 6. Persist receptor + docked PDBQT (and log) to static/.
            try:
                files_dir = _sim_files_dir(new_sim_id)
                files_dir.mkdir(parents=True, exist_ok=True)
                shutil.copy2(recv_path,             files_dir / "receptor.pdbqt")
                shutil.copy2(result.output_pdbqt,   files_dir / "docked.pdbqt")
                (files_dir / "vina.log").write_text(result.log_text, encoding="utf-8")
            except OSError as e:
                # Files are nice-to-have; not fatal if disk write fails.
                flash(f"Saved simulation but couldn't persist structural files: {e}", "warning")

            flash(
                f"✓ Docking complete: {cmp_name} → "
                f"score {result.score_kcal_mol:.3f} kcal/mol "
                f"({result.software_label}).",
                "success",
            )
            return redirect(url_for("docking.view", sim_id=new_sim_id))

        except DockingError as err:
            conn.rollback()
            flash(f"Docking failed: {err}", "danger")
        except Exception as err:
            conn.rollback()
            flash(f"Unexpected error: {err}", "danger")
        finally:
            shutil.rmtree(work_dir, ignore_errors=True)

    return render_template("docking/run.html", form=form)
