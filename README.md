# Projet Big Data : gravité des accidents de la route selon la zone

## Auteurs
- PICHERET, Mathys
- YON, Adrien

## Prérequis
- Service Onyxia `vscode-pyspark` (accès S3, `duckdb` et `spark-submit` inclus, rôle Kubernetes pour créer des Jobs)
- `uv` (dépendances Python `dbt-duckdb` et `duckdb` dans `pyproject.toml`)

## Jeu de données
- Nom : BAAC, accidents corporels de la circulation routière 2024 (4 tables : `caract`, `lieux`, `vehicules`, `usagers`), départements 34, 64, 81, 92, 95
- URL: https://www.data.gouv.fr/datasets/bases-de-donnees-annuelles-des-accidents-corporels-de-la-circulation-routiere-annees-de-2005-a-2025
- Licence : Licence Ouverte / Open Licence (Etalab)
- Date de téléchargement : 27/11/2026
- Taille : 3,3 Mo bruts (5 345 accidents, 11 936 usagers). L'année complète (34 Mo) est filtrée par `src/prepare_subset.py`.

## Problématique
Les accidents hors agglomération sont-ils plus graves qu'en agglomération, et est-ce vrai dans chaque département ?
Nous mesurons, par département et par zone, la part d'accidents avec au moins une personne tuée ou hospitalisée et le
nombre de tués pour 100 accidents.

## Chemins S3 (bucket `s3://user-<namespace>`)
- Brut : `bronze/{caract,lieux,vehicules,usagers}.csv`
- Transformé : `silver/*.parquet`, `gold/accidents/dep=*/` (partitionné), `gold/gravite_dep_zone.parquet` (résultat final)

## Reproduction
```bash
# 0. Environnement (lab S3) : clone, dépendances, variables, fichier d'init DuckDB
git clone https://github.com/MATHYSECE/bigdata_project && cd bigdata_project && uv sync
export LAB_BUCKET_NAME="$KUBERNETES_NAMESPACE"
export S3_ENDPOINT_URL="${AWS_ENDPOINT_URL:-https://$AWS_S3_ENDPOINT}"   # Onyxia expose les réglages S3 en variables AWS_* (pas de profil aws)
printf "SET VARIABLE bucket = 's3://%s';\nSET TimeZone = 'UTC';\n" "$LAB_BUCKET_NAME" > init.sql

# 1. Ingestion dans bronze avec un Job Kubernetes (téléchargement + filtre + envoi)
kubectl create configmap ingest-script --from-file=src/prepare_subset.py
kubectl create configmap s3-config --from-literal=AWS_ENDPOINT_URL="$S3_ENDPOINT_URL" \
  --from-literal=AWS_DEFAULT_REGION="$AWS_DEFAULT_REGION" --from-literal=LAB_BUCKET_NAME="$LAB_BUCKET_NAME"
env | grep -E '^AWS_(ACCESS_KEY_ID|SECRET_ACCESS_KEY|SESSION_TOKEN)=' > s3.env
kubectl create secret generic s3-credentials --from-env-file=s3.env && rm s3.env
#    (le quota du namespace exige limits.cpu sur chaque conteneur : déjà défini dans le manifeste)
kubectl apply -f k8s/job-ingest-bronze.yaml
kubectl wait --for=condition=complete job/ingest-bronze --timeout=300s && kubectl logs job/ingest-bronze -c upload
#    Sans Kubernetes : uv run python src/prepare_subset.py data/raw, puis aws s3 cp de chaque fichier vers bronze/<table>.csv

# 2. Rapport de qualité des données sur bronze
duckdb -init init.sql -c ".read src/sql/quality_report.sql"

# 3. Bronze -> silver -> gold avec dbt (modèles + tests), puis export Parquet vers S3
cd src/dbt/accidents && uv run dbt build
duckdb accidents.duckdb -init ../../../init.sql -c ".read ../../sql/export_parquet.sql" && cd ../../..

# 4. Vérification indépendante avec Spark (recalcul depuis bronze, comparé au gold)
spark-submit src/spark/verify_gold.py

# 5. Mesures CSV vs Parquet
bash src/sql/benchmark.sh
```
Relance : chaque étape est idempotente et peut être relancée (le Job se recrée avec `kubectl delete job ingest-bronze`,
dbt reconstruit ses tables, l'export écrase les fichiers Parquet). Si S3 renvoie `ExpiredToken` ou `InvalidAccessKeyId`,
redémarrer le service ou régénérer le secret DuckDB (lab DuckDB) et le Secret `s3-credentials`.
Nettoyage : `kubectl delete -f k8s/job-ingest-bronze.yaml; kubectl delete configmap ingest-script s3-config; kubectl delete secret s3-credentials`.
