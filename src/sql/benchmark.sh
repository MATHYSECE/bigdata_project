#!/usr/bin/env bash
# CSV (bronze) vs Parquet (silver/gold) on S3, method of the DuckDB lab (module 04):
# each query runs in a new DuckDB process, cache disabled, EXPLAIN ANALYZE gives the data read and the time.
# Usage, from the project root, after the export: bash src/sql/benchmark.sh
set -euo pipefail

for query in \
    "FROM read_csv(getvariable('bucket') || '/bronze/usagers.csv', delim=';', header=true) SELECT grav, count(*) GROUP BY grav" \
    "FROM read_parquet(getvariable('bucket') || '/silver/usagers.parquet') SELECT gravite, count(*) GROUP BY gravite" \
    "FROM read_parquet(getvariable('bucket') || '/gold/accidents/*/*.parquet', hive_partitioning=true) SELECT count(*) WHERE dep = '81'"
do
    echo "$query"
    duckdb -init init.sql -c "SET enable_external_file_cache = false; EXPLAIN ANALYZE $query" 2>/dev/null \
        | grep -E 'in:|#GET|Total Time' || true
done

echo
echo "Object sizes:"
aws s3 --profile 'default' ls "s3://$LAB_BUCKET_NAME/" --recursive --human-readable
