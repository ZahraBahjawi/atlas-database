-- =====================================================================
--  Atlas — sample data for the demo
--
--  Run AFTER schema.sql + seed.sql + app_credential.sql, and AFTER you
--  have registered at least one researcher account through the app.
--  (We use the first registered researcher as the simulation runner.)
--
--  This file CLEARS all entity data tables (plants, compounds, proteins,
--  bridges, simulations) and re-populates them with a realistic Moroccan
--  flora / neurodegeneration dataset. Lookup tables (role, region,
--  disease, extraction_method, software_tool) and the researcher /
--  app_credential tables are preserved.
-- =====================================================================

-- ---- Wipe entity data only (preserve lookups + researcher accounts) ----
TRUNCATE docking_simulation,
         plant_compound,
         plant_region,
         protein_disease,
         plant,
         compound,
         protein
RESTART IDENTITY CASCADE;

-- =====================================================================
--  PLANTS — 10 Moroccan medicinal species
-- =====================================================================
INSERT INTO plant (plt_scientific_name, plt_common_name, plt_conservation_status) VALUES
    ('Argania spinosa',         'Argan tree',         'Vulnerable'),
    ('Cedrus atlantica',        'Atlas cedar',        'Endangered'),
    ('Origanum compactum',      'Moroccan oregano',   'Least Concern'),
    ('Rosmarinus officinalis',  'Rosemary',           'Least Concern'),
    ('Lavandula stoechas',      'Spanish lavender',   'Least Concern'),
    ('Thymus vulgaris',         'Thyme',              'Least Concern'),
    ('Tetraclinis articulata',  'Sandarac',           'Near Threatened'),
    ('Olea europaea',           'Olive',              'Least Concern'),
    ('Nigella sativa',          'Black cumin',        'Least Concern'),
    ('Pistacia lentiscus',      'Mastic tree',        'Least Concern');

-- =====================================================================
--  COMPOUNDS — 12 natural products extractable from above plants
-- =====================================================================
INSERT INTO compound (cmp_chemical_name, cmp_smiles, cmp_molecular_formula, cmp_molecular_weight) VALUES
    ('Argan triterpenoid', 'CC1=CCC2(C)CCC1C2(C)C',                                                                    'C30H50O',   426.717),
    ('Carvacrol',          'CC(C)c1ccc(C)c(O)c1',                                                                      'C10H14O',   150.218),
    ('Thymol',             'Cc1ccc(C(C)C)cc1O',                                                                        'C10H14O',   150.218),
    ('Linalool',           'CC(=CCC[C@@](C)(C=C)O)C',                                                                  'C10H18O',   154.253),
    ('Catechin',           'OC1Cc2c(O)cc(O)cc2O[C@@H]1c1ccc(O)c(O)c1',                                                 'C15H14O6',  290.271),
    ('Caffeic acid',       'OC(=O)/C=C/c1ccc(O)c(O)c1',                                                                'C9H8O4',    180.158),
    ('Oleuropein',         'CC=C1C(C(=O)OC)=COC2C1CC(=O)OCCc1ccc(O)c(O)c1',                                            'C25H32O13', 540.515),
    ('Quercetin',          'O=C1c2c(O)cc(O)cc2OC(c2ccc(O)c(O)c2)=C1O',                                                 'C15H10O7',  302.236),
    ('Thymoquinone',       'CC1=CC(=O)C(=C(C1=O)C(C)C)C',                                                              'C10H12O2',  164.204),
    ('Cedrol',             'CC1CCC2(C)C1CCC1(O)C2(C)CCC1C',                                                            'C15H26O',   222.366),
    ('Rosmarinic acid',    'OC(=O)C(OC(=O)/C=C/c1ccc(O)c(O)c1)Cc1ccc(O)c(O)c1',                                        'C18H16O8',  360.318),
    ('Resveratrol',        'OC1=CC(/C=C/C2=CC=C(O)C=C2)=CC(O)=C1',                                                     'C14H12O3',  228.247);

-- =====================================================================
--  PROTEINS — 5 neurodegeneration-related targets
-- =====================================================================
INSERT INTO protein (prt_pdb_code, prt_name) VALUES
    ('1B41', 'Acetylcholinesterase'),
    ('1J42', 'Microtubule-Associated Protein Tau'),
    ('1XQ8', 'Alpha-Synuclein'),
    ('1IYT', 'Amyloid Beta-Peptide (1-42)'),
    ('1HL5', 'Superoxide Dismutase 1');

-- =====================================================================
--  PLANT_REGION — where each species grows (M:N)
-- =====================================================================
INSERT INTO plant_region (plt_id, reg_id) VALUES
    -- Argan tree: Souss-Massa & Anti-Atlas
    ((SELECT plt_id FROM plant  WHERE plt_scientific_name='Argania spinosa'),
     (SELECT reg_id FROM region WHERE reg_name='Souss-Massa')),
    ((SELECT plt_id FROM plant  WHERE plt_scientific_name='Argania spinosa'),
     (SELECT reg_id FROM region WHERE reg_name='Anti-Atlas')),
    -- Atlas cedar: Middle & High Atlas
    ((SELECT plt_id FROM plant  WHERE plt_scientific_name='Cedrus atlantica'),
     (SELECT reg_id FROM region WHERE reg_name='Middle Atlas')),
    ((SELECT plt_id FROM plant  WHERE plt_scientific_name='Cedrus atlantica'),
     (SELECT reg_id FROM region WHERE reg_name='High Atlas')),
    -- Moroccan oregano: Rif & Mediterranean Coast
    ((SELECT plt_id FROM plant  WHERE plt_scientific_name='Origanum compactum'),
     (SELECT reg_id FROM region WHERE reg_name='Rif')),
    ((SELECT plt_id FROM plant  WHERE plt_scientific_name='Origanum compactum'),
     (SELECT reg_id FROM region WHERE reg_name='Mediterranean Coast')),
    -- Rosemary: Mediterranean & Atlantic Coast
    ((SELECT plt_id FROM plant  WHERE plt_scientific_name='Rosmarinus officinalis'),
     (SELECT reg_id FROM region WHERE reg_name='Mediterranean Coast')),
    ((SELECT plt_id FROM plant  WHERE plt_scientific_name='Rosmarinus officinalis'),
     (SELECT reg_id FROM region WHERE reg_name='Atlantic Coast')),
    -- Spanish lavender: Middle Atlas & Mediterranean
    ((SELECT plt_id FROM plant  WHERE plt_scientific_name='Lavandula stoechas'),
     (SELECT reg_id FROM region WHERE reg_name='Middle Atlas')),
    ((SELECT plt_id FROM plant  WHERE plt_scientific_name='Lavandula stoechas'),
     (SELECT reg_id FROM region WHERE reg_name='Mediterranean Coast')),
    -- Thyme: High & Middle Atlas
    ((SELECT plt_id FROM plant  WHERE plt_scientific_name='Thymus vulgaris'),
     (SELECT reg_id FROM region WHERE reg_name='High Atlas')),
    ((SELECT plt_id FROM plant  WHERE plt_scientific_name='Thymus vulgaris'),
     (SELECT reg_id FROM region WHERE reg_name='Middle Atlas')),
    -- Sandarac: Anti-Atlas & Atlantic Coast
    ((SELECT plt_id FROM plant  WHERE plt_scientific_name='Tetraclinis articulata'),
     (SELECT reg_id FROM region WHERE reg_name='Anti-Atlas')),
    ((SELECT plt_id FROM plant  WHERE plt_scientific_name='Tetraclinis articulata'),
     (SELECT reg_id FROM region WHERE reg_name='Atlantic Coast')),
    -- Olive: Mediterranean & Atlantic Coast
    ((SELECT plt_id FROM plant  WHERE plt_scientific_name='Olea europaea'),
     (SELECT reg_id FROM region WHERE reg_name='Mediterranean Coast')),
    ((SELECT plt_id FROM plant  WHERE plt_scientific_name='Olea europaea'),
     (SELECT reg_id FROM region WHERE reg_name='Atlantic Coast')),
    -- Black cumin: Saharan Region & Souss-Massa
    ((SELECT plt_id FROM plant  WHERE plt_scientific_name='Nigella sativa'),
     (SELECT reg_id FROM region WHERE reg_name='Saharan Region')),
    ((SELECT plt_id FROM plant  WHERE plt_scientific_name='Nigella sativa'),
     (SELECT reg_id FROM region WHERE reg_name='Souss-Massa')),
    -- Mastic tree: Rif & Mediterranean Coast
    ((SELECT plt_id FROM plant  WHERE plt_scientific_name='Pistacia lentiscus'),
     (SELECT reg_id FROM region WHERE reg_name='Rif')),
    ((SELECT plt_id FROM plant  WHERE plt_scientific_name='Pistacia lentiscus'),
     (SELECT reg_id FROM region WHERE reg_name='Mediterranean Coast'));

-- =====================================================================
--  PLANT_COMPOUND — extractions, with method in PK (BR-6)
-- =====================================================================
INSERT INTO plant_compound (plt_id, cmp_id, ext_id, pc_yield_amount, pc_yield_unit, pc_extraction_date) VALUES
    -- Argan triterpenoid: same plant, two methods (BR-6 demonstration)
    ((SELECT plt_id FROM plant WHERE plt_scientific_name='Argania spinosa'),
     (SELECT cmp_id FROM compound WHERE cmp_chemical_name='Argan triterpenoid'),
     (SELECT ext_id FROM extraction_method WHERE ext_name='Supercritical CO2'),
     12.5, 'mg/g', '2026-03-15'),
    ((SELECT plt_id FROM plant WHERE plt_scientific_name='Argania spinosa'),
     (SELECT cmp_id FROM compound WHERE cmp_chemical_name='Argan triterpenoid'),
     (SELECT ext_id FROM extraction_method WHERE ext_name='Soxhlet'),
     15.2, 'mg/g', '2026-03-22'),

    -- Carvacrol: from oregano AND from thyme (M:N demonstration)
    ((SELECT plt_id FROM plant WHERE plt_scientific_name='Origanum compactum'),
     (SELECT cmp_id FROM compound WHERE cmp_chemical_name='Carvacrol'),
     (SELECT ext_id FROM extraction_method WHERE ext_name='Steam Distillation'),
     34.0, 'mg/g', '2026-03-28'),
    ((SELECT plt_id FROM plant WHERE plt_scientific_name='Thymus vulgaris'),
     (SELECT cmp_id FROM compound WHERE cmp_chemical_name='Carvacrol'),
     (SELECT ext_id FROM extraction_method WHERE ext_name='Steam Distillation'),
     18.0, 'mg/g', '2026-04-02'),

    -- Thymol from thyme
    ((SELECT plt_id FROM plant WHERE plt_scientific_name='Thymus vulgaris'),
     (SELECT cmp_id FROM compound WHERE cmp_chemical_name='Thymol'),
     (SELECT ext_id FROM extraction_method WHERE ext_name='Steam Distillation'),
     42.0, 'mg/g', '2026-04-02'),

    -- Linalool from lavender
    ((SELECT plt_id FROM plant WHERE plt_scientific_name='Lavandula stoechas'),
     (SELECT cmp_id FROM compound WHERE cmp_chemical_name='Linalool'),
     (SELECT ext_id FROM extraction_method WHERE ext_name='Steam Distillation'),
     280.0, 'mg/g', '2026-04-05'),

    -- Catechin from olive
    ((SELECT plt_id FROM plant WHERE plt_scientific_name='Olea europaea'),
     (SELECT cmp_id FROM compound WHERE cmp_chemical_name='Catechin'),
     (SELECT ext_id FROM extraction_method WHERE ext_name='Hydroalcoholic'),
     5.8, 'mg/g', '2026-04-08'),

    -- Caffeic acid from mastic
    ((SELECT plt_id FROM plant WHERE plt_scientific_name='Pistacia lentiscus'),
     (SELECT cmp_id FROM compound WHERE cmp_chemical_name='Caffeic acid'),
     (SELECT ext_id FROM extraction_method WHERE ext_name='Maceration'),
     2.1, 'mg/g', '2026-04-10'),

    -- Oleuropein: from olive, two methods (BR-6 again)
    ((SELECT plt_id FROM plant WHERE plt_scientific_name='Olea europaea'),
     (SELECT cmp_id FROM compound WHERE cmp_chemical_name='Oleuropein'),
     (SELECT ext_id FROM extraction_method WHERE ext_name='Maceration'),
     45.0, 'mg/g', '2026-04-12'),
    ((SELECT plt_id FROM plant WHERE plt_scientific_name='Olea europaea'),
     (SELECT cmp_id FROM compound WHERE cmp_chemical_name='Oleuropein'),
     (SELECT ext_id FROM extraction_method WHERE ext_name='Hydroalcoholic'),
     52.3, 'mg/g', '2026-04-15'),

    -- Quercetin from oregano
    ((SELECT plt_id FROM plant WHERE plt_scientific_name='Origanum compactum'),
     (SELECT cmp_id FROM compound WHERE cmp_chemical_name='Quercetin'),
     (SELECT ext_id FROM extraction_method WHERE ext_name='Ultrasonic-Assisted'),
     1.2, 'mg/g', '2026-04-18'),

    -- Thymoquinone from black cumin
    ((SELECT plt_id FROM plant WHERE plt_scientific_name='Nigella sativa'),
     (SELECT cmp_id FROM compound WHERE cmp_chemical_name='Thymoquinone'),
     (SELECT ext_id FROM extraction_method WHERE ext_name='Soxhlet'),
     14.0, 'mg/g', '2026-04-20'),

    -- Cedrol from Atlas cedar
    ((SELECT plt_id FROM plant WHERE plt_scientific_name='Cedrus atlantica'),
     (SELECT cmp_id FROM compound WHERE cmp_chemical_name='Cedrol'),
     (SELECT ext_id FROM extraction_method WHERE ext_name='Steam Distillation'),
     85.0, 'mg/g', '2026-04-22'),

    -- Rosmarinic acid from rosemary
    ((SELECT plt_id FROM plant WHERE plt_scientific_name='Rosmarinus officinalis'),
     (SELECT cmp_id FROM compound WHERE cmp_chemical_name='Rosmarinic acid'),
     (SELECT ext_id FROM extraction_method WHERE ext_name='Maceration'),
     12.0, 'mg/g', '2026-04-25'),

    -- Resveratrol from mastic
    ((SELECT plt_id FROM plant WHERE plt_scientific_name='Pistacia lentiscus'),
     (SELECT cmp_id FROM compound WHERE cmp_chemical_name='Resveratrol'),
     (SELECT ext_id FROM extraction_method WHERE ext_name='Soxhlet'),
     0.5, 'mg/g', '2026-04-28');

-- =====================================================================
--  PROTEIN_DISEASE — disease associations (M:N)
-- =====================================================================
INSERT INTO protein_disease (prt_id, dis_id) VALUES
    -- AChE: Alzheimer's
    ((SELECT prt_id FROM protein WHERE prt_pdb_code='1B41'),
     (SELECT dis_id FROM disease WHERE dis_name='Alzheimer''s Disease')),
    -- Tau: Alzheimer's, FTD, CTE  (proves M:N — one protein, three diseases)
    ((SELECT prt_id FROM protein WHERE prt_pdb_code='1J42'),
     (SELECT dis_id FROM disease WHERE dis_name='Alzheimer''s Disease')),
    ((SELECT prt_id FROM protein WHERE prt_pdb_code='1J42'),
     (SELECT dis_id FROM disease WHERE dis_name='Frontotemporal Dementia')),
    ((SELECT prt_id FROM protein WHERE prt_pdb_code='1J42'),
     (SELECT dis_id FROM disease WHERE dis_name='Chronic Traumatic Encephalopathy')),
    -- α-synuclein: Parkinson's
    ((SELECT prt_id FROM protein WHERE prt_pdb_code='1XQ8'),
     (SELECT dis_id FROM disease WHERE dis_name='Parkinson''s Disease')),
    -- Aβ: Alzheimer's
    ((SELECT prt_id FROM protein WHERE prt_pdb_code='1IYT'),
     (SELECT dis_id FROM disease WHERE dis_name='Alzheimer''s Disease')),
    -- SOD1: ALS
    ((SELECT prt_id FROM protein WHERE prt_pdb_code='1HL5'),
     (SELECT dis_id FROM disease WHERE dis_name='Amyotrophic Lateral Sclerosis'));

-- =====================================================================
--  DOCKING_SIMULATION — ~30 entries against the 5 proteins.
--  All assigned to the FIRST registered researcher (whoever signed up first).
-- =====================================================================
DO $$
DECLARE
    v_res_id      INT := (SELECT MIN(res_id) FROM researcher);
    v_vina_125    INT := (SELECT sw_id FROM software_tool WHERE sw_name='AutoDock Vina' AND sw_version='1.2.5');
    v_vina_112    INT := (SELECT sw_id FROM software_tool WHERE sw_name='AutoDock Vina' AND sw_version='1.1.2');
    v_autodock4   INT := (SELECT sw_id FROM software_tool WHERE sw_name='AutoDock4');
    v_smina       INT := (SELECT sw_id FROM software_tool WHERE sw_name='SMINA');
    v_ache        INT := (SELECT prt_id FROM protein WHERE prt_pdb_code='1B41');
    v_tau         INT := (SELECT prt_id FROM protein WHERE prt_pdb_code='1J42');
    v_asyn        INT := (SELECT prt_id FROM protein WHERE prt_pdb_code='1XQ8');
    v_abeta       INT := (SELECT prt_id FROM protein WHERE prt_pdb_code='1IYT');
    v_sod1        INT := (SELECT prt_id FROM protein WHERE prt_pdb_code='1HL5');
    -- compound IDs
    v_argan       INT := (SELECT cmp_id FROM compound WHERE cmp_chemical_name='Argan triterpenoid');
    v_carvacrol   INT := (SELECT cmp_id FROM compound WHERE cmp_chemical_name='Carvacrol');
    v_thymol      INT := (SELECT cmp_id FROM compound WHERE cmp_chemical_name='Thymol');
    v_linalool    INT := (SELECT cmp_id FROM compound WHERE cmp_chemical_name='Linalool');
    v_catechin    INT := (SELECT cmp_id FROM compound WHERE cmp_chemical_name='Catechin');
    v_caffeic     INT := (SELECT cmp_id FROM compound WHERE cmp_chemical_name='Caffeic acid');
    v_oleuropein  INT := (SELECT cmp_id FROM compound WHERE cmp_chemical_name='Oleuropein');
    v_quercetin   INT := (SELECT cmp_id FROM compound WHERE cmp_chemical_name='Quercetin');
    v_thymoq      INT := (SELECT cmp_id FROM compound WHERE cmp_chemical_name='Thymoquinone');
    v_cedrol      INT := (SELECT cmp_id FROM compound WHERE cmp_chemical_name='Cedrol');
    v_rosmarinic  INT := (SELECT cmp_id FROM compound WHERE cmp_chemical_name='Rosmarinic acid');
    v_resveratrol INT := (SELECT cmp_id FROM compound WHERE cmp_chemical_name='Resveratrol');
BEGIN
    IF v_res_id IS NULL THEN
        RAISE EXCEPTION 'No registered researcher found. Sign up through the app first.';
    END IF;

    -- ---- vs ACETYLCHOLINESTERASE (1B41) — Alzheimer's ----
    INSERT INTO docking_simulation
        (sim_res_id, sim_cmp_id, sim_prt_id, sim_sw_id,
         sim_docking_score_kcal_mol, sim_datetime, sim_notes) VALUES
    (v_res_id, v_oleuropein,  v_ache, v_vina_125,  -9.18, '2026-04-15 09:32', 'Strong fit in active-site gorge.'),
    (v_res_id, v_argan,       v_ache, v_vina_125,  -8.50, '2026-04-15 10:23', 'Hydrophobic contact with PAS.'),
    (v_res_id, v_rosmarinic,  v_ache, v_vina_112,  -8.12, '2026-04-16 11:05', 'Two H-bonds with catalytic triad.'),
    (v_res_id, v_quercetin,   v_ache, v_vina_125,  -7.42, '2026-04-16 14:50', 'Mid-affinity; flexible scaffold.'),
    (v_res_id, v_catechin,    v_ache, v_smina,     -7.05, '2026-04-17 09:10', NULL),
    (v_res_id, v_thymol,      v_ache, v_vina_112,  -6.80, '2026-04-17 10:02', 'Small ligand, weak fit.'),
    (v_res_id, v_carvacrol,   v_ache, v_vina_112,  -6.23, '2026-04-17 10:30', 'Borderline.'),
    (v_res_id, v_linalool,    v_ache, v_autodock4, -3.85, '2026-04-18 08:45', 'Too flexible, no consistent pose.'),

    -- ---- vs TAU (1J42) — Alzheimer's, FTD, CTE ----
    (v_res_id, v_resveratrol, v_tau,  v_vina_125,  -7.50, '2026-04-19 11:18', 'Stilbene scaffold fits PHF6 region.'),
    (v_res_id, v_caffeic,     v_tau,  v_vina_125,  -7.20, '2026-04-19 13:42', NULL),
    (v_res_id, v_quercetin,   v_tau,  v_vina_125,  -6.90, '2026-04-19 15:00', 'Multiple H-bond donors.'),
    (v_res_id, v_rosmarinic,  v_tau,  v_smina,     -6.45, '2026-04-20 09:30', NULL),
    (v_res_id, v_thymol,      v_tau,  v_vina_112,  -4.20, '2026-04-20 10:15', 'Weak; too small.'),

    -- ---- vs ALPHA-SYNUCLEIN (1XQ8) — Parkinson's ----
    (v_res_id, v_resveratrol, v_asyn, v_vina_125,  -8.20, '2026-04-21 09:00', 'Inhibits aggregation in vitro.'),
    (v_res_id, v_quercetin,   v_asyn, v_vina_125,  -8.05, '2026-04-21 10:12', 'Strong interaction at NAC region.'),
    (v_res_id, v_rosmarinic,  v_asyn, v_vina_125,  -7.80, '2026-04-21 11:33', NULL),
    (v_res_id, v_caffeic,     v_asyn, v_vina_112,  -7.10, '2026-04-22 08:50', NULL),
    (v_res_id, v_oleuropein,  v_asyn, v_smina,     -6.85, '2026-04-22 14:20', 'Bulky, partial fit.'),

    -- ---- vs AMYLOID-BETA (1IYT) — Alzheimer's ----
    (v_res_id, v_catechin,    v_abeta, v_vina_125,  -8.10, '2026-04-23 09:45', 'Flavanol scaffold known Aβ inhibitor.'),
    (v_res_id, v_resveratrol, v_abeta, v_vina_125,  -7.92, '2026-04-23 11:00', NULL),
    (v_res_id, v_quercetin,   v_abeta, v_vina_125,  -7.65, '2026-04-23 13:15', NULL),
    (v_res_id, v_oleuropein,  v_abeta, v_vina_112,  -7.30, '2026-04-24 09:08', 'Stable but bulky.'),
    (v_res_id, v_thymoq,      v_abeta, v_smina,     -6.40, '2026-04-24 10:55', NULL),
    (v_res_id, v_cedrol,      v_abeta, v_autodock4, -5.10, '2026-04-25 08:30', 'Sesquiterpene; modest binding.'),

    -- ---- vs SOD1 (1HL5) — ALS ----
    (v_res_id, v_caffeic,     v_sod1, v_vina_125,  -7.05, '2026-04-26 09:20', 'Polyphenol scaffold.'),
    (v_res_id, v_resveratrol, v_sod1, v_vina_125,  -6.55, '2026-04-26 11:00', NULL),
    (v_res_id, v_rosmarinic,  v_sod1, v_smina,     -6.20, '2026-04-26 13:45', NULL),
    (v_res_id, v_quercetin,   v_sod1, v_vina_112,  -5.90, '2026-04-27 09:00', NULL),
    (v_res_id, v_argan,       v_sod1, v_autodock4, -3.50, '2026-04-27 10:20', 'Triterpenoid; off-target.');
END $$;

-- =====================================================================
--  Verification snapshot
-- =====================================================================
SELECT 'plant'              AS table_name, COUNT(*) AS rows FROM plant
UNION ALL SELECT 'compound',           COUNT(*) FROM compound
UNION ALL SELECT 'protein',            COUNT(*) FROM protein
UNION ALL SELECT 'plant_region',       COUNT(*) FROM plant_region
UNION ALL SELECT 'plant_compound',     COUNT(*) FROM plant_compound
UNION ALL SELECT 'protein_disease',    COUNT(*) FROM protein_disease
UNION ALL SELECT 'docking_simulation', COUNT(*) FROM docking_simulation;
