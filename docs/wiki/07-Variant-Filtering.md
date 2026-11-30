# 7. Variant Filtering and Validation

## Objective

Raw variant calls can contain low-confidence sites
and unreliable sample-specific genotypes.

The filtering strategy was designed to retain
variants supported by sufficient sequencing evidence.

## Filtering Workflow

```mermaid
flowchart TD
    A[8395 raw variants] --> B[Reference normalization]
    B --> C[8395 normalized variants]
    C --> D[Site-level filtering]
    D --> E[1562 variant records]
    E --> F[Genotype masking]
    F --> G[Recalculate allele statistics]
    G --> H[Remove sites without ALT support]
    H --> I[123 final variants]
    I --> J[VCF validation]
```

## Step 1: Variant Normalization

```bash
bcftools norm \
    -f refgenome/Gmax_275_v2.0.fa \
    -c e \
    -Oz \
    -o normalized_variants.vcf.gz \
    raw_variants.vcf.gz
```

Normalization improves the consistency of variant
representation relative to the reference genome.

The -c e option stops execution if a reference
allele mismatch is detected.

All 8,395 records were retained.

A total of 1,070 records were realigned during
normalization.

No reference allele mismatch was detected.

## Step 2: Site-Level Filtering

```bash
bcftools filter \
    -i 'QUAL>=20 && INFO/DP>=3' \
    -Oz \
    -o site_filtered.vcf.gz \
    normalized_variants.vcf.gz
```

| Criterion | Threshold |
|---|---|
| Variant quality | QUAL >= 20 |
| Site-level depth | INFO/DP >= 3 |

After site-level filtering, 1,562 records remained.

A site can pass these filters while individual
sample genotypes remain unreliable.

## Step 3: Genotype-Level Filtering

The custom Python script mask_genotypes.py
evaluates individual genotype calls.

| Criterion | Threshold |
|---|---|
| Genotype depth | DP >= 3 |
| Genotype quality | GQ >= 20 |
| Each called ALT allele depth | AD >= 2 |

Example:

```bash
python scripts/mask_genotypes.py \
    site_filtered.vcf.gz \
    --min-dp 3 \
    --min-gq 20 \
    --min-alt-ad 2 \
    | bcftools view -Oz \
        -o genotype_masked.vcf.gz
```

Genotypes failing these requirements are converted
to missing genotypes.

Example:

```text
Before masking: 0/1
After masking:  ./.
```

Existing missing genotypes remain missing.

Original depth and quality evidence is retained
for traceability.

## Genotype Masking Results

| Metric | Result |
|---|---:|
| Total genotype entries | 74,976 |
| Previously missing genotypes | 64,949 |
| Newly masked genotypes | 8,796 |
| Masked due to low DP | 8,673 |
| Masked due to low GQ | 106 |
| Masked due to low ALT depth | 17 |
| Remaining called genotypes | 1,231 |

These categories reflect the order of checks
implemented in the masking script.

## Step 4: Recalculate Allele Statistics

Changing genotypes can change allele frequencies
and allele counts.

```bash
bcftools +fill-tags \
    genotype_masked.vcf.gz \
    -Oz \
    -o recalculated_variants.vcf.gz \
    -- -t AC,AN,AF,NS,F_MISSING
```

| Tag | Meaning |
|---|---|
| AC | Alternative allele count |
| AN | Total number of called alleles |
| AF | Alternative allele frequency |
| NS | Number of samples with called genotypes |
| F_MISSING | Fraction of missing genotypes |

Original site-level QUAL and DP are retained.

## Step 5: Remove Unsupported Variant Sites

```bash
bcftools filter \
    -i 'INFO/AC>0' \
    -Oz \
    -o filtered_variants.vcf.gz \
    recalculated_variants.vcf.gz
```

Sites without any remaining supported alternative
allele are removed.

The final VCF is indexed for downstream analyses.

## Final Results

| Metric | Raw VCF | Filtered VCF |
|---|---:|---:|
| Variant records | 8,395 | 123 |
| SNP records | 7,167 | 113 |
| Indel records | 1,228 | 10 |
| Multiallelic records | 49 | 1 |
| Ts/Tv ratio | 1.50 | 2.42 |
| Missing genotype frequency | 95.11% | 79.20% |

The increased Ts/Tv ratio is consistent with the
removal of some low-confidence calls.

However, Ts/Tv alone cannot establish variant accuracy.

The missingness percentages refer to different
sets of retained variant sites.

## Validation

The custom validate_vcf.py script verifies
the filtering thresholds and recalculated
allele statistics.

```bash
python scripts/validate_vcf.py filtered_variants.vcf.gz
```

Final validation results:

| Metric | Result |
|---|---:|
| Variant records | 123 |
| Samples | 48 |
| Called genotypes | 1,228 |
| Missing genotypes | 4,676 |
| Genotypes containing ALT alleles | 1,224 |
| Validation errors | 0 |

The final VCF passed all implemented validation checks.

## Limitations

No additional MAF or missingness threshold was
applied because genomic coverage was sparse.

The genotype filtering script requires support
for called ALT alleles but does not explicitly
require reference allele support in heterozygotes.

The workflow uses hard inclusion filters rather
than assigning explicit PASS labels to every
retained site.

Validation confirms compliance with the implemented
rules, not independent biological accuracy.
