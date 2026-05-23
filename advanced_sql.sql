-- =====================================================================
--  Atlas — Advanced SQL objects
--
--  Run AFTER schema.sql + seed.sql + app_credential.sql, while connected
--  to the "atlas" database.
--
--  This file creates:
--    1.  v_compound_efficacy      (VIEW)        — saved FR-d 6-table JOIN
--    2.  fn_best_score            (FUNCTION)    — min docking score for (cmp, prt)
--    3.  sp_log_simulation_safe   (PROCEDURE)   — validated simulation insert
--    4.  sim_audit_log            (TABLE)       — audit-trail for DOCKING_SIMULATION
--    5.  trg_audit_simulation     (FUNCTION)    — trigger function
--    6.  simulation_after_insert  (TRIGGER)     — fires on every new simulation row
--
--  See §9 of the Atlas Final Report for the rationale and discussion.
-- =====================================================================

-- ---- 1.  VIEW: V_COMPOUND_EFFICACY -----------------------------------
DROP VIEW IF EXISTS v_compound_efficacy CASCADE;

CREATE OR REPLACE VIEW v_compound_efficacy AS
SELECT  s.sim_id,
        c.cmp_id,
        c.cmp_chemical_name,
        c.cmp_molecular_formula,
        c.cmp_molecular_weight,
        p.prt_id,
        p.prt_pdb_code,
        p.prt_name,
        s.sim_docking_score_kcal_mol           AS score,
        s.sim_datetime,
        sw.sw_name || ' ' || sw.sw_version     AS software,
        r.res_first_name || ' ' || r.res_last_name AS researcher,
        STRING_AGG(DISTINCT pl.plt_scientific_name,
                   ', ' ORDER BY pl.plt_scientific_name) AS source_plants
FROM    docking_simulation s
JOIN    compound      c   ON c.cmp_id  = s.sim_cmp_id
JOIN    protein       p   ON p.prt_id  = s.sim_prt_id
JOIN    software_tool sw  ON sw.sw_id  = s.sim_sw_id
JOIN    researcher    r   ON r.res_id  = s.sim_res_id
LEFT JOIN plant_compound pc ON pc.cmp_id = c.cmp_id
LEFT JOIN plant          pl ON pl.plt_id  = pc.plt_id
GROUP BY s.sim_id, c.cmp_id, p.prt_id, sw.sw_id, r.res_id;

COMMENT ON VIEW v_compound_efficacy IS
  'FR-d compound-efficacy report. Six-table JOIN exposed as a view so '
  'application and ad-hoc queries do not have to repeat the SQL.';


-- ---- 2.  FUNCTION: fn_best_score(cmp_id, prt_id) ---------------------
CREATE OR REPLACE FUNCTION fn_best_score(
    p_cmp_id  INTEGER,
    p_prt_id  INTEGER
) RETURNS NUMERIC AS $$
DECLARE
    best  NUMERIC;
BEGIN
    SELECT MIN(sim_docking_score_kcal_mol)
    INTO   best
    FROM   docking_simulation
    WHERE  sim_cmp_id = p_cmp_id
      AND  sim_prt_id = p_prt_id;
    RETURN best;
END;
$$ LANGUAGE plpgsql STABLE;

COMMENT ON FUNCTION fn_best_score(INTEGER, INTEGER) IS
  'Returns the strongest (most-negative) docking score recorded for a '
  '(compound, protein) pair, or NULL if no simulation has run for that pair.';


-- ---- 3.  PROCEDURE: sp_log_simulation_safe ---------------------------
CREATE OR REPLACE PROCEDURE sp_log_simulation_safe(
    p_res_id  INTEGER,
    p_cmp_id  INTEGER,
    p_prt_id  INTEGER,
    p_sw_id   INTEGER,
    p_score   NUMERIC,
    p_notes   TEXT DEFAULT NULL
) AS $$
BEGIN
    -- Validate score range (defense-in-depth — schema also has a CHECK)
    IF p_score IS NULL OR p_score NOT BETWEEN -25 AND 5 THEN
        RAISE EXCEPTION 'Score % is out of the valid AutoDock Vina range (-25 to 5).', p_score;
    END IF;

    -- Validate researcher exists
    IF NOT EXISTS (SELECT 1 FROM researcher WHERE res_id = p_res_id) THEN
        RAISE EXCEPTION 'Researcher % does not exist.', p_res_id;
    END IF;

    -- Skip duplicate same-day, same-software simulations
    IF EXISTS (
        SELECT 1 FROM docking_simulation
        WHERE  sim_cmp_id = p_cmp_id
          AND  sim_prt_id = p_prt_id
          AND  sim_sw_id  = p_sw_id
          AND  sim_datetime::date = CURRENT_DATE
    ) THEN
        RAISE NOTICE 'A simulation for this (compound, protein, software) pair already exists today; skipping.';
        RETURN;
    END IF;

    INSERT INTO docking_simulation
        (sim_res_id, sim_cmp_id, sim_prt_id, sim_sw_id,
         sim_docking_score_kcal_mol, sim_notes)
    VALUES
        (p_res_id, p_cmp_id, p_prt_id, p_sw_id, p_score, p_notes);

    RAISE NOTICE 'Simulation logged successfully.';
END;
$$ LANGUAGE plpgsql;

COMMENT ON PROCEDURE sp_log_simulation_safe(INTEGER, INTEGER, INTEGER, INTEGER, NUMERIC, TEXT) IS
  'Inserts a docking simulation after validating the score range, '
  'researcher existence, and absence of duplicate same-day runs.';


-- ---- 4.  TABLE: sim_audit_log ----------------------------------------
CREATE TABLE IF NOT EXISTS sim_audit_log (
    log_id        SERIAL PRIMARY KEY,
    sim_id        INTEGER      NOT NULL,
    res_id        INTEGER      NOT NULL,
    cmp_id        INTEGER      NOT NULL,
    prt_id        INTEGER      NOT NULL,
    score         NUMERIC(7,3) NOT NULL,
    action_type   CHAR(1)      NOT NULL,    -- 'I'=insert, 'U'=update, 'D'=delete
    action_time   TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_action_type CHECK (action_type IN ('I','U','D'))
);

CREATE INDEX IF NOT EXISTS idx_audit_sim ON sim_audit_log (sim_id);
CREATE INDEX IF NOT EXISTS idx_audit_res ON sim_audit_log (res_id, action_time);

COMMENT ON TABLE sim_audit_log IS
  'Tamper-resistant log of every DOCKING_SIMULATION change. Populated '
  'automatically by the simulation_after_change trigger.';


-- ---- 5.  TRIGGER FUNCTION --------------------------------------------
CREATE OR REPLACE FUNCTION trg_audit_simulation() RETURNS TRIGGER AS $$
BEGIN
    IF (TG_OP = 'INSERT') THEN
        INSERT INTO sim_audit_log
            (sim_id, res_id, cmp_id, prt_id, score, action_type)
        VALUES
            (NEW.sim_id, NEW.sim_res_id, NEW.sim_cmp_id, NEW.sim_prt_id,
             NEW.sim_docking_score_kcal_mol, 'I');
        RETURN NEW;
    ELSIF (TG_OP = 'UPDATE') THEN
        INSERT INTO sim_audit_log
            (sim_id, res_id, cmp_id, prt_id, score, action_type)
        VALUES
            (NEW.sim_id, NEW.sim_res_id, NEW.sim_cmp_id, NEW.sim_prt_id,
             NEW.sim_docking_score_kcal_mol, 'U');
        RETURN NEW;
    ELSIF (TG_OP = 'DELETE') THEN
        INSERT INTO sim_audit_log
            (sim_id, res_id, cmp_id, prt_id, score, action_type)
        VALUES
            (OLD.sim_id, OLD.sim_res_id, OLD.sim_cmp_id, OLD.sim_prt_id,
             OLD.sim_docking_score_kcal_mol, 'D');
        RETURN OLD;
    END IF;
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

COMMENT ON FUNCTION trg_audit_simulation() IS
  'Trigger function that mirrors every DML change on DOCKING_SIMULATION '
  'into sim_audit_log. TG_OP is set automatically by PostgreSQL to '
  'INSERT, UPDATE, or DELETE.';


-- ---- 6.  TRIGGERS ----------------------------------------------------
-- Row-level: fires once for each affected row.
DROP TRIGGER IF EXISTS simulation_after_change ON docking_simulation;

CREATE TRIGGER simulation_after_change
AFTER INSERT OR UPDATE OR DELETE ON docking_simulation
FOR EACH ROW
EXECUTE FUNCTION trg_audit_simulation();


-- =====================================================================
--  Verification
-- =====================================================================
-- After running this file, the following should produce results:
--   SELECT * FROM v_compound_efficacy LIMIT 5;
--   SELECT fn_best_score(1, 1);
--   SELECT * FROM sim_audit_log ORDER BY action_time DESC LIMIT 5;
--
-- To test the trigger end-to-end:
--   CALL sp_log_simulation_safe(1, 1, 1, 1, -8.123, 'Trigger test');
--   SELECT sim_id, action_type, action_time FROM sim_audit_log
--    ORDER BY action_time DESC LIMIT 1;
-- =====================================================================

SELECT 'v_compound_efficacy'  AS object, COUNT(*) AS rows FROM v_compound_efficacy
UNION ALL SELECT 'sim_audit_log',         COUNT(*) FROM sim_audit_log;
