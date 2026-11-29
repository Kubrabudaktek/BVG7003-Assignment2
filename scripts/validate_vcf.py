#!/usr/bin/env python3

"""Validate filtering criteria and allele statistics."""

import argparse
import gzip
import re
import math

parser = argparse.ArgumentParser()
parser.add_argument("input")
parser.add_argument("--min-qual", type=float, default=20)
parser.add_argument("--min-site-dp", type=int, default=3)
parser.add_argument("--min-dp", type=int, default=3)
parser.add_argument("--min-gq", type=float, default=20)
parser.add_argument("--min-alt-ad", type=int, default=2)
args = parser.parse_args()

records = 0
called = 0
missing = 0
alt_genotypes = 0
errors = []

open_file = gzip.open if args.input.endswith(".gz") else open

with open_file(args.input, "rt") as f:
    for line in f:

        if line.startswith("#CHROM"):
            samples = line.rstrip("\n").split("\t")[9:]
            continue

        if line.startswith("#"):
            continue

        fields = line.rstrip("\n").split("\t")
        location = f"{fields[0]}:{fields[1]}"
        records += 1

        info = dict(
            item.split("=", 1)
            for item in fields[7].split(";")
            if "=" in item
        )

        if float(fields[5]) < args.min_qual:
            errors.append((location, "Low QUAL"))

        if int(info["DP"]) < args.min_site_dp:
            errors.append((location, "Low site DP"))

        keys = fields[8].split(":")
        ac = [0] * len(fields[4].split(","))
        an = 0
        ns = 0
        site_missing = 0

        for sample in fields[9:]:

            values = dict(zip(keys, sample.split(":")))
            gt = values["GT"]

            if "." in gt:
                missing += 1
                site_missing += 1
                continue

            called += 1
            ns += 1

            if int(values["DP"]) < args.min_dp:
                errors.append((location, "Low genotype DP"))

            if float(values["GQ"]) < args.min_gq:
                errors.append((location, "Low genotype GQ"))

            alleles = [
                int(a) for a in re.split(r"[/|]", gt)
            ]

            an += len(alleles)

            if any(a > 0 for a in alleles):
                alt_genotypes += 1
                ad = values["AD"].split(",")

                for a in set(alleles):
                    if a > 0:
                        if (
                            a >= len(ad)
                            or ad[a] == "."
                            or int(ad[a]) < args.min_alt_ad
                        ):
                            errors.append(
                                (location, "Low ALT depth")
                            )

            for a in alleles:
                if a > 0:
                    ac[a - 1] += 1

        if sum(ac) == 0:
            errors.append((location, "No supported ALT"))

        if ac != list(map(int, info["AC"].split(","))):
            errors.append((location, "Incorrect AC"))

        if an != int(info["AN"]):
            errors.append((location, "Incorrect AN"))

        if ns != int(info["NS"]):
            errors.append((location, "Incorrect NS"))

        expected_af = [a / an for a in ac] if an else []
        observed_af = list(map(float, info["AF"].split(",")))

        if len(expected_af) != len(observed_af) or not all(
            math.isclose(a, b, abs_tol=1e-5)
            for a, b in zip(expected_af, observed_af)
        ):
            errors.append((location, "Incorrect AF"))

        expected_missing = site_missing / len(samples)

        if not math.isclose(
            expected_missing,
            float(info["F_MISSING"]),
            abs_tol=1e-5
        ):
            errors.append((location, "Incorrect F_MISSING"))

print("Samples:", len(samples))
print("Variant records checked:", records)
print("Called genotypes:", called)
print("Missing genotypes:", missing)
print("ALT genotypes:", alt_genotypes)
print("Validation errors:", len(errors))

for error in errors[:10]:
    print(error)

if errors:
    raise SystemExit(1)

print("All validation checks passed.")
