# Reference Genome Preparation

## Objective

Prepare and validate the soybean reference genome
for read alignment and variant calling.

## Reference Information

- Species: Glycine max
- Cultivar: Williams 82
- Assembly: Wm82.a2 (v2.0)
- Annotation: Wm82.a2.v1
- Source: Phytozome (JGI)
- Website: https://phytozome.jgi.doe.gov/
- Reference file: Gmax_275_v2.0.fa
- Chromosomes: 20
- Sequence records: 1190
- Genome size: 978,495,272 bp

## Reference Validation

The reference initially obtained from the W11
in-class exercise contained 978,491,270 bp.

Its sequence names and lengths did not fully match
the reference index provided for Assignment 2.

The reference genome was therefore downloaded
from Phytozome.

All 1190 sequence names and lengths matched the
assignment FASTA index. This confirmed structural
compatibility, but not nucleotide-level identity.

## Indexing

SAMtools v1.25:

    samtools faidx refgenome/Gmax_275_v2.0.fa

BWA v0.7.19-r1273:

    bwa index refgenome/Gmax_275_v2.0.fa

Both indexing commands completed successfully.

## Checksum

The SHA256 checksum is recorded in:

    docs/reference_sha256.txt

The checksum verification returned OK.

## Annotation Files

Matching annotation files were downloaded
from Phytozome for optional functional annotation.

- GFF3 gene annotation
- CDS sequences
- Protein sequences

## Conclusion

The Phytozome reference was selected for all
subsequent alignment and variant calling steps.

Reference and index files are excluded from Git
because of their large size.
