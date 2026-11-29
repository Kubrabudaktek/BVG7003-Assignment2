# Raw Read Quality Control

## Objective

Evaluate raw sequencing data quality before
demultiplexing, trimming, and read alignment.

## Software

FastQC v0.13.0

## Input

data/FC20150701_1.fq.gz

## Command

    fastqc --phred64 -t 4 \
      --outdir results/qc/raw_phred64 \
      data/FC20150701_1.fq.gz

## Basic Statistics

| Parameter | Value |
|---|---|
| Total reads | 250,000 |
| Total bases | 31 Mbp |
| Minimum read length | 8 bp |
| Maximum read length | 199 bp |
| Mean read length | 124 bp |
| Median read length | 136 bp |
| GC content | 47% |
| Quality encoding used | Phred+64 |

## FastQC Results

| Module | Status |
|---|---|
| Basic Statistics | PASS |
| Per base sequence quality | WARN |
| Per sequence quality scores | WARN |
| Per base sequence content | FAIL |
| Per sequence GC content | WARN |
| Per base N content | PASS |
| Sequence Length Distribution | WARN |
| Sequence Duplication Levels | PASS |
| Overrepresented sequences | FAIL |
| Adapter Content | FAIL |

## Interpretation

### Read Quality

The corrected FastQC analysis showed warnings
for per-base and per-sequence quality.

Quality trimming will be applied before alignment.

### Base Composition

The non-random base composition is consistent
with the presence of barcodes, restriction
enzyme sites, and adapter sequences in GBS data.

### GC Content

The overall GC content was 47%.
The GC distribution showed a secondary peak.

Adapter contamination and the reduced-representation
nature of GBS may contribute to this pattern.

No GC-based filtering is planned.

### Sequence Length

Read lengths ranged from 8 to 199 bp.

A minimum read length of 50 bp after trimming
is proposed to improve alignment reliability.

### Overrepresented Sequences

The following sequence was detected:

    AGATCGGAAGAGCGGG

Count: 4,390
Percentage: 1.76%

This sequence corresponds to the adapter described
in the course-related pipeline documentation.

### Adapter Content

Cumulative adapter content reached approximately
41.13%, supporting the need for adapter trimming.

### Sequence Duplication

Automatic duplicate removal is not planned,
because reads from the same restriction fragments
are expected in GBS datasets.

## Troubleshooting: Quality Encoding

The initial FastQC analysis interpreted the data
using Phred+33 encoding.

This produced unusually high quality scores.

The W11 course instructions describe the dataset
as Phred+64 encoded.

FastQC was repeated using the --phred64 option.
The quality scores decreased by 31 points.

Both quality modules changed from PASS to WARN.

The original report was retained for comparison.

Exact identity with the W11 FASTQ still requires
confirmation by file comparison.

## Proposed Trimming Parameters

- Adapter: AGATCGGAAGAGCGGG
- Minimum read length: 50 bp
- Minimum adapter overlap: 5 bp
- Maximum adapter error rate: 0.1
- 3-prime quality cutoff: Q20
- Input quality encoding: Phred+64
- Output quality encoding: Phred+33

These parameters will be evaluated using
post-trimming quality control and read retention.

## Output Files

- docs/qc/raw_fastqc.html
- docs/qc/raw_fastqc_summary.txt
- logs/01_raw_fastqc.log

## Conclusion

Adapter removal and quality trimming are required
before alignment. Post-trimming FastQC will be
used to evaluate preprocessing performance.
