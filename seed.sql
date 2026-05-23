-- =====================================================================
--  Atlas — Seed data for the 5 lookup tables
--  Run AFTER schema.sql, while connected to the "atlas" database.
-- =====================================================================

-- ---- ROLE ------------------------------------------------------------
INSERT INTO role (rol_label, rol_description) VALUES
    ('Faculty',                'Full-time SSE faculty member'),
    ('Graduate Student',       'Master''s or PhD student affiliated with SSE'),
    ('Undergraduate Researcher','Undergraduate involved in computational biology research'),
    ('Lab Administrator',      'Manages lab access, equipment, and research data');

-- ---- REGION  (Moroccan biogeographic regions) ------------------------
INSERT INTO region (reg_name, reg_country) VALUES
    ('Middle Atlas',     'Morocco'),
    ('High Atlas',       'Morocco'),
    ('Anti-Atlas',       'Morocco'),
    ('Rif',              'Morocco'),
    ('Souss-Massa',      'Morocco'),
    ('Saharan Region',   'Morocco'),
    ('Mediterranean Coast','Morocco'),
    ('Atlantic Coast',   'Morocco');

-- ---- DISEASE  (focus: neurodegenerative + a few comparators) ---------
INSERT INTO disease (dis_name, dis_category) VALUES
    ('Alzheimer''s Disease',          'Neurodegenerative'),
    ('Parkinson''s Disease',          'Neurodegenerative'),
    ('Huntington''s Disease',         'Neurodegenerative'),
    ('Amyotrophic Lateral Sclerosis', 'Neurodegenerative'),
    ('Frontotemporal Dementia',       'Neurodegenerative'),
    ('Chronic Traumatic Encephalopathy','Neurodegenerative'),
    ('Type 2 Diabetes',               'Metabolic'),
    ('Multiple Sclerosis',            'Autoimmune');

-- ---- EXTRACTION_METHOD ----------------------------------------------
INSERT INTO extraction_method (ext_name, ext_typical_solvent, ext_description) VALUES
    ('Soxhlet',           'Ethanol',
        'Continuous-reflux extraction; high yield for thermostable compounds.'),
    ('Maceration',        'Methanol',
        'Cold-soak extraction at room temperature; gentle, preserves sensitive compounds.'),
    ('Ultrasonic-Assisted','Ethanol-Water 70:30',
        'Ultrasound-assisted extraction; faster than maceration, scalable.'),
    ('Supercritical CO2', 'CO2',
        'Solvent-free; ideal for lipophilic and volatile compounds.'),
    ('Steam Distillation','Water',
        'For essential oils and volatile aromatics.'),
    ('Hydroalcoholic',    'Ethanol-Water 50:50',
        'Balanced polarity for extracting both polar and apolar compounds.');

-- ---- SOFTWARE_TOOL  (docking software + versions) -------------------
INSERT INTO software_tool (sw_name, sw_version, sw_vendor) VALUES
    ('AutoDock Vina', '1.2.5', 'Scripps Research / CCSB'),
    ('AutoDock Vina', '1.1.2', 'Scripps Research / CCSB'),
    ('AutoDock4',     '4.2.6', 'Scripps Research / CCSB'),
    ('SMINA',         '2020.12.10', 'CSB Lab'),
    ('GNINA',         '1.0',  'CSB Lab'),
    ('DiffDock',      '1.1',  'MIT CSAIL');

-- ---- Verification ----------------------------------------------------
SELECT 'role'              AS table_name, COUNT(*) AS rows FROM role
UNION ALL SELECT 'region',              COUNT(*) FROM region
UNION ALL SELECT 'disease',             COUNT(*) FROM disease
UNION ALL SELECT 'extraction_method',   COUNT(*) FROM extraction_method
UNION ALL SELECT 'software_tool',       COUNT(*) FROM software_tool;
