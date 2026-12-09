-- Data quality issues of the bronze layer, with the number of affected rows (used in the report).
-- Usage, from the project root: duckdb -init init.sql -c ".read src/sql/quality_report.sql"

CREATE OR REPLACE TEMP MACRO bronze(t) AS
    getvariable('bucket') || '/bronze/' || t || '.csv';

CREATE OR REPLACE TEMP TABLE caract AS
    FROM read_csv(bronze('caract'), delim = ';', header = true, all_varchar = true);
CREATE OR REPLACE TEMP TABLE lieux AS
    FROM read_csv(bronze('lieux'), delim = ';', header = true, all_varchar = true);
CREATE OR REPLACE TEMP TABLE vehicules AS
    FROM read_csv(bronze('vehicules'), delim = ';', header = true, all_varchar = true);
CREATE OR REPLACE TEMP TABLE usagers AS
    FROM read_csv(bronze('usagers'), delim = ';', header = true, all_varchar = true);

SELECT 'caract' AS table_name, 'lat/long with a decimal comma' AS issue,
    count(*) FILTER (WHERE lat LIKE '%,%' OR long LIKE '%,%') AS rows_affected, count(*) AS total_rows
FROM caract
UNION ALL
SELECT 'lieux', 'several rows for the same accident (Num_Acc duplicated)',
    count(*) - count(DISTINCT "Num_Acc"), count(*) FROM lieux
UNION ALL
SELECT 'lieux', 'speed limit vma missing (-1) or out of [5, 130]',
    count(*) FILTER (WHERE NOT coalesce(try_cast(trim(vma) AS int) BETWEEN 5 AND 130, false)), count(*) FROM lieux
UNION ALL
SELECT 'lieux', 'lartpc empty', count(*) FILTER (WHERE trim(coalesce(lartpc, '')) = ''), count(*) FROM lieux
UNION ALL
SELECT 'lieux', 'v2 = N/A', count(*) FILTER (WHERE trim(v2) = 'N/A'), count(*) FROM lieux
UNION ALL
SELECT 'vehicules', 'occutc empty', count(*) FILTER (WHERE trim(coalesce(occutc, '')) = ''), count(*) FROM vehicules
UNION ALL
SELECT 'vehicules', 'id_vehicule with non-breaking spaces (U+00A0)',
    count(*) FILTER (WHERE contains(id_vehicule, chr(160))), count(*) FROM vehicules
UNION ALL
SELECT 'usagers', 'id_usager with non-breaking spaces (U+00A0)',
    count(*) FILTER (WHERE contains(id_usager, chr(160))), count(*) FROM usagers
UNION ALL
SELECT 'usagers', 'value " -1" (leading space) in secu3',
    count(*) FILTER (WHERE secu3 = ' -1'), count(*) FROM usagers
UNION ALL
SELECT 'usagers', 'an_nais missing',
    count(*) FILTER (WHERE try_cast(trim(an_nais) AS int) IS NULL), count(*) FROM usagers
UNION ALL
SELECT 'usagers', 'grav missing (-1)',
    count(*) FILTER (WHERE trim(grav) = '-1'), count(*) FROM usagers;
