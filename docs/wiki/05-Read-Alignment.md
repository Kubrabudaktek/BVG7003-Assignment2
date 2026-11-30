# 5. Read Alignment

## Objective

Read alignment identifies the genomic locations
of sequencing reads relative to a reference genome.

BWA-MEM was used to align the trimmed single-end
reads to the soybean Wm82.a2.v1 reference genome.

## Workflow

```mermaid
flowchart LR
    A[Trimmed FASTQ] --> B[BWA-MEM]
    C[Indexed reference] --> B
    B --> D[SAM stream]
    D --> E[SAMtools sort]
    E --> F[Sorted BAM]
    F --> G[BAM index]
    F --> H[Alignment statistics]
```

## Alignment Command

Example for one sample:

```bash
bwa mem -t 4 \
    -R '@RG\tID:sample01\tSM:sample01\tPL:IONTORRENT' \
    refgenome/Gmax_275_v2.0.fa \
    sample01.trimmed.fq.gz \
    | samtools sort -@ 2 -o sample01.sorted.bam -
```

The pipeline automatically generates a unique
read group for each sample.

## Read Groups

| Field | Meaning |
|---|---|
| ID | Read group identifier |
| SM | Biological sample name |
| PL | Sequencing platform |

Read groups allow BCFtools to distinguish samples
during joint variant calling.

## BAM Sorting and Indexing

```bash
samtools index sample01.sorted.bam

samtools quickcheck sample01.sorted.bam

samtools flagstat sample01.sorted.bam
```

Coordinate sorting organizes reads according to
their genomic positions.

BAM indexing enables efficient access to specific
genomic regions.

Quickcheck provides a basic file integrity check.

## Alignment Results

| Metric | Result |
|---|---:|
| Samples | 48 |
| Primary reads | 104,207 |
| Mapped primary reads | 100,988 |
| Unmapped primary reads | 3,219 |
| Overall mapping rate | 96.91% |
| Minimum sample mapping rate | 93.75% |
| Maximum sample mapping rate | 97.94% |
| Mapped reads with MAPQ >= 20 | 76,096 |
| Mapped reads with MAPQ >= 30 | 70,353 |

All 48 sorted BAM files and corresponding indexes
were generated successfully.

All BAM files passed quickcheck.

## Mapping Quality

MAPQ represents the confidence of a read alignment.

A MAPQ threshold of 20 was applied during variant
calling to exclude low-confidence alignments.

Approximately 75.35% of mapped primary reads
had MAPQ values of at least 20.

A high overall mapping rate does not necessarily
indicate high mapping confidence or sufficient
genomic coverage.

## Coverage Analysis

Coverage was investigated separately using SAMtools depth.

```bash
samtools depth \
    -Q 20 \
    -q 0 \
    -G UNMAP,SECONDARY,QCFAIL,DUP,SUPPLEMENTARY \
    sample01.sorted.bam
```

For SAMtools depth, -Q specifies minimum mapping
quality and -q specifies minimum base quality.

The dataset showed very sparse genomic coverage.

This explains the high proportion of missing
genotypes in the final VCF.

## Duplicate Reads

Duplicate reads were not automatically removed.

GBS libraries can contain reads with identical
genomic coordinates because sequencing targets
selected genomic regions.

Automatic duplicate removal could therefore
discard genuine sequencing information.

This decision does not establish that PCR
duplicates were absent.

## Troubleshooting

| Problem | Possible cause or solution |
|---|---|
| Reference index not found | Generate BWA indexes |
| Low mapping rate | Check reference identity and trimming |
| Low MAPQ | Investigate repetitive regions and ambiguous alignment |
| BAM indexing failure | Confirm coordinate sorting |
| Missing sample identity | Check read group SM tags |
| High genotype missingness | Investigate sequencing depth and coverage |
| Invalid BAM | Review alignment and sorting logs |
