"""Download BAAC 2024 (4 tables) from data.gouv.fr and keep only departments 34, 64, 81, 92, 95.

Keeps the 4 tables consistent via Num_Acc. Output: data/raw/{caract,lieux,vehicules,usagers}_2024_34_64_81_92_95.csv
Usage: python src/prepare_subset.py [outdir]
"""
import csv, os, sys, urllib.request

BASE = ("https://static.data.gouv.fr/resources/bases-de-donnees-annuelles-des-accidents-"
        "corporels-de-la-circulation-routiere-annees-de-2005-a-2024")
FILES = {
    "caract": f"{BASE}/20251021-115900/caract-2024.csv",
    "lieux": f"{BASE}/20251021-115812/lieux-2024.csv",
    "vehicules": f"{BASE}/20251107-100240/vehicules-2024.csv",
    "usagers": f"{BASE}/20251021-115506/usagers-2024.csv",
}
DEPS = {"34", "64", "81", "92", "95"}


def read(path):
    with open(path, encoding="utf-8-sig", newline="") as f:
        r = csv.reader(f, delimiter=";")
        header = next(r)
        yield header
        for row in r:
            if row:  # file ends with an empty line
                yield row


def main(out="data/raw"):
    os.makedirs(out, exist_ok=True)
    tmp = os.path.join(out, "_full")
    os.makedirs(tmp, exist_ok=True)
    for name, url in FILES.items():
        dest = os.path.join(tmp, f"{name}.csv")
        if not os.path.exists(dest):
            urllib.request.urlretrieve(url, dest)
    rows = read(os.path.join(tmp, "caract.csv"))
    h = next(rows)
    dep = h.index("dep")
    ids = {row[0] for row in rows if row[dep] in DEPS}
    print("accidents kept:", len(ids))
    for name in FILES:
        rows = read(os.path.join(tmp, f"{name}.csv"))
        h = next(rows)
        with open(os.path.join(out, f"{name}_2024_34_64_81_92_95.csv"), "w", encoding="utf-8", newline="") as f:
            w = csv.writer(f, delimiter=";", quoting=csv.QUOTE_ALL)
            w.writerow(h)
            n = 0
            for row in rows:
                if row[0] in ids:
                    w.writerow(row)
                    n += 1
        print(name, n, "rows")


if __name__ == "__main__":
    main(*sys.argv[1:])
