"""
Atlas — authentication blueprint.

Implements FR-a (Researcher Login & Authentication):
  - GET/POST  /auth/signup    create a researcher + credential
  - GET/POST  /auth/login     verify password, start session
  - GET       /auth/logout    end session

Per BR-2, password hashes live in app_credential, NOT on the researcher
table. Hashes are bcrypt (60 chars), salted per row.
"""
import bcrypt
import psycopg
from flask import Blueprint, render_template, redirect, url_for, flash, request
from flask_login import (
    LoginManager, UserMixin, login_user, logout_user, login_required, current_user,
)
from flask_wtf import FlaskForm
from wtforms import StringField, PasswordField, SelectField, SubmitField
from wtforms.validators import DataRequired, Email, Length, EqualTo

from .db import get_conn

bp = Blueprint("auth", __name__, template_folder="templates")
login_manager = LoginManager()


# ---------- User model -----------------------------------------------------

class Researcher(UserMixin):
    """Lightweight user object for Flask-Login. Loaded fresh per request."""

    def __init__(self, res_id, email, first_name, last_name, role_label):
        self.id = str(res_id)            # Flask-Login expects str
        self.res_id = res_id
        self.email = email
        self.first_name = first_name
        self.last_name = last_name
        self.role_label = role_label

    @property
    def full_name(self):
        return f"{self.first_name} {self.last_name}"

    @classmethod
    def get(cls, res_id: int):
        with get_conn().cursor() as cur:
            cur.execute(
                """
                SELECT r.res_id, r.res_aui_email, r.res_first_name, r.res_last_name,
                       l.rol_label
                FROM   researcher r
                JOIN   role       l ON r.res_role_id = l.rol_id
                WHERE  r.res_id = %s;
                """,
                (res_id,),
            )
            row = cur.fetchone()
        if row is None:
            return None
        return cls(
            row["res_id"], row["res_aui_email"],
            row["res_first_name"], row["res_last_name"], row["rol_label"],
        )


@login_manager.user_loader
def _load_user(user_id):
    return Researcher.get(int(user_id))


# ---------- Forms ----------------------------------------------------------

class SignupForm(FlaskForm):
    email      = StringField("AUI Email", validators=[DataRequired(), Email(), Length(max=120)])
    first_name = StringField("First name", validators=[DataRequired(), Length(max=60)])
    last_name  = StringField("Last name",  validators=[DataRequired(), Length(max=60)])
    role_id    = SelectField("Role", coerce=int, validators=[DataRequired()])
    password   = PasswordField("Password",
                               validators=[DataRequired(), Length(min=8, max=72)])
    confirm    = PasswordField("Confirm password",
                               validators=[DataRequired(), EqualTo("password")])
    submit     = SubmitField("Create account")


class LoginForm(FlaskForm):
    email    = StringField("AUI Email", validators=[DataRequired(), Email()])
    password = PasswordField("Password", validators=[DataRequired()])
    submit   = SubmitField("Sign in")


# ---------- Routes ---------------------------------------------------------

@bp.route("/signup", methods=["GET", "POST"])
def signup():
    form = SignupForm()
    conn = get_conn()

    # Populate role dropdown from the seeded ROLE lookup.
    with conn.cursor() as cur:
        cur.execute("SELECT rol_id, rol_label FROM role ORDER BY rol_label;")
        form.role_id.choices = [(r["rol_id"], r["rol_label"]) for r in cur.fetchall()]

    if form.validate_on_submit():
        pw_hash = bcrypt.hashpw(
            form.password.data.encode("utf-8"), bcrypt.gensalt()
        ).decode("utf-8")
        try:
            with conn.cursor() as cur:
                cur.execute(
                    """
                    INSERT INTO researcher
                        (res_aui_email, res_first_name, res_last_name, res_role_id)
                    VALUES (%s, %s, %s, %s)
                    RETURNING res_id;
                    """,
                    (form.email.data.lower().strip(),
                     form.first_name.data.strip(),
                     form.last_name.data.strip(),
                     form.role_id.data),
                )
                new_res_id = cur.fetchone()["res_id"]
                cur.execute(
                    """
                    INSERT INTO app_credential (res_id, password_hash)
                    VALUES (%s, %s);
                    """,
                    (new_res_id, pw_hash),
                )
            conn.commit()
            flash("Account created. You can now sign in.", "success")
            return redirect(url_for("auth.login"))
        except psycopg.errors.UniqueViolation:
            conn.rollback()
            flash("That email is already registered.", "danger")

    return render_template("auth/signup.html", form=form)


@bp.route("/login", methods=["GET", "POST"])
def login():
    if current_user.is_authenticated:
        return redirect(url_for("main.index"))

    form = LoginForm()
    if form.validate_on_submit():
        with get_conn().cursor() as cur:
            cur.execute(
                """
                SELECT r.res_id, c.password_hash
                FROM   researcher    r
                JOIN   app_credential c ON r.res_id = c.res_id
                WHERE  r.res_aui_email = %s;
                """,
                (form.email.data.lower().strip(),),
            )
            row = cur.fetchone()

        if row and bcrypt.checkpw(
            form.password.data.encode("utf-8"),
            row["password_hash"].encode("utf-8"),
        ):
            user = Researcher.get(row["res_id"])
            login_user(user)
            # update last_login_at — minor analytics, no big deal
            with get_conn().cursor() as cur:
                cur.execute(
                    "UPDATE app_credential SET last_login_at = CURRENT_TIMESTAMP "
                    "WHERE res_id = %s;",
                    (row["res_id"],),
                )
            get_conn().commit()
            next_url = request.args.get("next") or url_for("main.index")
            return redirect(next_url)

        flash("Invalid email or password.", "danger")

    return render_template("auth/login.html", form=form)


@bp.route("/logout")
@login_required
def logout():
    logout_user()
    flash("You have been signed out.", "info")
    return redirect(url_for("auth.login"))
