"""Independent verification of the gold result with Spark (a different engine from DuckDB/dbt).

Recomputes, from the raw bronze CSV files (not from the silver layer), the number of accidents, of serious accidents
and of people killed per department and zone, then compares with s3://<bucket>/gold/gravite_dep_zone.parquet.
Exit code 1 if a value differs.

Usage on Onyxia (vscode-pyspark service), from the project root:
    export LAB_BUCKET_NAME="$KUBERNETES_NAMESPACE"
    spark-submit src/spark/verify_gold.py
"""
import os
import sys
import time

from pyspark.sql import SparkSession
from pyspark.sql import functions as F

BUCKET = os.environ.get("LAB_BUCKET_NAME") or os.environ["KUBERNETES_NAMESPACE"]
BRONZE = os.environ.get("BRONZE_URI", f"s3a://{BUCKET}/bronze")
GOLD = os.environ.get("GOLD_URI", f"s3a://{BUCKET}/gold")

builder = SparkSession.builder.appName("verify-gold-accidents").master("local[*]")
if "AWS_S3_ENDPOINT" in os.environ:  # S3 configuration of the PySpark lab (module 07)
    builder = (
        builder
        .config("spark.hadoop.fs.s3a.endpoint", f"https://{os.environ['AWS_S3_ENDPOINT']}")
        .config("spark.hadoop.fs.s3a.access.key", os.environ["AWS_ACCESS_KEY_ID"])
        .config("spark.hadoop.fs.s3a.secret.key", os.environ["AWS_SECRET_ACCESS_KEY"])
        .config("spark.hadoop.fs.s3a.session.token", os.environ.get("AWS_SESSION_TOKEN", ""))
        .config(
            "spark.hadoop.fs.s3a.aws.credentials.provider",
            "org.apache.hadoop.fs.s3a.TemporaryAWSCredentialsProvider",
        )
        .config("spark.hadoop.fs.s3a.path.style.access", "true")
        .config("spark.hadoop.fs.s3a.impl", "org.apache.hadoop.fs.s3a.S3AFileSystem")
    )
spark = builder.getOrCreate()
spark.sparkContext.setLogLevel("ERROR")

start = time.perf_counter()


def read_bronze(table):
    return spark.read.csv(f"{BRONZE}/{table}.csv", sep=";", header=True, inferSchema=False)


def code(col):
    """Trim the BAAC code (" -1" has a leading space) and cast it to an integer."""
    return F.trim(F.col(col)).cast("int")


caract = (
    read_bronze("caract")
    .select(
        F.trim("Num_Acc").alias("num_acc"),
        F.trim("dep").alias("dep"),
        F.when(code("agg") == 1, "hors_agglomeration").when(code("agg") == 2, "agglomeration").alias("zone"),
    )
    .dropDuplicates(["num_acc"])
    .where(F.col("zone").isNotNull())
)

victims = (
    read_bronze("usagers")
    .select(
        F.regexp_replace("id_usager", "[\\s\\u00A0]", "").alias("id_usager"),
        F.trim("Num_Acc").alias("num_acc"),
        code("grav").alias("grav"),
    )
    .dropDuplicates(["id_usager"])
    .groupBy("num_acc")
    .agg(
        F.sum(F.when(F.col("grav") == 2, 1).otherwise(0)).alias("tues"),
        F.sum(F.when(F.col("grav").isin(2, 3), 1).otherwise(0)).alias("graves"),
    )
)

spark_result = (
    caract.join(victims, "num_acc", "left")
    .groupBy("dep", "zone")
    .agg(
        F.count("*").alias("spark_nb_accidents"),
        F.sum(F.when(F.col("graves") > 0, 1).otherwise(0)).alias("spark_nb_accidents_graves"),
        F.sum(F.coalesce(F.col("tues"), F.lit(0))).alias("spark_nb_tues"),
    )
)

gold = (
    spark.read.parquet(f"{GOLD}/gravite_dep_zone.parquet")
    .where((F.col("dep") != "ALL") & (F.col("zone") != "ALL"))
    .select("dep", "zone", "nb_accidents", "nb_accidents_graves", "nb_tues")
)

comparison = gold.join(spark_result, ["dep", "zone"], "full_outer").orderBy("dep", "zone")
comparison.show(truncate=False)

mismatches = comparison.where(
    ~F.col("nb_accidents").eqNullSafe(F.col("spark_nb_accidents"))
    | ~F.col("nb_accidents_graves").eqNullSafe(F.col("spark_nb_accidents_graves"))
    | ~F.col("nb_tues").eqNullSafe(F.col("spark_nb_tues"))
).count()

print(f"Spark recomputation time: {time.perf_counter() - start:.2f} s")
if mismatches:
    print(f"VERIFICATION FAILED: {mismatches} row(s) differ between dbt/DuckDB and Spark")
    sys.exit(1)
print(f"VERIFICATION OK: {comparison.count()} rows identical between dbt/DuckDB (gold) and Spark (from bronze)")
spark.stop()
