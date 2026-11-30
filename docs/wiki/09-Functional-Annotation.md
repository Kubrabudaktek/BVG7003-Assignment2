# 9. Functional Annotation

## Objective

Functional annotation predicts the potential
effects of variants on genes, transcripts,
and protein sequences.

SnpEff was used to annotate the filtered variants.

## Software

- SnpEff version 5.4c.
- OpenJDK version 27.0.1.1.
- Separate Conda environment: varcall_annotation.

## Reference Annotation

A custom SnpEff database was constructed using
the soybean Wm82.a2.v1 reference assembly.

The following annotation files were obtained
from Phytozome:

```text
Gmax_275_Wm82.a2.v1.gene.gff3.gz
Gmax_275_Wm82.a2.v1.cds.fa.gz
Gmax_275_Wm82.a2.v1.protein.fa.gz
```

All files must correspond to the same reference
assembly and annotation release.

## Custom Database Preparation

Run these preparation commands from the main
pipeline repository, not the wiki repository.

Place the original annotation files in:

```text
refgenome/annotation/
```

Create the database directory:

```bash
mkdir -p refgenome/snpeff/data/Gmax_Wm82_a2_v1

cd refgenome/snpeff/data/Gmax_Wm82_a2_v1

ln -s ../../../Gmax_275_v2.0.fa sequences.fa

cd ../../../..
```

Prepare the GFF3, CDS, and protein files:

```bash
gzip -dc \
    refgenome/annotation/Gmax_275_Wm82.a2.v1.gene.gff3.gz \
    > refgenome/snpeff/data/Gmax_Wm82_a2_v1/genes.gff

gzip -dc \
    refgenome/annotation/Gmax_275_Wm82.a2.v1.cds.fa.gz \
    > refgenome/snpeff/data/Gmax_Wm82_a2_v1/cds.fa

gzip -dc \
    refgenome/annotation/Gmax_275_Wm82.a2.v1.protein.fa.gz \
    > refgenome/snpeff/data/Gmax_Wm82_a2_v1/protein.fa
```

The SnpEff configuration file was created at:

```text
refgenome/snpeff/snpEff.config
```

Configuration:

```text
data.dir = ./data

Gmax_Wm82_a2_v1.genome : Glycine max Wm82.a2.v1
```

## Encountered Problem: Transcript ID Mismatch

The initial database construction failed because
transcript identifiers differed between GFF3,
CDS, and protein files.

Some identifiers contained an annotation version
suffix, and protein identifiers contained an
additional protein suffix.

The custom prepare_snpeff_ids.py script was
developed to harmonize these identifiers.

```bash
python scripts/prepare_snpeff_ids.py
```

This helper is specific to the selected soybean
annotation release.

It is separate from the general automated
variant calling pipeline.

Transcript identifier sets were checked before
the corrected FASTA files were written.

The nucleotide and amino acid sequences
were not modified.

## Database Construction

```bash
conda run --no-capture-output \
    -n varcall_annotation \
    snpEff -Xmx8g build -gff3 -v \
    -c "$(pwd)/refgenome/snpeff/snpEff.config" \
    -dataDir "$(pwd)/refgenome/snpeff/data" \
    Gmax_Wm82_a2_v1
```

The second database construction completed
successfully.

## Database Validation

| Metric | Result |
|---|---:|
| Transcript identifiers | 88,647 |
| CDS sequences successfully checked | 72,041 |
| Empty CDS diagnostic entries | 16,606 |
| CDS sequence errors | 0 |
| Protein sequences successfully checked | 88,647 |
| Protein sequence errors | 0 |

Protein sequence validation was complete.

However, CDS validation remained incomplete.

The diagnostic analysis identified empty CDS
entries for 16,606 transcripts.

The underlying cause of the difference between
CDS and protein validation was not resolved.

Optional regulatory annotation and motif files
were unavailable.

## Variant Annotation Command

```bash
conda run --no-capture-output \
    -n varcall_annotation \
    snpEff -Xmx8g ann \
    -nodownload -noLog \
    -c "$(pwd)/refgenome/snpeff/snpEff.config" \
    -dataDir "$(pwd)/refgenome/snpeff/data" \
    -stats annotation_summary.html \
    -csvStats annotation_summary.csv \
    Gmax_Wm82_a2_v1 \
    results/variants/filtered_variants.vcf.gz \
    | bcftools view -Oz \
        -o annotated_variants.vcf.gz
```

The automated pipeline supports annotation using
an already prepared SnpEff database.

## Impact Categories

| Impact | General interpretation |
|---|---|
| HIGH | Potentially severe effect on gene function |
| MODERATE | Potential alteration of protein sequence |
| LOW | Usually a less disruptive predicted effect |
| MODIFIER | Often a noncoding or context-dependent effect |

These categories describe computational
predictions, not experimentally confirmed effects.

## Annotation Results

Each variant record was classified by its
highest predicted impact.

| Impact | Phred+33 | Phred+64 |
|---|---:|---:|
| HIGH | 1 | 1 |
| MODERATE | 7 | 7 |
| LOW | 1 | 1 |
| MODIFIER | 114 | 110 |
| Total annotated records | 123 | 119 |

Both analyses included seven missense variants,
one synonymous variant, and one predicted
frameshift variant.

## Predicted HIGH Impact Variant

| Feature | Result |
|---|---|
| Chromosome | Chr13 |
| Position | 7358993 |
| REF | TG |
| ALT | T |
| Gene | Glyma.13G028200 |
| Consequence | Frameshift variant |

The same variant was identified under both
Phred encoding assumptions.

However, SnpEff reported a missing start codon
warning and a 3-prime realignment information
message for this annotation.

The predicted frameshift cannot be considered
a confirmed loss-of-function mutation.

## Annotation Warnings

Thirty-two Phred+33 records and thirty
Phred+64 records were linked to transcripts
reported as having empty CDS.

None of the nine HIGH, MODERATE, or LOW
variant-transcript annotations in either
analysis directly involved these empty-CDS
transcript identifiers.

Other start codon and stop codon warnings
were also identified.

These warnings limit functional interpretation.

## Annotation Integrity Validation

Variant identifiers, reference and alternative
alleles, sample names, and genotype information
were compared before and after annotation.

All variant records and sample genotypes were
preserved.

The Phred+33 annotated VCF contained 123 records.

The Phred+64 annotated VCF contained 119 records.

## Troubleshooting

| Problem | Solution |
|---|---|
| Transcript IDs do not match | Harmonize annotation identifiers |
| Chromosome names differ | Confirm reference and annotation versions |
| CDS validation incomplete | Inspect transcript models and diagnostic logs |
| Missing start or stop codon | Interpret functional effects cautiously |
| Java memory error | Review available RAM and Java heap settings |
| Database not found | Check config file and data directory |
| Missing ANN field | Review SnpEff execution logs |
