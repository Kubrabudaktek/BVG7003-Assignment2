#!/usr/bin/env python3

"""Mask low-confidence genotypes in a VCF file."""

import argparse
import gzip
import re
import sys
from collections import Counter

parser = argparse.ArgumentParser(
    description="Mask low-confidence VCF genotypes."
)

parser.add_argument("input")
parser.add_argument("--min-dp", type=int, default=3)
parser.add_argument("--min-gq", type=float, default=20)
parser.add_argument("--min-alt-ad", type=int, default=2)

args = parser.parse_args()
counts = Counter()

open_file = gzip.open if args.input.endswith(".gz") else open

with open_file(args.input, "rt") as handle:

    for line in handle:

        if line.startswith("#"):
            sys.stdout.write(line)
            continue

        fields = line.rstrip("\n").split("\t")
        keys = fields[8].split(":")
        gt_index = keys.index("GT")

        counts["Variant records"] += 1

        for i in range(9, len(fields)):

            counts["Total genotypes"] += 1

            sample = fields[i].split(":")
            values = dict(zip(keys, sample))
            gt = values.get("GT", ".")

            if "." in gt:
                counts["Already missing"] += 1
                continue

            dp = float(values.get("DP", "0").replace(".", "0"))
            gq = values.get("GQ", ".")

            reason = None

            # Filter low-depth genotypes.
            if dp < args.min_dp:
                reason = "Masked: low DP"

            # Filter low-quality genotypes.
            elif gq == "." or float(gq) < args.min_gq:
                reason = "Masked: low GQ"

            else:
                alleles = [
                    int(a) for a in re.split(r"[/|]", gt)
                ]

                alt_alleles = {a for a in alleles if a > 0}

                # Check read support for called ALT alleles.
                if alt_alleles:

                    ad = values.get("AD", ".").split(",")

                    for a in alt_alleles:
                        if (
                            a >= len(ad)
                            or ad[a] == "."
                            or int(ad[a]) < args.min_alt_ad
                        ):
                            reason = "Masked: low ALT depth"
                            break

            if reason:
                sample[gt_index] = re.sub(r"\d+", ".", gt)
                fields[i] = ":".join(sample)
                counts[reason] += 1
                counts["Newly masked"] += 1
            else:
                counts["Retained genotypes"] += 1

        print("\t".join(fields))

for key, value in counts.items():
    print(f"{key}: {value}", file=sys.stderr)
