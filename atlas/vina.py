"""
Atlas — AutoDock Vina + Open Babel integration.

Runs the docking pipeline synchronously in the request thread:
    SMILES  --[obabel --gen3d slow]-->  ligand.pdbqt
    ligand + receptor + search box  --[vina]-->  docked.pdbqt + log
    parse log  -->  top binding score (kcal/mol)

For class-scale single-user demo work, synchronous is fine — the request
blocks for 30-120 seconds while Vina runs. For multi-user production
deployment this should move to a Celery / RQ background queue.
"""
import os
import re
import shutil
import subprocess
import tempfile
from pathlib import Path
from typing import NamedTuple, Tuple

# Resolve executables once at import time, falling back to bare names so a
# bad install just produces a clear runtime error rather than a crash here.
VINA_CMD = shutil.which("vina") or "vina"
OBABEL_CMD = shutil.which("obabel") or "obabel"

# Hard caps so a runaway job can't lock up the web worker.
OBABEL_TIMEOUT_SECONDS = 60
VINA_TIMEOUT_SECONDS = 300     # 5 minutes


class DockingError(RuntimeError):
    """Raised when any step of the docking pipeline fails."""


class DockingResult(NamedTuple):
    score_kcal_mol: float
    log_text: str
    output_pdbqt: Path
    software_name: str          # "AutoDock Vina"
    software_version: str       # e.g. "1.2.5"

    @property
    def software_label(self) -> str:
        return f"{self.software_name} {self.software_version}"


# =========================================================================
#  Vina version detection
# =========================================================================

_VERSION_PATTERN = re.compile(r"v?(\d+\.\d+(?:\.\d+)?)")


def get_vina_version() -> str:
    """Return Vina version like '1.2.5'. Raises DockingError on failure."""
    try:
        proc = subprocess.run(
            [VINA_CMD, "--version"],
            capture_output=True, text=True, timeout=10,
        )
    except FileNotFoundError:
        raise DockingError(
            f"AutoDock Vina executable not found. Tried '{VINA_CMD}'. "
            "Install it and add it to PATH."
        )
    except subprocess.TimeoutExpired:
        raise DockingError("'vina --version' timed out.")
    output = (proc.stdout + proc.stderr).strip()
    match = _VERSION_PATTERN.search(output)
    if not match:
        raise DockingError(f"Couldn't parse Vina version from: {output!r}")
    return match.group(1)


# =========================================================================
#  SMILES → 3D ligand PDBQT
# =========================================================================

def smiles_to_pdbqt(smiles: str, output_path: Path) -> None:
    """
    Convert SMILES string into a 3D ligand PDBQT via Open Babel.

    Uses --gen3d slow to avoid Open Babel 3.1.1's aromatic-ring template
    coordinate bug we saw during install.
    """
    smiles = (smiles or "").strip()
    if not smiles:
        raise DockingError("Empty SMILES string.")

    try:
        proc = subprocess.run(
            [OBABEL_CMD, f"-:{smiles}",
             "-O", str(output_path),
             "--gen3d", "slow"],
            capture_output=True, text=True,
            timeout=OBABEL_TIMEOUT_SECONDS,
        )
    except FileNotFoundError:
        raise DockingError(
            f"Open Babel executable not found. Tried '{OBABEL_CMD}'."
        )
    except subprocess.TimeoutExpired:
        raise DockingError(
            f"Open Babel exceeded the {OBABEL_TIMEOUT_SECONDS}s timeout."
        )

    if not output_path.exists() or output_path.stat().st_size == 0:
        stderr = proc.stderr.strip() or proc.stdout.strip() or "no output"
        raise DockingError(
            f"Open Babel produced no ligand file. Error: {stderr}"
        )


# =========================================================================
#  Run AutoDock Vina
# =========================================================================

def run_vina(
    receptor_path: Path,
    ligand_path: Path,
    center: Tuple[float, float, float],
    size: Tuple[float, float, float],
    out_dir: Path,
    *,
    exhaustiveness: int = 8,
    cpu: int = 2,
) -> Tuple[Path, str]:
    """
    Run AutoDock Vina synchronously.

    Returns (output_pdbqt_path, full_log_text).
    Raises DockingError on timeout or non-zero exit.
    """
    cx, cy, cz = center
    sx, sy, sz = size
    out_pdbqt = out_dir / "docked.pdbqt"

    cmd = [
        VINA_CMD,
        "--receptor", str(receptor_path),
        "--ligand", str(ligand_path),
        "--center_x", str(cx),
        "--center_y", str(cy),
        "--center_z", str(cz),
        "--size_x", str(sx),
        "--size_y", str(sy),
        "--size_z", str(sz),
        "--out", str(out_pdbqt),
        "--exhaustiveness", str(exhaustiveness),
        "--cpu", str(cpu),
    ]

    try:
        proc = subprocess.run(
            cmd, capture_output=True, text=True,
            timeout=VINA_TIMEOUT_SECONDS,
            cwd=str(out_dir),
        )
    except subprocess.TimeoutExpired:
        raise DockingError(
            f"Vina exceeded the {VINA_TIMEOUT_SECONDS}s timeout. "
            "Try lowering exhaustiveness, shrinking the search box, "
            "or using a simpler ligand."
        )

    log = (proc.stdout or "") + (("\n" + proc.stderr) if proc.stderr else "")

    if proc.returncode != 0:
        raise DockingError(
            f"Vina exited with code {proc.returncode}.\n"
            f"Last 1 KB of output:\n{log[-1000:]}"
        )
    if not out_pdbqt.exists() or out_pdbqt.stat().st_size == 0:
        raise DockingError(
            "Vina produced no output file.\n"
            f"Last 1 KB of output:\n{log[-1000:]}"
        )
    return out_pdbqt, log


# =========================================================================
#  Parse Vina log to extract the top binding score
# =========================================================================

# Vina prints a table like:
#
# mode |   affinity | dist from best mode
#      | (kcal/mol) | rmsd l.b.| rmsd u.b.
# -----+------------+----------+----------
#    1       -9.234      0.000      0.000
#    2       -8.892      1.345      2.456
#
# We want the line whose first non-whitespace token is "1".

_SCORE_LINE = re.compile(r"^\s*1\s+(-?\d+\.\d+)\s+", re.MULTILINE)


def parse_top_score(log_text: str) -> float:
    """Extract mode-1 affinity from a Vina log. Raises DockingError if absent."""
    match = _SCORE_LINE.search(log_text)
    if not match:
        raise DockingError(
            "Couldn't find a binding-score line in Vina output.\n"
            f"Last 800 chars:\n{log_text[-800:]}"
        )
    return float(match.group(1))


# =========================================================================
#  Top-level pipeline
# =========================================================================

def run_docking_pipeline(
    smiles: str,
    receptor_path: Path,
    center: Tuple[float, float, float],
    size: Tuple[float, float, float],
    *,
    work_dir: Path = None,
) -> DockingResult:
    """
    End-to-end: SMILES → ligand prep → Vina docking → parsed score.

    The caller may pass a work_dir; otherwise a temp directory is created.
    The temp directory is NOT cleaned up here — the caller decides whether
    to keep intermediate files for download or wipe them.
    """
    if work_dir is None:
        work_dir = Path(tempfile.mkdtemp(prefix="atlas_vina_"))
    work_dir = Path(work_dir)
    work_dir.mkdir(parents=True, exist_ok=True)

    ligand_path = work_dir / "ligand.pdbqt"
    smiles_to_pdbqt(smiles, ligand_path)

    out_pdbqt, log = run_vina(
        receptor_path, ligand_path, center, size, work_dir
    )
    score = parse_top_score(log)
    version = get_vina_version()

    return DockingResult(
        score_kcal_mol=score,
        log_text=log,
        output_pdbqt=out_pdbqt,
        software_name="AutoDock Vina",
        software_version=version,
    )
