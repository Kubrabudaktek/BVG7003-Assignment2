# 4. Demultiplexing and Trimming

## 4.1. Demultiplexing

### Objective

Demultiplexing separates pooled sequencing reads
according to their sample-specific barcode sequences.

Sabre was used in single-end mode.

### Barcode Mismatch Evaluation

Two barcode matching strategies were evaluated:

| Parameter | Exact matching | One mismatch |
|---|---:|---:|
| Maximum mismatches | 0 | 1 |
| Assigned reads | 108,328 | 110,139 |
| Unassigned reads | 141,672 | 139,861 |
| Recovered samples | 48 | 48 |

One-mismatch matching recovered 1,811 additional reads.

The minimum barcode distance was three over
the shared prefix length.

Allowing one mismatch was selected to improve
read recovery while limiting ambiguous matches.

Read identifier comparisons confirmed that the
exactly matched reads were retained in their
corresponding samples under one-mismatch matching.

Two mismatches were not selected because they
could increase the risk of ambiguous assignment.

### Sabre Command

The general single-end command is:

```bash
sabre se \
    -f input.fastq.gz \
    -b barcodes.txt \
    -u unknown.fq \
    -m 1
```

The automated pipeline prepares output paths
from the supplied barcode table.

### Results

- Total reads: 250,000.
- Assigned reads: 110,139.
- Unassigned reads: 139,861.
- Assignment rate: 44.06%.
- Recovered samples: 48.

Unassigned reads were excluded from sample-specific
downstream analyses.

The relatively large unassigned fraction is a
limitation of the dataset and demultiplexing process.

Its precise cause was not established.

## 4.2. Adapter and Quality Trimming

### Objective

Trimming removes adapter sequences, low-quality
read ends, and reads that are too short for
reliable downstream analysis.

Cutadapt was selected for this step.

### Parameters

| Parameter | Value |
|---|---|
| Adapter sequence | AGATCGGAAGAGCGGG |
| Minimum adapter overlap | 5 bp |
| Maximum adapter error rate | 0.1 |
| Minimum read length | 50 bp |
| Quality trimming threshold | Q20 |
| Primary encoding assumption | Phred+33 |

### Example Command

```bash
cutadapt \
    -j 4 \
    -a AGATCGGAAGAGCGGG \
    -q 20 \
    --quality-base=33 \
    -m 50 \
    -O 5 \
    -e 0.1 \
    -o sample.trimmed.fq.gz \
    sample.fq
```

### Parameter Justification

The adapter sequence was selected from the
overrepresented sequences identified during
raw quality control.

The Q20 threshold corresponds to a theoretical
base error probability of 1 percent when the
quality scores are correctly encoded.

A minimum read length of 50 bp was selected
to exclude very short reads that may align
ambiguously.

These values are analytical choices and are not
necessarily optimal for every sequencing dataset.

### Trimming Results

| Metric | Phred+33 |
|---|---:|
| Input reads | 110,139 |
| Reads containing adapters | 66,722 |
| Reads discarded for short length | 5,932 |
| Retained reads | 104,207 |
| Read retention rate | 94.61% |
| Input bases | 12,554,513 |
| Retained bases | 11,429,080 |

All 48 sample-specific output files contained reads.

The compressed output files were checked for integrity.

## Encountered Problems and Warnings

No quality trimming was observed under the
Phred+33 assumption.

This unusual result supported further
investigation of the original quality encoding.

A separate Phred+64 sensitivity analysis was
therefore performed.

See [08-Phred-Sensitivity-Analysis](08-Phred-Sensitivity-Analysis.md).

## Troubleshooting

| Problem | Possible solution |
|---|---|
| Low barcode assignment | Check barcode orientation and sequences |
| Duplicate samples | Validate barcode and sample identifiers |
| Excessive read loss | Review adapter and minimum length settings |
| Unexpected quality scores | Investigate Phred encoding |
| Empty sample output | Check barcode assignment and trimming logs |
| Remaining adapter content | Review the adapter sequence and overlap threshold |
