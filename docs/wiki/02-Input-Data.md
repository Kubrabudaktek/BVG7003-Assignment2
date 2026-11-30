# 2. Input Data and Reference Genome

## Objective

Correct input files are essential for reliable
demultiplexing, alignment, and variant calling.

## Input Files

| File | Purpose |
|---|---|
| FC20150701_1.fq.gz | Raw sequencing reads |
| FC20150701_1.txt | Barcode-to-sample information |
| Gmax_275_v2.0.fa | Soybean reference genome |

The test dataset was provided in the BVG-7003 course.

## Raw Sequencing Data

| Characteristic | Value |
|---|---|
| Sequencing platform | Ion Torrent |
| Read type | Single-end |
| Total reads | 250,000 |
| Total sequenced bases | 31,099,511 |
| Number of samples | 48 |
| Read length range | 8-199 bp |

FASTQ files contain four lines per sequencing record:

1. Read identifier.
2. Nucleotide sequence.
3. Separator.
4. Base quality characters.

## Barcode File

The barcode file contains two columns:

- Barcode nucleotide sequence.
- Corresponding sample output filename.

Example:

```text
ACGTACGTACGTA sample01.fq
TGCATGCATGCAT sample02.fq
```

The test dataset contained 48 barcode records,
with barcode lengths ranging from 13 to 15 bases.

The following properties were examined:

- Duplicate barcode sequences.
- Duplicate sample names.
- Invalid nucleotide characters.
- Identical barcode prefixes.
- Pairwise barcode distances.

The minimum pairwise mismatch distance over the
shared prefix length was three.

This supported testing a maximum of one barcode mismatch.

## Reference Genome

The reference genome corresponds to the soybean
Wm82.a2.v1 assembly.

| Property | Value |
|---|---:|
| Reference sequences | 1,190 |
| Total reference length | 978,495,272 bp |

## Reference Preparation

BWA requires reference genome indexes.

```bash
bwa index refgenome/Gmax_275_v2.0.fa
```

SAMtools requires a FASTA index.

```bash
samtools faidx refgenome/Gmax_275_v2.0.fa
```

Expected index extensions:

- .amb
- .ann
- .bwt
- .pac
- .sa
- .fai

## Reference Validation

The chromosome and scaffold names and sequence
lengths were compared with the course reference index.

A SHA256 checksum was recorded to identify the
exact reference genome used in the analysis.

```bash
shasum -a 256 refgenome/Gmax_275_v2.0.fa
```

The recorded checksum is available in
docs/reference_sha256.txt in the main repository.

## Encountered Problems

An initial reference download contained index
files but did not contain the required FASTA file.

The complete reference FASTA was subsequently obtained
and validated before alignment.

## Troubleshooting

| Problem | Solution |
|---|---|
| Missing FASTA file | Obtain the complete reference sequence |
| Missing BWA indexes | Run bwa index |
| Missing FASTA index | Run samtools faidx |
| Reference mismatch | Confirm assembly identity and checksum |
| Duplicate barcode | Correct the barcode table |
| Invalid sample name | Use a valid and unique sample filename |

The raw sequencing dataset and reference genome
are not included in the repository.
