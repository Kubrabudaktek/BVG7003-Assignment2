# 6. Variant Calling

## Objective

Variant calling identifies nucleotide differences
between sequencing reads and the reference genome.

The workflow uses BCFtools mpileup followed by
BCFtools call to identify SNPs and small indels.

## Joint Variant Calling

All 48 samples were analyzed jointly.

Joint calling evaluates sequence evidence across
multiple samples while retaining sample-specific
genotype information.

## Workflow

```mermaid
flowchart TD
    A[48 sorted BAM files] --> B[BAM list]
    B --> C[BCFtools mpileup]
    D[Reference FASTA] --> C
    C --> E[Genotype likelihoods]
    E --> F[BCFtools call]
    F --> G[Raw multisample VCF]
```

## BAM List

A text file containing the paths of the BAM files
was generated automatically.

Sample identities were obtained from read groups.

The pipeline does not require hardcoded sample names.

## Ploidy

Soybean samples were treated as diploid.

The ploidy file used the following configuration:

```text
*    *    *    F    2
*    *    *    M    2
```

The actual file uses tab-separated columns.

## Variant Calling Command

Example from the primary analysis:

```bash
bcftools mpileup \
    -f refgenome/Gmax_275_v2.0.fa \
    -b results/variants/bamlist.txt \
    -q 20 \
    -Q 20 \
    --max-BQ 30 \
    --ff UNMAP,SECONDARY,QCFAIL,DUP,SUPPLEMENTARY \
    -d 250 \
    -D \
    -a FORMAT/DP,FORMAT/AD \
    -Ou \
    | bcftools call \
        -m \
        -v \
        --ploidy-file results/variants/ploidy.txt \
        -f GQ \
        --threads 4 \
        -Oz \
        -o results/variants/raw_variants.vcf.gz
```

The output VCF was indexed using BCFtools.

## Parameter Justification

| Parameter | Value | Purpose |
|---|---|---|
| Minimum MAPQ | 20 | Exclude low-confidence alignments |
| Minimum base quality | 20 | Exclude low-quality bases |
| Maximum base quality | 30 | Limit extremely high base quality values |
| Maximum pileup depth | 250 | Limit depth per input file |
| Full BAQ (-D) | Enabled | Run the BAQ algorithm on all reads, not just those in suspected problematic regions |
| Ploidy | 2 | Represent diploid genotypes |
| Caller | Multiallelic | Allow multiple alternative alleles |
| Output | Variant sites | Retain called variant records |

Capping base qualities does not correct an
incorrect Phred encoding.

## Important VCF Fields

| Field | Meaning |
|---|---|
| CHROM | Reference sequence |
| POS | Variant position |
| REF | Reference allele |
| ALT | Alternative allele |
| QUAL | Site-level variant quality |
| FILTER | Site filter status |
| INFO/DP | Site-level depth |
| FORMAT/GT | Sample genotype |
| FORMAT/DP | Sample-specific depth |
| FORMAT/AD | Allele-specific read depths |
| FORMAT/GQ | Genotype quality |

Site quality and genotype quality describe
different levels of confidence.

## Raw Variant Results

| Metric | Result |
|---|---:|
| Samples | 48 |
| Variant records | 8,395 |
| SNP records | 7,167 |
| Indel records | 1,228 |
| Multiallelic records | 49 |
| Transition/transversion ratio | 1.50 |
| Called genotypes | 19,693 |
| Missing genotype frequency | 95.11% |

The raw VCF contains variants with different
levels of confidence.

Additional normalization and filtering were
therefore necessary.

## Encountered Warnings

BCFtools reported a deprecation warning
associated with requesting GQ using the
current call command.

The command completed successfully and produced
the required genotype quality field.

The tested syntax was retained for reproducibility.

In recent BCFtools versions the equivalent option is
`-a GQ` (`--annotate`); `-f GQ` is the older name.

Note that in BCFtools mpileup, `-D` means `--full-BAQ`.
It is not the per-sample depth option of the former
`samtools mpileup -D`; per-sample depth is requested with
`-a FORMAT/DP`.

## Troubleshooting

| Problem | Solution |
|---|---|
| Sample names are duplicated | Review BAM read groups |
| Reference mismatch | Confirm the reference assembly |
| Empty VCF | Review alignment and quality thresholds |
| Missing genotype fields | Request the required FORMAT annotations |
| Excessive missingness | Investigate sequencing depth |
| Failed variant calling | Inspect mpileup and call logs |
