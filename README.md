# Automated Variant Calling Pipeline

**BVG-7003 — Assignment 2**

Université Laval

## 1. Project Overview

This project implements an automated and reproducible
bioinformatics pipeline to identify genetic variants
from raw single-end sequencing reads.

The pipeline integrates quality control, barcode-based
demultiplexing, adapter trimming, reference genome
alignment, joint variant calling, variant filtering,
genotype validation, and optional functional annotation.

The workflow was developed and evaluated using the
soybean sequencing dataset provided in the BVG-7003
course.


## Technical Documentation

Detailed methodology, parameter justification,
errors, warnings, and troubleshooting information
are available in the [Project Wiki](https://github.com/Kubrabudaktek/BVG7003-Assignment2/wiki).

A copy of the wiki pages is also included in this
repository in [docs/wiki/](docs/wiki/Home.md), so the
documentation is available after `git clone`.

## 2. Pipeline Workflow

```mermaid
flowchart TD
    A[Raw FASTQ] --> B[FastQC]
    B --> C[Sabre demultiplexing]
    C --> D[Phred conversion if required]
    D --> E[Cutadapt trimming]
    E --> F[FastQC and MultiQC]
    E --> G[BWA-MEM alignment]
    G --> H[SAMtools sorting and indexing]
    H --> I[BCFtools mpileup]
    I --> J[BCFtools joint variant calling]
    J --> K[Variant normalization]
    K --> L[Site-level filtering]
    L --> M[Genotype masking]
    M --> N[Allele statistics recalculation]
    N --> O[Final filtered VCF]
    O --> P[VCF validation]
    P --> Q[Optional SnpEff annotation]
    Q --> R[Annotated VCF]
```

## 3. Software Requirements

| Software | Version | Function |
|---|---|---|
| Python | 3.11.18 | Data processing and validation |
| FastQC | 0.13.0 | Sequence quality control |
| MultiQC | 1.35 | Combined quality reports |
| Sabre | 1.000 | Barcode demultiplexing |
| Cutadapt | 5.2 | Adapter and quality trimming |
| BWA | 0.7.19 | Reference genome alignment |
| SAMtools | 1.25 | BAM processing |
| BCFtools | 1.25 | Variant calling and filtering |
| HTSlib | 1.25 | Genomic file processing |
| SnpEff | 5.4c | Functional annotation |
| OpenJDK | 27.0.1.1 | SnpEff runtime |

The workflow was tested on macOS with an Apple Silicon
ARM64 processor and 16 GB of RAM.

## 4. Installation

### 4.1. Main Conda environment

Clone the repository and create the main environment.

```bash
git clone https://github.com/Kubrabudaktek/BVG7003-Assignment2.git
cd BVG7003-Assignment2

conda env create -f environment.yml
conda activate varcall
```

### 4.2. Sabre installation

Sabre was compiled from source using a C compiler
and zlib.

On macOS, the Xcode Command Line Tools may be required.

```bash
git clone https://github.com/najoshi/sabre.git
cd sabre

git checkout 039a55e500ba07b7e6432ea6ec2ddcfb3471d949

make

cp sabre "$CONDA_PREFIX/bin/"

cd ..

sabre --version
```

If the compiler cannot locate zlib, its include and
library paths must be configured for the local system.

The source commit, executable architecture, and binary
SHA256 checksum are recorded in:

[Sabre build information](docs/environments/sabre_build.txt)

### 4.3. Optional annotation environment

```bash
conda env create -f environment_annotation.yml
```

SnpEff is maintained in a separate environment to
isolate its Java dependencies.

The exact Conda package records for the tested ARM64
system are available in `docs/environments/`.

Fresh installation from the provided environment files
has not yet been independently tested.

## 5. Input Files

The pipeline requires three input files:

1. Raw single-end FASTQ file, compressed or uncompressed.
2. A two-column barcode file.
3. Reference genome in FASTA format.

The barcode file must contain the barcode sequence
followed by its corresponding sample filename.

Example:

```text
ACGTACGTACGTA sample01.fq
TGCATGCATGCAT sample02.fq
```

The sample names are obtained dynamically from the
barcode file and are not hardcoded in the pipeline.

### Barcode file format conversion

The second column must contain a sample filename ending
in `.fq` or `.fastq`.

If the original barcode file contains sample names
without extensions (e.g. `CTGACCGAACGAT BC09`), convert
the file before running the pipeline.

General example:

```bash
awk 'NF==2 {print $1"\t"$2".fq"}' original_barcodes.txt \
    > formatted_barcodes.txt
```

For the BVG-7003 workshop barcode file:

```bash
mkdir -p data

awk 'NF==2 {print $1"\tFC20150701_1_"$2".fq"}' \
    barcodes_FC20150701_1 > data/FC20150701_1.txt
```

This produces sample filenames such as
`FC20150701_1_BC09.fq`.

The resulting sample identifier in the VCF is
`FC20150701_1_BC09`.

These commands assume a headerless, two-column input
file containing sample names without extensions.
Use a different output filename to preserve the
original barcode file.

### Additional input requirements

The barcode table must not contain a header row.

For a headerless file containing sample names in the
first column and barcode sequences in the second column:

```bash
awk 'NF==2 {print $2"\t"$1".fq"}' \
    original_barcodes.txt > formatted_barcodes.txt
```

This example assumes sample names have no file extension.

Reference index files are generated next to the FASTA
file. The reference directory must be writable if
indexes need to be created or updated. Alternatively,
provide a reference with valid and current indexes.

### Test dataset

| File | Description |
|---|---|
| FC20150701_1.fq.gz | Raw Ion Torrent sequencing reads |
| FC20150701_1.txt | Barcode information for 48 samples |
| Gmax_275_v2.0.fa | Soybean reference genome |

Reference assembly: Glycine max Wm82.a2.v1.

The raw sequencing dataset and reference genome are
not distributed in this repository. Users must obtain
these files separately from the course materials or
an authorized source.

The reference genome checksum is recorded in
`docs/reference_sha256.txt`.

## 6. Usage

Run the following commands from the repository directory,
inside the activated `varcall` environment
(`conda activate varcall`). All required programs must be
available in this environment.

```bash
chmod +x pipeline.sh

./pipeline.sh --help
```

### Quick test with the example files

The small synthetic files in `examples/input/` can be used
to test the core pipeline with a known synthetic SNP
(two samples, 24 reads, 300-base reference):

```bash
./pipeline.sh \
    --reads examples/input/example_reads.fastq \
    --barcodes examples/input/example_barcodes.txt \
    --reference examples/input/example_reference.fa \
    --output results/example_test \
    --threads 2
```

The expected result is `Pipeline completed successfully`
and one filtered SNP, `synthetic_reference:70 C>T`, with
GT 0/0 in sample01 and 1/1 in sample02. The test was successfully completed on November 29, 2026,
on macOS ARM64 using BCFtools 1.25.
See [example input documentation](examples/input/README.md).

### Standard variant calling

```bash
./pipeline.sh \
    --reads data/FC20150701_1.fq.gz \
    --barcodes data/FC20150701_1.txt \
    --reference refgenome/Gmax_275_v2.0.fa \
    --output results/standard_run \
    --threads 4 \
    --phred 33 \
    --mismatch 1
```

The output directory must not already exist.

### Running the pipeline with your own dataset

The pipeline is not restricted to the soybean dataset.
Prepare compatible barcoded single-end FASTQ reads,
a two-column barcode table and the appropriate reference
genome for diploid variant calling.

```bash
./pipeline.sh \
    --reads data/my_reads.fastq.gz \
    --barcodes data/my_barcodes.txt \
    --reference refgenome/my_reference.fa \
    --output results/my_analysis \
    --threads 4 \
    --phred 33 \
    --mismatch 0 \
    --adapter MY_ADAPTER_SEQUENCE \
    --min-length 50 \
    --trim-quality 20
```

Replace the example paths and MY_ADAPTER_SEQUENCE
with the actual inputs and adapter sequence.

Select the quality encoding, barcode mismatch tolerance
and trimming parameters appropriate for your data.
Use a new output directory for every run.

The pipeline obtains sample identifiers dynamically
from the barcode table. No source code changes are
required for compatible input datasets.

The read-group platform label is fixed to IONTORRENT,
and the variant filtering thresholds are fixed in the
current implementation.

### Alternative Phred encoding

The pipeline also supports Phred+64 input.

```bash
./pipeline.sh \
    --reads data/FC20150701_1.fq.gz \
    --barcodes data/FC20150701_1.txt \
    --reference refgenome/Gmax_275_v2.0.fa \
    --output results/standard_phred64 \
    --threads 4 \
    --phred 64 \
    --mismatch 1
```

Phred+64 qualities are converted to Phred+33 before
quality trimming and alignment.

Incorrect Phred encoding may produce misleading
quality scores, excessive read loss or unreliable
variant calls without necessarily causing an error.

Inspect the raw FastQC report and sequencing metadata
before selecting the encoding. FastQC cannot always
distinguish encodings with overlapping ASCII ranges.

### Functional annotation

A compatible SnpEff database must be prepared before
running the optional annotation module.

```bash
./pipeline.sh \
    --reads data/FC20150701_1.fq.gz \
    --barcodes data/FC20150701_1.txt \
    --reference refgenome/Gmax_275_v2.0.fa \
    --output results/annotation_run \
    --threads 4 \
    --phred 33 \
    --mismatch 1 \
    --snpeff-db Gmax_Wm82_a2_v1 \
    --snpeff-config refgenome/snpeff/snpEff.config \
    --snpeff-data refgenome/snpeff/data
```

## 7. Configurable Parameters

| Parameter | Default | Description |
|---|---|---|
| --threads | 4 | Number of threads for supported steps |
| --phred | 33 | Input quality encoding |
| --mismatch | 1 | Maximum barcode mismatches |
| --adapter | AGATCGGAAGAGCGGG | Adapter sequence |
| --min-length | 50 | Minimum retained read length |
| --trim-quality | 20 | Quality trimming threshold |
| --snpeff-db | None | Optional annotation database |
| --snpeff-config | None | SnpEff configuration file |
| --snpeff-data | None | SnpEff data directory |
| --snpeff-env | varcall_annotation | Annotation environment |

Input and output paths are provided by the user.
The pipeline resolves paths dynamically and does not
require machine-specific input paths.

## 8. Methodology

### 8.1. Raw sequence quality control

FastQC was used to examine sequence quality, adapter
content, read length, nucleotide composition, and
overrepresented sequences.

### 8.2. Demultiplexing

Sabre was used to separate sequencing reads according
to their barcode sequences.

Exact matching and one-mismatch matching were
evaluated. One mismatch was selected after confirming
that barcode matching neighborhoods did not overlap.

Reads with unrecognized barcodes were excluded from
downstream sample analyses.

### 8.3. Adapter and quality trimming

Cutadapt was used to remove adapter sequences and
low-quality read ends.

Parameters:

- Adapter: AGATCGGAAGAGCGGG
- Minimum adapter overlap: 5 bases
- Maximum adapter error rate: 0.1
- Quality threshold: 20
- Minimum retained length: 50 bases

FastQC and MultiQC were used to evaluate read quality
after trimming.

### 8.4. Reference genome alignment

Reads were aligned to the soybean reference genome
using BWA-MEM.

Sample-specific read groups were assigned during
alignment. BAM files were sorted, indexed, and checked
using SAMtools.

### 8.5. Variant calling

Joint variant calling was performed using BCFtools
mpileup and the multiallelic variant caller.

The analysis assumed diploid samples.

Minimum mapping quality: 20.

Minimum base quality: 20.

Maximum base quality: 30.

Maximum pileup depth per input file: 250.

### 8.6. Variant normalization and filtering

Variants were normalized against the reference genome.
Reference allele mismatches were treated as errors.

The following filtering thresholds were applied:

| Criterion | Threshold |
|---|---|
| Site QUAL | >= 20 |
| Site depth | >= 3 |
| Genotype depth | >= 3 |
| Genotype quality | >= 20 |
| Depth supporting each called ALT allele | >= 2 |
| Alternative allele count after masking | > 0 |

Low-confidence genotypes were converted to missing
genotypes rather than removing the entire variant site.

Allele count, allele number, allele frequency,
number of called samples, and missing genotype
frequency were recalculated after genotype masking.

Sites without a supported alternative allele were
removed.

These filtering thresholds are fixed in the current
pipeline implementation.

### 8.7. Functional annotation

SnpEff was used to predict the functional effects
of the filtered variants.

A custom database was constructed using the
Wm82.a2.v1 reference genome and its corresponding
GFF3, CDS, and protein annotation files.

Transcript identifiers were harmonized without
modifying the original nucleotide or protein sequences.

## 9. Main Analysis Results

The primary analysis used Phred+33 encoding.

| Metric | Result |
|---|---:|
| Raw sequencing reads | 250,000 |
| Samples | 48 |
| Assigned reads | 110,139 |
| Unassigned reads | 139,861 |
| Retained reads after trimming | 104,207 |
| Mapped reads | 100,988 |
| Mapping rate | 96.91% |
| Raw variant records | 8,395 |
| Normalized variant records | 8,395 |
| Site-filtered variant records | 1,562 |
| Final filtered variant records | 123 |
| SNP records | 113 |
| Indel records | 10 |
| Ts/Tv ratio | 2.42 |
| Called genotypes | 1,228 |
| Missing genotypes | 4,676 |
| Missing genotype frequency | 79.20% |
| Final VCF validation errors | 0 |

The high mapping rate indicates that most retained
reads aligned to the reference genome.

However, genomic coverage was sparse. Consequently,
many sample-specific genotypes remained missing.

No additional missingness or minor allele frequency
threshold was applied because of the sparse coverage
of the course dataset.

Most retained sites (116 of 123; 94.3%) have an
alternative allele frequency of 1 (AF = 1), with all
called genotypes being homozygous for the alternative
allele.

These sites may primarily represent differences between
the sequenced lines and the Williams 82 reference genome
rather than polymorphisms among the samples.

However, only 12 of these sites have called genotypes
in all 48 samples. Therefore, the high level of missing
genotype data prevents a definitive conclusion about
allele fixation across the entire sample set.

## 10. Phred Encoding Sensitivity Analysis

The FASTQ quality character distribution raised
uncertainty about the original quality encoding.

Therefore, the complete analysis was performed
manually under both Phred+33 and Phred+64 assumptions.

| Metric | Phred+33 | Phred+64 |
|---|---:|---:|
| Samples | 48 | 48 |
| Retained reads | 104,207 | 98,792 |
| Mapped reads | 100,988 | 96,118 |
| Mapping rate | 96.91% | 97.29% |
| Raw variants | 8,395 | 5,146 |
| Site-filtered variants | 1,562 | 1,248 |
| Final variants | 123 | 119 |
| SNPs | 113 | 111 |
| Indels | 10 | 8 |
| Ts/Tv | 2.42 | 2.26 |
| Called genotypes | 1,228 | 1,052 |
| Missing genotype frequency | 79.20% | 81.58% |
| Validation errors | 0 | 0 |

After decomposition and normalization of alternative
alleles:

- Phred+33: 124 distinct alternative alleles.
- Phred+64: 120 distinct alternative alleles.
- Shared alternative alleles: 107.
- Unique to Phred+33: 17.
- Unique to Phred+64: 13.
- Jaccard similarity: 78.10%.

Among 5,136 shared allele-sample combinations,
1,015 had comparable genotype calls in both analyses.

All 1,015 comparable genotype calls were concordant.

This agreement is conditional on genotype availability
and does not represent complete genotype concordance
across the dataset.

Phred+33 was retained as the primary analysis based on
the conventional encoding used for modern sequencing
data. However, the original encoding was not
independently confirmed.

## 11. Functional Annotation Results

Each variant record was classified according to its
highest predicted functional impact.

| Impact | Phred+33 | Phred+64 |
|---|---:|---:|
| HIGH | 1 | 1 |
| MODERATE | 7 | 7 |
| LOW | 1 | 1 |
| MODIFIER | 114 | 110 |
| Unannotated | 0 | 0 |

Both analyses contained seven missense variants,
one synonymous variant, and one predicted frameshift
variant.

Eight HIGH, MODERATE, or LOW variant-transcript
annotations were shared between the two analyses.

### Predicted frameshift variant

| Feature | Result |
|---|---|
| Chromosome | Chr13 |
| Position | 7358993 |
| Reference allele | TG |
| Alternative allele | T |
| Gene | Glyma.13G028200 |
| Predicted consequence | Frameshift variant |
| Impact | HIGH |

This variant was detected under both encoding
assumptions.

However, its transcript model contains a missing
start codon warning. The predicted functional effect
should therefore be interpreted cautiously.

### Annotation database validation

The custom SnpEff database contained 88,647 transcript
identifiers.

| Validation | Result |
|---|---:|
| CDS sequences successfully checked | 72,041 |
| Empty CDS warnings | 16,606 |
| CDS sequence errors reported | 0 |
| Protein sequences successfully checked | 88,647 |
| Protein sequence errors reported | 0 |

Protein sequence validation was complete, whereas CDS
validation was incomplete.

Thirty-two Phred+33 variant records and thirty
Phred+64 variant records were linked to transcripts
reported as having empty CDS.

None of the reported HIGH, MODERATE, or LOW
variant-transcript annotations directly involved
these empty-CDS transcript identifiers.

Nevertheless, this limitation and other transcript
model warnings must be considered when interpreting
the predicted functional consequences.

## 12. Reproducibility Validation

The workflow was first executed step by step and
subsequently implemented as a single automated
Bash pipeline.

An end-to-end automated run using Phred+33 was
completed successfully on November 29, 2026.

The manual and automated analyses produced
identical results.

| Validation | Result |
|---|---|
| Filtered VCF records | Identical |
| Sample identity and order | Identical |
| Annotated VCF records | Identical |
| Final VCF validation | PASS |
| Annotation integrity validation | PASS |

VCF data records were compared independently of
header metadata such as file paths and execution
timestamps.

The automated Phred+33 pipeline reproduced all
123 filtered variant records and their genotype
and annotation information.

Validation evidence:

- [Reproducibility report](docs/validation/reproducibility_report.txt)
- [VCF validation log](docs/validation/vcf_validation.log)


### Second-dataset validation

The core pipeline was successfully tested with an
independent synthetic input dataset on November 29, 2026.

| Metric | Expected | Observed |
|---|---|---|
| Reference length | 300 bp | 300 bp |
| Samples | 2 | 2 |
| Input reads | 24 | 24 |
| Raw variants | 1 | 1 |
| Filtered variants | 1 | 1 |
| Variant | Position 70 C>T | Position 70 C>T |
| sample01 genotype | 0/0 | 0/0 |
| sample02 genotype | 1/1 | 1/1 |
| Validation errors | 0 | 0 |

Both genotypes had DP=12 and GQ=32.

This test demonstrates flexibility across different
input files, reference sequences and sample counts
without modifying the pipeline logic.

Functional annotation was not requested for this test.

### Error-handling validation

Additional tests were completed on November 30, 2026,
using the synthetic example dataset on macOS ARM64.

| Test | Observed result |
|---|---|
| Standard synthetic analysis | 1 SNP; expected genotypes; 0 validation errors |
| Minimum read length set to 1000 bp | Explicit error after trimming; pipeline stopped |
| Reference-matching sample only | 0 variants; explicit warning; successful completion |

These tests confirm the post-trimming read count
check and zero-variant warning without changing
the expected synthetic variant result.

## 13. Output Files

The pipeline generates the following directories:

| Directory | Contents |
|---|---|
| qc/ | FastQC and MultiQC reports |
| demultiplexed/ | Sample-specific FASTQ files |
| converted/ | Converted Phred qualities if required |
| trimmed/ | Trimmed FASTQ files |
| alignment/ | Sorted BAM files and alignment statistics |
| variants/ | Intermediate and final VCF files |
| annotation/ | Optional annotated VCF and reports |
| logs/ | Analysis parameters and processing logs |

The main filtered VCF is available at:

`variants/filtered_variants.vcf.gz`

The optional annotated VCF is available at:

`annotation/annotated_variants.vcf.gz`

### Submitted example outputs

- [Filtered VCF](examples/output/filtered_variants.vcf)
- [Compressed filtered VCF](examples/output/filtered_variants.vcf.gz)
- [Annotated VCF](examples/output/annotated_variants.vcf.gz)
- [Mapping summary](docs/results/mapping_summary.tsv)
- [Filtered variant statistics](docs/results/filtered_variant_stats.txt)
- [SnpEff annotation report](docs/results/snpeff_summary.html)

The compressed VCF files are accompanied by CSI
index files.

### Understanding the VCF output

For the meaning of the main VCF fields
(CHROM, POS, REF, ALT, GT, DP, AD, GQ and QUAL), see
[Important VCF Fields](docs/wiki/06-Variant-Calling.md#important-vcf-fields).

For population-level allele statistics
(AC, AN, AF, NS and F_MISSING), see
[Recalculate Allele Statistics](docs/wiki/07-Variant-Filtering.md#step-4-recalculate-allele-statistics).

## 14. Log Files

Every run writes its logs to `<output>/logs/`.
The main log, `logs/pipeline.log`, contains everything
after logging starts: the start time, a `STEP n` line
when each step starts, validation results and a final
summary. Many failures produce an `ERROR:` message;
inspect the last step and its tool-specific log. Early
input checks can fail before the log is created.

| Step | Log file | Contents |
|---|---|---|
| All | `logs/pipeline.log` | Complete run record, step progress, errors |
| All | `logs/parameters.txt` | Input paths and all thresholds used |
| All | `logs/software_versions.txt` | Versions of the programs used |
| 1 Raw QC | `logs/fastqc_raw.log` | FastQC messages for the raw FASTQ |
| 2 Reference | `logs/reference_bwa.log` | BWA indexing (only when indexes are rebuilt) |
| 3 Demultiplexing | `logs/sabre.log` | Reads per barcode and unassigned reads |
| 4 Trimming | `logs/cutadapt/<sample>.log` and `.cutadapt.json` | Reads with adapters, reads too short, reads and bases kept |
| 5 Post-trimming QC | `logs/fastqc_trimmed.log`, `logs/multiqc.log` | FastQC and MultiQC messages |
| 6 Alignment | `logs/bwa/<sample>.log`, `logs/samtools/<sample>.sort.log` | Alignment and sorting messages |
| 6 Alignment | `alignment/mapping_summary.tsv`, `alignment/stats/` | Mapped reads, MAPQ counts, flagstat |
| 7 Variant calling | `logs/bcftools/mpileup.log`, `logs/bcftools/call.log` | Pileup and calling messages |
| 8 Normalization | `logs/bcftools/normalization.log` | Realigned records, REF mismatches |
| 10 Genotype masking | `logs/bcftools/genotype_masking.log` | Number of masked genotypes by reason |
| 12 Validation | `logs/bcftools/validation.log` | Final VCF checks and error count |
| 13 Annotation | `logs/snpeff/annotation.log` | SnpEff messages and warnings |

The complete logs of the submitted automated run are
available in [examples/output/logs/](examples/output/logs/).
Local paths in the submitted log copies are redacted
for public sharing; the original run logs are retained
locally.

## 15. Troubleshooting

First look at the last lines of the main log:

```bash
tail -n 30 results/example_test/logs/pipeline.log
```

The last `STEP n` line shows which step failed, and the
corresponding log file in the table above gives the
detailed message.

| Message or symptom | Cause | Solution |
|---|---|---|
| `ERROR: Required software not found: <tool>` | Environment not active or Sabre not installed | `conda activate varcall`; install Sabre (section 4.2) |
| `ERROR: Missing helper script: <name>` | `scripts/` directory missing or moved | Run `pipeline.sh` from a complete clone of the repository |
| `ERROR: FASTQ file not found or empty` (also barcode or reference) | Wrong path | Check the path relative to the current directory |
| `ERROR: Output directory already exists` | Protection against overwriting | Choose a new `--output` name |
| `ERROR: Missing value for --<option>` / `Unknown argument` | Command line typing error | Check the options with `./pipeline.sh --help` |
| `Invalid barcode row`, `Invalid barcode`, `Invalid sample filename` | Malformed barcode file | Two columns per line: barcode and `name.fq` |
| `Duplicate barcode` / `Invalid or duplicate sample` | Repeated entries in the barcode file | Make barcodes and sample names unique (`unknown` is reserved) |
| `Ambiguous barcode pair` | Overlapping barcode matching neighborhoods | Try `--mismatch 0`; prefix-overlapping barcodes remain unsupported |
| `ERROR: No demultiplexed reads for <sample>` | No read matched this barcode | Check barcode sequence and orientation in `logs/sabre.log` |
| `Invalid Phred+64 quality character` | Incorrect encoding assumption or invalid input | Check the original FASTQ encoding and validity |
| Many reads discarded in `logs/cutadapt/` | Adapter or minimum length not suitable | Review `--adapter` and `--min-length` |
| Low mapping rate in `mapping_summary.tsv` | Wrong reference or poor trimming | Check reference identity (`docs/reference_sha256.txt`) |
| `bcftools norm` stops with a REF mismatch | VCF and reference FASTA do not match | Use the same reference for alignment and calling |
| Validation errors in `validation.log` | Filtering or allele statistics inconsistent | Inspect the listed positions; rerun in a new directory |
| `diff` output after STEP 12 | Sample names differ between barcode file and VCF | Check read groups and the barcode file |
| `SnpEff database not found` | Database not built or wrong `--snpeff-data` | Build the database (wiki page 09) |
| Java memory error in `logs/snpeff/annotation.log` | Not enough RAM for `-Xmx8g` | Close other programs or use a computer with more memory |
| `ERROR: Pipeline failed at line N` | A command returned an error | Open `pipeline.sh` at line N to find the command, then read its log |

Additional input and quality-control checks:

| Message or symptom | Cause | Solution |
|---|---|---|
| No reads remaining after trimming | All reads were discarded | Check Phred encoding, adapter, quality and length thresholds |
| No variants passed the final filters | No supported variants or insufficient coverage | Inspect mapping statistics, coverage and filtering results |
| Reference indexing permission denied | Reference directory is not writable | Copy the reference to a writable directory or provide valid indexes |
| Unexpected quality scores | Possible incorrect Phred encoding | Check FastQC and original sequencing metadata |
| Barcode table contains a header or reversed columns | Unsupported input layout | Remove the header and convert to the required two-column format |

Samples with no reads after demultiplexing or trimming
cause the pipeline to stop. Samples are not silently
excluded. If a sample genuinely has no usable data,
document its exclusion, update the barcode table and
rerun using a new output directory.

A valid VCF containing zero variants is not automatically
an error. The pipeline reports an explicit warning.

Warnings that do not stop the pipeline:

- FastQC warnings on base composition and overrepresented
  sequences may reflect non-random GBS representation;
  inspect the actual reports and possible technical causes.
- BCFtools may print a deprecation warning for `-f GQ`
  (newer syntax: `-a GQ`); the GQ field is still written.
- High genotype missingness is expected with sparse
  coverage and is reported in `F_MISSING`.

More detailed troubleshooting for each step is given in
the wiki ([docs/wiki/](docs/wiki/Home.md)).

## 16. Repository Structure

```text
BVG7003-Assignment2/
├── README.md
├── pipeline.sh
├── environment.yml
├── environment_annotation.yml
├── .gitignore
├── scripts/
│   ├── convert_phred64.py
│   ├── mask_genotypes.py
│   ├── validate_vcf.py
│   └── prepare_snpeff_ids.py
├── docs/
│   ├── 01_reference_preparation.md   Reference download and validation
│   ├── 02_raw_quality_control.md     Raw FastQC interpretation
│   ├── wiki/                         Copy of the project wiki (step-by-step documentation)
│   ├── environments/                 Exact package lists, Sabre build record
│   ├── validation/                   Reproducibility and VCF validation reports
│   ├── results/                      Statistics and reports of the course dataset run
│   ├── qc/                           FastQC and MultiQC reports
│   └── reference_sha256.txt          Reference genome checksum
├── logs/
│   └── 01_raw_fastqc.log         Manual raw FastQC log
└── examples/
    ├── input/                        Small synthetic test files (format examples)
    └── output/                       Final VCFs of the course dataset
        └── logs/                     Complete logs of the automated run
```

Raw sequencing data, reference genome files, large
alignment files, and generated analysis directories
are excluded from version control.

## 17. Limitations

- The workflow is designed for barcoded single-end
  sequencing data and diploid samples.
- The original FASTQ quality encoding was uncertain.
- Barcode matching neighborhoods must not overlap.
  The mismatch distance over the shared prefix must
  exceed twice the allowed number of mismatches.
  Variable-length barcodes where one is a prefix of
  another are unsupported even with --mismatch 0.
- Incorrect quality encoding cannot always be
  detected automatically.
- Reference indexing requires write access when
  indexes are missing or outdated.
- Sparse genomic coverage resulted in a high
  proportion of missing genotypes.
- Site and genotype filtering thresholds were
  selected for this dataset and are not necessarily
  optimal for all sequencing experiments.
- Genotype masking requires alternative allele
  support but does not explicitly require reference
  allele support for heterozygous calls.
- Some SnpEff transcript models generated CDS,
  start codon, or stop codon warnings.
- Functional consequences are computational
  predictions rather than experimentally validated
  biological effects.
- The optional annotation module requires a
  previously prepared compatible SnpEff database.
- The automated Phred+33 workflow was validated
  end to end. The Phred+64 analysis was completed
  manually, but its automated execution was not
  independently tested.
- The core pipeline was successfully validated using a second,
  synthetic dataset containing a known SNP.
  Fresh installation and cross-platform portability
  remain untested.
- The separate coverage and sensitivity comparison
  analyses are not automatically generated by the
  main pipeline.
- SnpEff annotation can require substantial memory.
  The current implementation uses a maximum Java
  heap size of 8 GB.

## 18. Conclusion

The developed pipeline successfully integrates
the main steps required to transform raw sequencing
reads into a filtered and interpretable VCF file.

The primary analysis identified 123 filtered
variant records across 48 soybean samples.

The complete agreement between the manual and
automated Phred+33 analyses demonstrates
reproducibility under the tested conditions.

The additional sensitivity and functional annotation
analyses provide further information about the
robustness and potential biological consequences
of the identified variants.

## 19. References and Software Documentation

- BVG-7003 course materials, Week 11.
- [Fast-GBS v2](https://github.com/jlaroche/Fast-GBS_V2)
- [FastQC](https://www.bioinformatics.babraham.ac.uk/projects/fastqc/)
- [MultiQC](https://multiqc.info/)
- [Sabre](https://github.com/najoshi/sabre)
- [Cutadapt](https://cutadapt.readthedocs.io/)
- [BWA](https://github.com/lh3/bwa)
- [SAMtools](https://www.htslib.org/)
- [BCFtools](https://samtools.github.io/bcftools/bcftools.html)
- [SnpEff](https://pcingola.github.io/SnpEff/)
- [Phytozome](https://phytozome-next.jgi.doe.gov/)
