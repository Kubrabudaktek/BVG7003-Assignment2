# 8. Phred Encoding Sensitivity Analysis

## Objective

The original FASTQ quality encoding was uncertain.

A sensitivity analysis was performed to evaluate
how different quality encoding assumptions affected
trimming, mapping, variant calling, and annotation.

## Phred Quality Scores

The Phred quality score is related to the
probability of a base calling error.

Q = -10 log10(P)

| Quality score | Error probability |
|---|---|
| Q10 | 10% |
| Q20 | 1% |
| Q30 | 0.1% |
| Q40 | 0.01% |

FASTQ stores quality scores using ASCII characters.

Phred+33 and Phred+64 use different ASCII offsets.

## Encountered Warning

FastQC reported uncertainty about the original
quality encoding.

Under the Phred+33 assumption, the observed
quality scores were unusually high.

Under the Phred+64 assumption, the same characters
represented substantially lower quality scores.

The observed ASCII range was 68 to 99.

| Interpretation | Quality score range |
|---|---|
| Phred+33 | Q35-Q66 |
| Phred+64 | Q4-Q35 |

No original quality encoding metadata was
available to resolve this uncertainty.

## Alternative Analysis

The custom convert_phred64.py script converts
Phred+64 quality characters to Phred+33.

Nucleotide sequences and read identifiers
are retained.

All 48 demultiplexed samples were converted.

Read counts and nucleotide sequence lengths
were checked before and after conversion.

Two empty reads after barcode removal were
encountered during conversion.

The script was adjusted to preserve valid
zero-length records. These reads were subsequently
removed by minimum-length filtering.

## Comparison Strategy

The same downstream analytical settings
were applied under both encoding assumptions.

Only the interpretation of quality scores
was changed.

## Results

| Metric | Phred+33 | Phred+64 |
|---|---:|---:|
| Input demultiplexed reads | 110,139 | 110,139 |
| Retained reads | 104,207 | 98,792 |
| Retained read percentage | 94.61% | 89.70% |
| Mapped reads | 100,988 | 96,118 |
| Mapping rate | 96.91% | 97.29% |
| Raw variants | 8,395 | 5,146 |
| Site-filtered variants | 1,562 | 1,248 |
| Final variants | 123 | 119 |
| SNP records | 113 | 111 |
| Indel records | 10 | 8 |
| Ts/Tv | 2.42 | 2.26 |
| Called genotypes | 1,228 | 1,052 |
| Missing genotypes | 79.20% | 81.58% |
| Validation errors | 0 | 0 |

## Allele-Level Comparison

Multiallelic records were decomposed and normalized
before comparing individual alternative alleles.

| Metric | Result |
|---|---:|
| Phred+33 alternative alleles | 124 |
| Phred+64 alternative alleles | 120 |
| Shared alternative alleles | 107 |
| Unique to Phred+33 | 17 |
| Unique to Phred+64 | 13 |
| Total distinct alternative alleles | 137 |
| Jaccard similarity | 78.10% |

Jaccard similarity measures the shared alleles
relative to the union of both allele sets.

## Genotype Concordance

Among shared alternative alleles, sample-specific
alternative allele dosages were compared.

| Metric | Result |
|---|---:|
| Allele-sample combinations | 5,136 |
| Comparable in both analyses | 1,015 |
| Missing in both analyses | 3,941 |
| Missing in one analysis | 180 |
| Concordant comparable genotypes | 1,015 |
| Discordant comparable genotypes | 0 |

The conditional genotype concordance was 100%.

However, only 19.76% of the shared allele-sample
combinations were comparable.

The result must not be interpreted as complete
agreement across all samples and alleles.

## Interpretation

Most retained alternative alleles were shared
between the two analyses.

The assumed encoding affected read retention,
variant detection, and genotype availability.

Phred+33 was retained as the primary analysis
because it is the conventional encoding for
modern sequencing data.

Nevertheless, the original encoding remains
unconfirmed.

Both analyses were completed manually.

Only the automated Phred+33 workflow was
independently validated end to end.
