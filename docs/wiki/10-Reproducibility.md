# 10. Reproducibility Validation

## Objective

Reproducibility ensures that an analytical
workflow generates consistent results under
the same input data and software conditions.

The pipeline was first executed manually.

The individual steps were then integrated
into a single automated Bash script.

## Automated Execution

The Phred+33 workflow was executed end to end,
including optional functional annotation.

```bash
./pipeline.sh \
    --reads data/FC20150701_1.fq.gz \
    --barcodes data/FC20150701_1.txt \
    --reference refgenome/Gmax_275_v2.0.fa \
    --output results/automated_phred33 \
    --threads 4 \
    --phred 33 \
    --mismatch 1 \
    --snpeff-db Gmax_Wm82_a2_v1 \
    --snpeff-config refgenome/snpeff/snpEff.config \
    --snpeff-data refgenome/snpeff/data
```

The automated execution completed successfully
on November 29, 2026.

## Validation Results

| Metric | Manual | Automated |
|---|---:|---:|
| Samples | 48 | 48 |
| Raw variant records | 8,395 | 8,395 |
| Final variant records | 123 | 123 |
| Called genotypes | 1,228 | 1,228 |
| Missing genotypes | 4,676 | 4,676 |
| Annotated variants | 123 | 123 |
| Validation errors | 0 | 0 |

## VCF Record Comparison

VCF data records were compared independently
of header metadata.

Headers can differ because of execution dates,
commands, or file locations.

The following commands were used in Bash-compatible
shell syntax.

```bash
diff \
    <(bcftools view -H results/variants/filtered_variants.vcf.gz) \
    <(bcftools view -H results/automated_phred33/variants/filtered_variants.vcf.gz)
```

Exit status: 0.

## Sample Identity and Order

```bash
diff \
    <(bcftools query -l results/variants/filtered_variants.vcf.gz) \
    <(bcftools query -l results/automated_phred33/variants/filtered_variants.vcf.gz)
```

Exit status: 0.

## Annotated VCF Comparison

```bash
diff \
    <(bcftools view -H results/annotation/phred33_annotated.vcf.gz) \
    <(bcftools view -H results/automated_phred33/annotation/annotated_variants.vcf.gz)
```

Exit status: 0.

## Interpretation

The manual and automated final VCF records
were identical.

Sample names and sample order were identical.

The annotated VCF records were also identical.

These comparisons demonstrate reproducibility
under the tested conditions.

The raw VCF record counts matched, but complete
raw VCF record identity was not independently
tested.

## File Integrity

Compressed VCF integrity and variant indexes
were checked after execution.

The final variant count was confirmed to be 123.

## Reproducibility Features

- User-defined input paths.
- Automatically derived sample identifiers.
- Recorded software versions.
- Pinned Conda package versions.
- Reference genome SHA256 checksum.
- Recorded Sabre source commit.
- Analysis parameter logs.
- Intermediate and final validation checks.
- Separate optional annotation environment.
- Automated error handling.

## Validation Evidence

The main repository contains:

```text
docs/validation/reproducibility_report.txt
docs/validation/vcf_validation.log
docs/environments/
docs/reference_sha256.txt
examples/output/
```

## Remaining Validation Limitations

The automated Phred+64 execution has not been
independently tested.

Fresh environment installation and execution
on other operating systems remain untested.

The general pipeline was evaluated using the
course test dataset.

Independent execution using a second biological
dataset would provide additional evidence
of portability.
