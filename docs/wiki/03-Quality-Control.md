# 3. Quality Control

## Objective

Quality control evaluates sequencing data before
and after trimming to identify potential technical
problems.

## Raw Quality Control

FastQC was used to inspect the raw FASTQ file.

Example command:

```bash
fastqc -t 4 \
    --outdir results/qc/raw \
    data/FC20150701_1.fq.gz
```

## Raw Sequencing Results

| Metric | Result |
|---|---:|
| Total reads | 250,000 |
| Total bases | 31,099,511 |
| GC content | 47% |
| Minimum read length | 8 bp |
| Maximum read length | 199 bp |

FastQC identified warnings or failures related
to sequence length distribution, GC distribution,
base composition, overrepresented sequences,
and adapter content.

## Adapter Contamination

The sequence AGATCGGAAGAGCGGG was identified
among the overrepresented sequences.

It was therefore selected for adapter removal.

The raw data contained substantial adapter content,
supporting the need for a trimming step.

## Interpretation of GBS Quality Profiles

GBS reads originate from selected genomic regions.

Therefore, nucleotide composition and sequence
representation may differ from the assumptions
used in general sequencing quality control.

A FastQC warning does not necessarily mean that
the complete dataset should be discarded.

However, warnings must be examined and documented.

## Phred Encoding Warning

FastQC reported uncertainty concerning the
original quality score encoding.

The observed quality character distribution was
compatible with different interpretations.

This issue was investigated using separate
Phred+33 and Phred+64 analyses.

See [08-Phred-Sensitivity-Analysis](08-Phred-Sensitivity-Analysis.md).

## Post-trimming Quality Control

FastQC was applied to the 48 trimmed FASTQ files.

MultiQC was used to summarize the raw and
post-trimming reports and Cutadapt statistics.

## Post-trimming Results

| Quality Control Module | Result |
|---|---|
| Adapter content | 48 PASS |
| Per-base sequence quality | 48 PASS |
| Per-sequence quality | 48 PASS |
| N content | 48 PASS |
| Sequence duplication | 48 PASS |
| Sequence length distribution | 48 WARN |
| Per-base sequence content | 48 FAIL |
| Overrepresented sequences | 46 FAIL, 2 WARN |

The quality profiles indicated effective adapter
removal under the primary analysis settings.

Some warnings related to sequence composition
and representation remained.

These patterns may be associated with the
non-random genomic representation of GBS data,
although their biological origin was not confirmed.

Quality module results must also be interpreted
considering the unresolved original Phred encoding.

## Troubleshooting

| Warning | Interpretation or action |
|---|---|
| Adapter contamination | Perform adapter trimming |
| Short reads | Apply a minimum length threshold |
| Unusual quality distribution | Investigate Phred encoding |
| Uneven base composition | Examine library preparation and GBS characteristics |
| Overrepresented sequences | Identify potential adapters or repeated sequences |

## Reports

Raw FastQC and MultiQC reports are provided in
the docs/qc directory of the main repository.
