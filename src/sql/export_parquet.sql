-- Export the silver and gold layers built by dbt to S3 in Parquet.
-- Usage, from src/dbt/accidents (init.sql defines the bucket variable, see README):
--   duckdb accidents.duckdb -init ../../../init.sql -c ".read ../../sql/export_parquet.sql"
COPY main_silver.stg_caract    TO (getvariable('bucket') || '/silver/caract.parquet')    (FORMAT parquet);
COPY main_silver.stg_lieux     TO (getvariable('bucket') || '/silver/lieux.parquet')     (FORMAT parquet);
COPY main_silver.stg_vehicules TO (getvariable('bucket') || '/silver/vehicules.parquet') (FORMAT parquet);
COPY main_silver.stg_usagers   TO (getvariable('bucket') || '/silver/usagers.parquet')   (FORMAT parquet);

-- One row per accident, Hive partitioned by department
COPY main_gold.gold_accidents
TO (getvariable('bucket') || '/gold/accidents') (FORMAT parquet, PARTITION_BY (dep), OVERWRITE_OR_IGNORE);

-- Final dataset answering the research question
COPY main_gold.gold_gravite_dep_zone TO (getvariable('bucket') || '/gold/gravite_dep_zone.parquet') (FORMAT parquet);

SELECT file FROM glob(getvariable('bucket') || '/silver/*');
SELECT file FROM glob(getvariable('bucket') || '/gold/**');
