#!/usr/bin/env python3

"""Harmonize soybean CDS and protein transcript identifiers."""

import gzip
from pathlib import Path

db = Path("refgenome/snpeff/data/Gmax_Wm82_a2_v1")
annotation = Path("refgenome/annotation")
suffix = ".Wm82.a2.v1"

transcripts = set()

# Extract transcript identifiers from GFF3.
with (db / "genes.gff").open() as f:
    for line in f:
        if line.startswith("#"):
            continue

        fields = line.rstrip("\n").split("\t")

        if len(fields) == 9 and fields[2] == "mRNA":
            attrs = dict(
                x.split("=", 1)
                for x in fields[8].split(";")
                if "=" in x
            )
            transcripts.add(attrs["ID"])

print("GFF3 transcript IDs:", len(transcripts))

files = {
    "cds": annotation / "Gmax_275_Wm82.a2.v1.cds.fa.gz",
    "protein": annotation / "Gmax_275_Wm82.a2.v1.protein.fa.gz"
}

prepared = []

for kind, source in files.items():

    target = db / f"{kind}.fa"
    temporary = db / f"{kind}.fa.tmp"

    corrected_ids = set()
    records = 0

    with gzip.open(source, "rt") as fin, \
         temporary.open("w") as fout:

        for line in fin:

            if line.startswith(">"):

                original_id = line[1:].strip().split()[0]
                transcript_id = original_id

                # Remove protein-specific suffix.
                if kind == "protein":
                    if transcript_id.endswith(".p"):
                        transcript_id = transcript_id[:-2]

                # Add assembly-specific suffix.
                if not transcript_id.endswith(suffix):
                    transcript_id += suffix

                if transcript_id in corrected_ids:
                    raise ValueError(
                        f"Duplicate ID: {transcript_id}"
                    )

                corrected_ids.add(transcript_id)
                records += 1

                fout.write(f">{transcript_id}\n")

            else:
                # Preserve the original sequence.
                fout.write(line)

    missing = transcripts - corrected_ids
    unmatched = corrected_ids - transcripts

    print(f"\nFile: {kind}.fa")
    print("FASTA records:", records)
    print("Matching IDs:", len(corrected_ids & transcripts))
    print("Missing transcripts:", len(missing))
    print("Unmatched IDs:", len(unmatched))
    print("Duplicate IDs:", records - len(corrected_ids))

    if missing or unmatched:
        raise ValueError(f"{kind}: Transcript ID mismatch")

    prepared.append((temporary, target))

# Replace database inputs only after both files pass validation.
for temporary, target in prepared:
    temporary.replace(target)

print("\nAll transcript IDs successfully harmonized.")
