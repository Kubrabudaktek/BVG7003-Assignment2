# Example Input Files

These small synthetic files illustrate the expected
FASTQ, barcode table, and reference FASTA formats,
and allow a quick test of the installation.

| File | Content |
|---|---|
| example_reads.fastq | 24 single-end reads (12 per sample, Phred+33), each starting with a 13-base barcode and ending with the adapter |
| example_barcodes.txt | Two barcodes, two samples (sample01, sample02) |
| example_reference.fa | One 300-base synthetic reference sequence |

The reads of sample02 carry one homozygous SNP
(C>T at position 70 of `synthetic_reference`);
the reads of sample01 match the reference.

Test command (from the repository directory, inside the
activated `varcall` environment):

```bash
./pipeline.sh \
    --reads examples/input/example_reads.fastq \
    --barcodes examples/input/example_barcodes.txt \
    --reference examples/input/example_reference.fa \
    --output results/example_test \
    --threads 2
```

Expected result: 2 samples, 24 reads assigned and aligned,
one raw and one filtered variant (`synthetic_reference:70 C>T`,
genotype 0/0 in sample01 and 1/1 in sample02). Each sample
has 12 reads spanning the SNP before processing. Actual DP
and GQ depend on the processing and calling results.

End-to-end validation was successfully completed on
November 29, 2026, on macOS ARM64 with BCFtools 1.25.

Observed result: one filtered SNP at position 70 (C>T),
sample01 GT=0/0, sample02 GT=1/1, DP=12 and GQ=32
for both samples, with zero VCF validation errors.

The files do not contain experimental sequencing data.
The submitted VCF files in `examples/output/` were
generated from the BVG-7003 course test dataset,
not from these synthetic examples.
