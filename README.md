# Big Data Project: severity of road accidents by zone

## Authors
- PICHERET, Mathys
- YON, Adrien

## Prerequisites
- Onyxia `vscode-pyspark` service (S3 access, `duckdb` and `spark-submit` included, Kubernetes role to create Jobs)
- `uv` (Python dependencies `dbt-duckdb` and `duckdb` in `pyproject.toml`)

## Dataset
- Name: BAAC, road accidents with injuries 2024 (4 tables: `caract`, `lieux`, `vehicules`, `usagers`), departments 34, 64, 81, 92, 95
- URL: https://www.data.gouv.fr/datasets/bases-de-donnees-annuelles-des-accidents-corporels-de-la-circulation-routiere-annees-de-2005-a-2025
- License: Licence Ouverte / Open Licence (Etalab)
- Download date: 2026-11-27
- Size: 3.3 MB raw (5,345 accidents, 11,936 road users). The full year (34 MB) is filtered by `src/prepare_subset.py`.

## Problem statement
Are road accidents outside built-up areas more serious than inside, and does it hold in every department?
We measure, per department and zone, the share of accidents with at least one person killed or hospitalised and the
number of deaths per 100 accidents.

## S3 paths (bucket `s3://user-<namespace>`)
- Raw: `bronze/{caract,lieux,vehicules,usagers}.csv`
- Processed: `silver/*.parquet`, `gold/accidents/dep=*/` (partitioned), `gold/gravite_dep_zone.parquet` (final result)

## Reproduction
```bash
# 0. Environment (S3 lab): clone, dependencies, variables, DuckDB init file
git clone https://github.com/MATHYSECE/bigdata_project && cd bigdata_project && uv sync
export LAB_BUCKET_NAME="$KUBERNETES_NAMESPACE"
export S3_ENDPOINT_URL="${AWS_ENDPOINT_URL:-https://$AWS_S3_ENDPOINT}"   # Onyxia exposes S3 settings as AWS_* env vars (no aws profile)
printf "SET VARIABLE bucket = 's3://%s';\nSET TimeZone = 'UTC';\n" "$LAB_BUCKET_NAME" > init.sql

# 1. Ingestion into bronze with a Kubernetes Job (download + filter + upload)
kubectl create configmap ingest-script --from-file=src/prepare_subset.py
kubectl create configmap s3-config --from-literal=AWS_ENDPOINT_URL="$S3_ENDPOINT_URL" \
  --from-literal=AWS_DEFAULT_REGION="$AWS_DEFAULT_REGION" --from-literal=LAB_BUCKET_NAME="$LAB_BUCKET_NAME"
env | grep -E '^AWS_(ACCESS_KEY_ID|SECRET_ACCESS_KEY|SESSION_TOKEN)=' > s3.env
kubectl create secret generic s3-credentials --from-env-file=s3.env && rm s3.env
#    (the namespace quota requires limits.cpu on every container: already set in the manifest)
kubectl apply -f k8s/job-ingest-bronze.yaml
kubectl wait --for=condition=complete job/ingest-bronze --timeout=300s && kubectl logs job/ingest-bronze -c upload
#    Without Kubernetes: uv run python src/prepare_subset.py data/raw, then aws s3 cp each file to bronze/<table>.csv

# 2. Data quality report on bronze
duckdb -init init.sql -c ".read src/sql/quality_report.sql"

# 3. Bronze -> silver -> gold with dbt (models + tests), then export to S3 in Parquet
cd src/dbt/accidents && uv run dbt build
duckdb accidents.duckdb -init ../../../init.sql -c ".read ../../sql/export_parquet.sql" && cd ../../..

# 4. Independent verification with Spark (recomputed from bronze, compared with gold)
spark-submit src/spark/verify_gold.py

# 5. Measurements CSV vs Parquet
bash src/sql/benchmark.sh
```
Restart: every step is idempotent and can be run again (the Job is recreated with `kubectl delete job ingest-bronze`,
dbt rebuilds its tables, the export overwrites the Parquet files). If S3 returns `ExpiredToken` or `InvalidAccessKeyId`,
restart the service or regenerate the DuckDB secret (DuckDB lab) and the `s3-credentials` Secret.
Cleanup: `kubectl delete -f k8s/job-ingest-bronze.yaml; kubectl delete configmap ingest-script s3-config; kubectl delete secret s3-credentials`.
