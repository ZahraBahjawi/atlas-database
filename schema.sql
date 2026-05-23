-- =====================================================================
--  Atlas — Flora & Drug Discovery Database
--  Schema DDL for PostgreSQL  (13 tables, 3NF / BCNF / 4NF compliant)
--  CSC 3326 — Database Systems — Spring 2026
--  Authors: FatimaZahra Bahjawi, Rania Ettair, Salma Abdelhak
--
--  Run order:
--    1) Connect as a superuser to PostgreSQL.
--    2) CREATE DATABASE atlas;       \c atlas
--    3) Run this whole file:         \i schema.sql
--    4) Then run seed.sql for the lookup-table data.
-- =====================================================================

-- Drop in reverse-FK order (safe to re-run during development)
DROP TABLE IF EXISTS docking_simulation CASCADE;
DROP TABLE IF EXISTS plant_compound    CASCADE;
DROP TABLE IF EXISTS protein_disease   CASCADE;
DROP TABLE IF EXISTS plant_region      CASCADE;
DROP TABLE IF EXISTS researcher        CASCADE;
DROP TABLE IF EXISTS plant             CASCADE;
DROP TABLE IF EXISTS compound          CASCADE;
DROP TABLE IF EXISTS protein           CASCADE;
DROP TABLE IF EXISTS software_tool     CASCADE;
DROP TABLE IF EXISTS extraction_method CASCADE;
DROP TABLE IF EXISTS disease           CASCADE;
DROP TABLE IF EXISTS region            CASCADE;
DROP TABLE IF EXISTS role              CASCADE;

-- =====================================================================
--  LOOKUP TABLES  (no FK dependencies — created first)
-- =====================================================================

CREATE TABLE role (
    rol_id           SERIAL PRIMARY KEY,
    rol_label        VARCHAR(40)  NOT NULL UNIQUE,
    rol_description  VARCHAR(200)
);
COMMENT ON TABLE role IS 'BR-1: controlled vocabulary for researcher roles.';

CREATE TABLE region (
    reg_id       SERIAL PRIMARY KEY,
    reg_name     VARCHAR(80)  NOT NULL UNIQUE,
    reg_country  VARCHAR(60)  NOT NULL DEFAULT 'Morocco'
);
COMMENT ON TABLE region IS 'BR-3: controlled vocabulary for plant collection regions.';

CREATE TABLE disease (
    dis_id        SERIAL PRIMARY KEY,
    dis_name      VARCHAR(120) NOT NULL UNIQUE,
    dis_category  VARCHAR(60)
);
COMMENT ON TABLE disease IS 'BR-7: controlled vocabulary for diseases linked to proteins.';

CREATE TABLE extraction_method (
    ext_id               SERIAL PRIMARY KEY,
    ext_name             VARCHAR(80)  NOT NULL UNIQUE,
    ext_typical_solvent  VARCHAR(60),
    ext_description      TEXT
);
COMMENT ON TABLE extraction_method IS 'BR-5/6: controlled vocabulary for plant–compound extraction methods.';

CREATE TABLE software_tool (
    sw_id       SERIAL PRIMARY KEY,
    sw_name     VARCHAR(60)  NOT NULL,
    sw_version  VARCHAR(40)  NOT NULL,
    sw_vendor   VARCHAR(80),
    CONSTRAINT  uq_software UNIQUE (sw_name, sw_version)
);
COMMENT ON TABLE software_tool IS 'BR-9: docking software registry; reproducibility requires (name, version) tuples.';

-- =====================================================================
--  ENTITY TABLES
-- =====================================================================

CREATE TABLE researcher (
    res_id           SERIAL PRIMARY KEY,
    res_aui_email    VARCHAR(120) NOT NULL UNIQUE,
    res_first_name   VARCHAR(60)  NOT NULL,
    res_last_name    VARCHAR(60)  NOT NULL,
    res_role_id      INTEGER      NOT NULL,
    -- BR-2: no password_hash here; auth is an application-layer concern.
    -- For demo purposes the app stores a hash in a separate auth table or KV store.
    CONSTRAINT fk_researcher_role
        FOREIGN KEY (res_role_id) REFERENCES role(rol_id)
        ON UPDATE CASCADE ON DELETE RESTRICT
);

CREATE TABLE plant (
    plt_id                    SERIAL PRIMARY KEY,
    plt_scientific_name       VARCHAR(120) NOT NULL UNIQUE,
    plt_common_name           VARCHAR(120),
    plt_conservation_status   VARCHAR(40)
        CHECK (plt_conservation_status IN
              ('Least Concern','Near Threatened','Vulnerable',
               'Endangered','Critically Endangered','Data Deficient'))
);

CREATE TABLE compound (
    cmp_id                 SERIAL PRIMARY KEY,
    cmp_chemical_name      VARCHAR(200) NOT NULL,
    cmp_smiles             TEXT         NOT NULL UNIQUE,
    cmp_molecular_formula  VARCHAR(80),
    cmp_molecular_weight   NUMERIC(10,3) CHECK (cmp_molecular_weight > 0)
);
COMMENT ON COLUMN compound.cmp_molecular_weight IS
  'Stored-derived from cmp_molecular_formula. Justified for Lipinski Rule-of-Five filtering.';

CREATE TABLE protein (
    prt_id        SERIAL PRIMARY KEY,
    prt_pdb_code  CHAR(4)      NOT NULL UNIQUE,   -- PDB codes are 4 chars
    prt_name      VARCHAR(200) NOT NULL
);

-- =====================================================================
--  BRIDGE TABLES
-- =====================================================================

CREATE TABLE plant_region (
    plt_id  INTEGER NOT NULL,
    reg_id  INTEGER NOT NULL,
    PRIMARY KEY (plt_id, reg_id),
    CONSTRAINT fk_pr_plant   FOREIGN KEY (plt_id) REFERENCES plant(plt_id)   ON DELETE CASCADE,
    CONSTRAINT fk_pr_region  FOREIGN KEY (reg_id) REFERENCES region(reg_id)  ON DELETE RESTRICT
);

CREATE TABLE protein_disease (
    prt_id  INTEGER NOT NULL,
    dis_id  INTEGER NOT NULL,
    PRIMARY KEY (prt_id, dis_id),
    CONSTRAINT fk_pd_protein  FOREIGN KEY (prt_id) REFERENCES protein(prt_id)  ON DELETE CASCADE,
    CONSTRAINT fk_pd_disease  FOREIGN KEY (dis_id) REFERENCES disease(dis_id)  ON DELETE RESTRICT
);

CREATE TABLE plant_compound (
    plt_id              INTEGER       NOT NULL,
    cmp_id              INTEGER       NOT NULL,
    ext_id              INTEGER       NOT NULL,           -- BR-6: method is part of PK
    pc_yield_amount     NUMERIC(10,4) CHECK (pc_yield_amount >= 0),
    pc_yield_unit       VARCHAR(8)    CHECK (pc_yield_unit IN ('g','mg','µg','%','mg/g')),
    pc_extraction_date  DATE,
    PRIMARY KEY (plt_id, cmp_id, ext_id),
    CONSTRAINT fk_pc_plant    FOREIGN KEY (plt_id) REFERENCES plant(plt_id)              ON DELETE CASCADE,
    CONSTRAINT fk_pc_compound FOREIGN KEY (cmp_id) REFERENCES compound(cmp_id)           ON DELETE CASCADE,
    CONSTRAINT fk_pc_method   FOREIGN KEY (ext_id) REFERENCES extraction_method(ext_id)  ON DELETE RESTRICT
);

-- =====================================================================
--  DOCKING_SIMULATION  (depends on RES, CMP, PRT, SW)
-- =====================================================================

CREATE TABLE docking_simulation (
    sim_id                       SERIAL PRIMARY KEY,
    sim_res_id                   INTEGER       NOT NULL,
    sim_cmp_id                   INTEGER       NOT NULL,
    sim_prt_id                   INTEGER       NOT NULL,
    sim_sw_id                    INTEGER       NOT NULL,
    sim_docking_score_kcal_mol   NUMERIC(7,3)  NOT NULL
        CHECK (sim_docking_score_kcal_mol BETWEEN -25 AND 5),  -- typical Vina range
    sim_datetime                 TIMESTAMP     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    sim_notes                    TEXT,
    CONSTRAINT fk_sim_researcher FOREIGN KEY (sim_res_id) REFERENCES researcher(res_id)        ON DELETE RESTRICT,
    CONSTRAINT fk_sim_compound   FOREIGN KEY (sim_cmp_id) REFERENCES compound(cmp_id)          ON DELETE RESTRICT,
    CONSTRAINT fk_sim_protein    FOREIGN KEY (sim_prt_id) REFERENCES protein(prt_id)           ON DELETE RESTRICT,
    CONSTRAINT fk_sim_software   FOREIGN KEY (sim_sw_id)  REFERENCES software_tool(sw_id)      ON DELETE RESTRICT
);
COMMENT ON COLUMN docking_simulation.sim_docking_score_kcal_mol IS
  'BR-9: stored at run time, never re-derived. Lower (more negative) = stronger bond.';

-- =====================================================================
--  PERFORMANCE INDEXES (non-PK, non-UNIQUE)
-- =====================================================================

-- For the §FR-d query "compounds bound to protein X with score < threshold"
CREATE INDEX idx_sim_protein_score ON docking_simulation (sim_prt_id, sim_docking_score_kcal_mol);

-- For "all simulations by researcher X"
CREATE INDEX idx_sim_researcher    ON docking_simulation (sim_res_id);

-- For "compounds extracted from plant X"
CREATE INDEX idx_pc_plant          ON plant_compound (plt_id);
CREATE INDEX idx_pc_compound       ON plant_compound (cmp_id);

-- For protein–disease drill-down
CREATE INDEX idx_pd_disease        ON protein_disease (dis_id);

-- =====================================================================
--  Verification
-- =====================================================================
-- After running this file, verify with:
--   \dt                                  -- list all 13 tables
--   SELECT count(*) FROM information_schema.tables WHERE table_schema = 'public';  -- should be 13
