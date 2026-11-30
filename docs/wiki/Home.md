# Automated Variant Calling Pipeline

**BVG-7003 — Assignment 2 | Université Laval**

## Overview

This wiki describes an automated bioinformatics pipeline
developed to identify genetic variants from raw single-end
sequencing reads.

The documentation explains the analytical steps, software
parameters, methodological decisions, quality control results,
errors, warnings, and troubleshooting procedures.

## Pipeline Workflow

```mermaid
flowchart TD
    A[Raw FASTQ] --> B[Raw Quality Control]
    B --> C[Demultiplexing]
    C --> D[Phred Encoding Conversion if Required]
    D --> E[Adapter and Quality Trimming]
    E --> F[Post-trimming Quality Control]
    F --> G[Reference Genome Alignment]
    G --> H[BAM Sorting and Indexing]
    H --> I[Joint Variant Calling]
    I --> J[Variant Normalization]
    J --> K[Site-level Filtering]
    K --> L[Genotype Masking]
    L --> M[Allele Statistics Recalculation]
    M --> N[Final VCF]
    N --> O[VCF Validation]
    O --> P[Optional Functional Annotation]
```

## Test Dataset

- Organism: Glycine max (soybean)
- Reference assembly: Wm82.a2.v1
- Sequencing technology: Ion Torrent
- Sequencing type: Single-end
- Samples: 48
- Raw reads: 250,000

## Main Results

| Metric | Result |
|---|---:|
| Demultiplexed reads | 110,139 |
| Retained reads after trimming | 104,207 |
| Mapping rate | 96.91% |
| Raw variant records | 8,395 |
| Final filtered variant records | 123 |
| VCF validation errors | 0 |

The automated Phred+33 pipeline reproduced the filtered
and annotated VCF records obtained from the manual analysis.

## Documentation

1. [01-Installation](01-Installation.md)
2. [02-Input-Data](02-Input-Data.md)
3. [03-Quality-Control](03-Quality-Control.md)
4. [04-Demultiplexing-and-Trimming](04-Demultiplexing-and-Trimming.md)
5. [05-Read-Alignment](05-Read-Alignment.md)
6. [06-Variant-Calling](06-Variant-Calling.md)
7. [07-Variant-Filtering](07-Variant-Filtering.md)
8. [08-Phred-Sensitivity-Analysis](08-Phred-Sensitivity-Analysis.md)
9. [09-Functional-Annotation](09-Functional-Annotation.md)
10. [10-Reproducibility](10-Reproducibility.md)
11. [11-Troubleshooting-and-Limitations](11-Troubleshooting-and-Limitations.md)
