# 11. Troubleshooting and Limitations

## Objective

This section summarizes technical problems,
warnings, analytical decisions, and limitations
identified during pipeline development.

## Problems Encountered

| Problem | Action taken | Outcome |
|---|---|---|
| Reference FASTA missing from initial download | Obtain the complete reference genome | Resolved |
| Sabre installation required manual compilation | Compile the source code | Resolved |
| Reference identity required confirmation | Compare sequence names and lengths and record SHA256 | Resolved |
| Low barcode assignment | Compare zero and one mismatch | Improved read recovery |
| Adapter contamination | Apply Cutadapt trimming | Adapter QC passed |
| Uncertain Phred encoding | Perform two independent analyses | Uncertainty evaluated |
| Empty reads after barcode removal | Adjust conversion script and apply length filtering | Resolved |
| Sparse genomic coverage | Apply genotype-level validation | High missingness remains |
| Low-confidence genotype calls | Mask unreliable genotypes | Resolved according to selected thresholds |
| Outdated allele statistics after masking | Recalculate AC, AN, AF, NS and F_MISSING | Resolved |
| Decimal separator affected numerical summaries | Use Python or LC_ALL=C | Resolved |
| SnpEff transcript ID mismatch | Harmonize transcript identifiers | Resolved |
| Empty CDS diagnostics | Inspect database validation results | Partially resolved |
| Start and stop codon warnings | Flag uncertain functional predictions | Documented |
| BCFtools GQ syntax deprecation warning | Retain tested syntax and inspect outputs | Execution successful |
| High system swap usage | Close the unresponsive terminal and verify saved files | Files preserved |

## Error Handling

The automated Bash pipeline uses:

```bash
set -euo pipefail
```

This configuration helps detect command failures,
undefined variables, and errors within pipelines.

Input files, software dependencies, barcode
records, and output paths are checked before
analysis.

The pipeline refuses to overwrite an existing
output directory.

## Logging

The automated workflow generates:

- Pipeline execution log.
- Analysis parameter record.
- Software version record.
- Demultiplexing logs.
- Cutadapt logs.
- Alignment and BAM processing logs.
- Variant calling and filtering logs.
- VCF validation logs.
- Optional functional annotation logs.

Logs allow users to identify the analytical
stage at which a problem occurred.

| Pipeline step | Log file |
|---|---|
| All steps | logs/pipeline.log |
| Parameters and versions | logs/parameters.txt, logs/software_versions.txt |
| STEP 1 Raw QC | logs/fastqc_raw.log |
| STEP 2 Reference indexing | logs/reference_bwa.log |
| STEP 3 Demultiplexing | logs/sabre.log |
| STEP 4 Trimming | `logs/cutadapt/<sample>.log` |
| STEP 5 Post-trimming QC | logs/fastqc_trimmed.log, logs/multiqc.log |
| STEP 6 Alignment | `logs/bwa/<sample>.log`, `logs/samtools/<sample>.sort.log` |
| STEP 7 Variant calling | logs/bcftools/mpileup.log, logs/bcftools/call.log |
| STEP 8 Normalization | logs/bcftools/normalization.log |
| STEP 10 Genotype masking | logs/bcftools/genotype_masking.log |
| STEP 12 Validation | logs/bcftools/validation.log |
| STEP 13 Annotation | logs/snpeff/annotation.log |

## Pipeline Error Messages

Explicit pipeline error messages begin with `ERROR:`.
External tools and Python can report errors in other formats.
Early checks may fail before the main log is created.

| Message | Cause | Solution |
|---|---|---|
| Required software not found: TOOL | Environment not active or tool missing | Activate varcall; install Sabre |
| Missing helper script: NAME | scripts/ directory missing | Use a complete clone of the repository |
| FASTQ / Barcode / Reference file not found or empty | Wrong input path | Check the relative path |
| Output directory already exists | Overwrite protection | Use a new --output directory |
| Missing value for OPTION / Unknown argument | Command line error | Check ./pipeline.sh --help |
| Phred encoding must be 33 or 64 | Invalid --phred value | Use 33 or 64 |
| Invalid barcode row / barcode / sample filename | Malformed barcode table | Two columns: barcode and name.fq |
| Duplicate barcode / Invalid or duplicate sample | Repeated barcode table entries | Make entries unique |
| Ambiguous barcode pair | Overlapping barcode matching neighborhoods | Try exact matching; prefix-overlapping barcodes remain unsupported |
| No demultiplexed reads for SAMPLE | No read matched the barcode | Check barcode sequence and logs/sabre.log |
| Invalid Phred+64 quality character | Incorrect encoding assumption or invalid input | Verify the original encoding and input validity |
| SnpEff database not found | Database not built or wrong path | Build the database (page 09) |
| Annotation integrity failure | SnpEff changed variant or genotype columns | Inspect logs/snpeff/annotation.log |
| Pipeline failed at line N | A command returned an error | Read the log of the last STEP shown |

The logs also provide evidence of successful
pipeline execution.

## Additional Error-Handling Checks

| Problem | Pipeline behavior | Recommended action |
|---|---|---|
| No reads after demultiplexing | ERROR | Verify barcode sequences and sample data |
| No reads after trimming | ERROR | Review Phred encoding and trimming parameters |
| Zero retained variants | WARNING | Inspect coverage and filtering results |
| Read-only reference directory | Indexing may fail | Use a writable directory or valid existing indexes |
| Header or reversed barcode columns | ERROR | Convert to the required headerless two-column format |
| Prefix-overlapping barcodes | ERROR | Dataset unsupported by the current barcode validator |

The pipeline does not silently exclude empty samples.

Incorrect Phred encoding may remain undetected because
the quality character ranges can overlap.

The positive synthetic test, zero-read negative test,
and zero-variant warning test were successfully
completed on November 30, 2026.

## Common Troubleshooting Commands

Check the active environment:

```bash
conda info --envs
```

Check software availability:

```bash
command -v bwa
command -v sabre
command -v samtools
command -v bcftools
```

Check compressed file integrity:

```bash
gzip -t filtered_variants.vcf.gz
```

Check BAM integrity:

```bash
samtools quickcheck sample.sorted.bam
```

Check VCF record count:

```bash
bcftools index -n filtered_variants.vcf.gz
```

Inspect the final pipeline log:

```bash
tail -n 30 results/automated_phred33/logs/pipeline.log
```

## Computational Limitations

The workflow was tested on macOS ARM64
with 16 GB of physical RAM.

High swap memory usage and temporary terminal
unresponsiveness were observed after execution.

The terminal was reopened and the generated
output files were successfully verified.

The specific process responsible for the
memory pressure was not identified.

SnpEff and Java can require substantial memory,
particularly for large reference genomes.

The annotation module uses a maximum Java
heap size of 8 GB in the tested implementation.

## Analytical Limitations

1. The original Phred quality encoding remains
   uncertain.

2. More than half of the raw reads could not be
   assigned to a barcode under the selected settings.

3. Sparse sequencing coverage limits the number
   of reliable sample-specific genotype calls.

4. The final Phred+33 VCF still contains 79.20%
   missing genotypes.

5. Filtering thresholds are analytical choices
   and require evaluation for different datasets.

6. Duplicate reads were not automatically removed.

7. Genotype masking does not explicitly require
   reference allele support for heterozygotes.

8. Annotation database CDS validation was incomplete.

9. Functional predictions were not experimentally
   validated.

10. Automated Phred+64 execution, fresh software
    installation, and cross-platform portability
    remain untested.

## Pipeline Scope

The general automated workflow is designed
for barcoded single-end sequencing data
and diploid samples.

Paired-end and different ploidy configurations
would require further development and validation.

The soybean annotation preparation helper is
dataset-specific and separate from the core pipeline.

## Conclusion

The pipeline successfully generated and validated
123 filtered variant records from the course dataset.

The automated Phred+33 analysis reproduced
the final manual VCF records and functional
annotations.

The documented warnings and limitations should
be considered when interpreting the results
or applying the pipeline to new datasets.
