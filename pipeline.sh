#!/usr/bin/env bash

# BVG-7003 Assignment 2
# Automated single-end variant calling pipeline.
# Process raw FASTQ reads and produce a filtered VCF.
#
# Workflow overview (each STEP is labelled below and in logs/pipeline.log):
#   Input checks -> STEP 1 raw QC (FastQC) -> STEP 2 reference indexing
#   -> STEP 3 demultiplexing (Sabre) -> STEP 4 optional Phred+64 conversion
#   and trimming (Cutadapt) -> STEP 5 post-trimming QC (FastQC, MultiQC)
#   -> STEP 6 alignment (BWA-MEM, SAMtools) -> STEP 7 joint variant calling
#   (BCFtools) -> STEP 8 normalization -> STEP 9 site filtering
#   -> STEP 10 genotype masking -> STEP 11 allele statistics
#   -> STEP 12 VCF validation -> STEP 13 optional annotation (SnpEff).
#
# Usage: bash pipeline.sh --help

# Strict mode: stop on any failed command (-e), on undefined variables (-u)
# and on a failure inside a pipe (pipefail). These settings reduce the
# risk of continuing after a failed command; explicit checks are also used.
set -euo pipefail

# Use the C locale so that sorting and decimal separators are identical on
# every computer (a comma decimal separator affected numeric summaries
# during development).
export LC_ALL=C

# Directory containing this script. Helper scripts are located relative to
# it, so the repository can be cloned anywhere and run without changes.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Default parameters
# Input paths are empty and must be supplied by the user; nothing about the
# test dataset (file names, sample names, sample number) is hardcoded.
READS=""
BARCODES=""
REFERENCE=""
OUTPUT=""
THREADS=4
PHRED=33
MISMATCH=1
# Adapter identified among the overrepresented sequences of the raw FastQC
# report of the course dataset; it can be changed with --adapter.
ADAPTER="AGATCGGAAGAGCGGG"
MIN_LENGTH=50
TRIM_QUALITY=20

# Optional SnpEff annotation settings. Annotation runs only when a database
# is supplied, so the core pipeline does not depend on SnpEff.
SNPEFF_DB=""
SNPEFF_CONFIG=""
SNPEFF_DATA=""
SNPEFF_ENV="varcall_annotation"

# Print the help message (also shown with --help or -h).
usage() {
    cat <<'EOF'
Usage:
  bash pipeline.sh \
    --reads FASTQ \
    --barcodes BARCODE_FILE \
    --reference REFERENCE_FASTA \
    --output OUTPUT_DIRECTORY [options]

Required arguments:
  --reads          Raw single-end FASTQ file
  --barcodes       Two-column barcode file
  --reference      Reference genome FASTA
  --output         New output directory

Optional arguments:
  --threads        Number of threads (default: 4)
  --phred          Quality encoding: 33 or 64 (default: 33)
  --mismatch       Barcode mismatches: 0 or 1 (default: 1)
  --adapter        Adapter sequence
  --min-length     Minimum read length (default: 50)
  --trim-quality   Minimum trimming quality (default: 20)

Optional annotation:
  --snpeff-db      SnpEff database identifier
  --snpeff-config  SnpEff configuration file
  --snpeff-data    SnpEff data directory
  --snpeff-env     Conda annotation environment

  --help           Display this message
EOF
}

# Print an error message to standard error and stop the pipeline.
# All messages start with "ERROR:" so they are easy to find in the log.
fail() {
    echo "ERROR: $*" >&2
    exit 1
}

# Parse command-line arguments.
# Every option expects a value; a missing value (or another option in its
# place) stops the pipeline instead of silently using a wrong setting.
while [[ $# -gt 0 ]]; do
    case "$1" in
        --help|-h)
            usage
            exit 0
            ;;
        --reads|--barcodes|--reference|--output|\
        --threads|--phred|--mismatch|--adapter|\
        --min-length|--trim-quality|--snpeff-db|\
        --snpeff-config|--snpeff-data|--snpeff-env)

            [[ $# -ge 2 && "$2" != --* ]] ||
                fail "Missing value for $1"

            case "$1" in
                --reads) READS="$2" ;;
                --barcodes) BARCODES="$2" ;;
                --reference) REFERENCE="$2" ;;
                --output) OUTPUT="$2" ;;
                --threads) THREADS="$2" ;;
                --phred) PHRED="$2" ;;
                --mismatch) MISMATCH="$2" ;;
                --adapter) ADAPTER="$2" ;;
                --min-length) MIN_LENGTH="$2" ;;
                --trim-quality) TRIM_QUALITY="$2" ;;
                --snpeff-db) SNPEFF_DB="$2" ;;
                --snpeff-config) SNPEFF_CONFIG="$2" ;;
                --snpeff-data) SNPEFF_DATA="$2" ;;
                --snpeff-env) SNPEFF_ENV="$2" ;;
            esac

            shift 2
            ;;
        *)
            fail "Unknown argument: $1"
            ;;
    esac
done

# Validate input arguments.
# Checks are done before any output is written, so a typing error costs
# seconds instead of a failed run. -s means "exists and is not empty".
[[ -s "$READS" ]] || fail "FASTQ file not found or empty"
[[ -s "$BARCODES" ]] || fail "Barcode file not found or empty"
[[ -s "$REFERENCE" ]] || fail "Reference file not found or empty"
[[ -n "$OUTPUT" ]] || fail "Output directory is required"
[[ "$PHRED" == 33 || "$PHRED" == 64 ]] ||
    fail "Phred encoding must be 33 or 64"

# Only 0 or 1 barcode mismatch is allowed: more mismatches increase the risk
# of assigning a read to the wrong sample.
[[ "$MISMATCH" == 0 || "$MISMATCH" == 1 ]] ||
    fail "Barcode mismatches must be 0 or 1"

# Numeric parameters must be positive integers (regular expression checks).
[[ "$THREADS" =~ ^[1-9][0-9]*$ ]] ||
    fail "Invalid thread count"

[[ "$MIN_LENGTH" =~ ^[1-9][0-9]*$ ]] ||
    fail "Invalid minimum read length"

[[ "$TRIM_QUALITY" =~ ^[0-9]+$ ]] ||
    fail "Invalid trimming quality"

# The adapter may only contain nucleotide characters.
[[ "$ADAPTER" =~ ^[ACGTNacgtn]+$ ]] ||
    fail "Invalid adapter sequence"

# Check software dependencies.
# All programs must be available in PATH (activate the "varcall" Conda
# environment first). Missing software is reported before analysis starts.
for tool in python fastqc multiqc sabre cutadapt \
            bwa samtools bcftools gzip; do

    command -v "$tool" >/dev/null 2>&1 ||
        fail "Required software not found: $tool"
done

# The helper scripts must be in the scripts/ directory next to pipeline.sh.
for helper in convert_phred64.py mask_genotypes.py validate_vcf.py; do
    [[ -s "$SCRIPT_DIR/scripts/$helper" ]] ||
        fail "Missing helper script: $helper"
done

# Resolve paths dynamically for portability.
# Users give relative paths (e.g. data/reads.fq.gz). They are converted to
# absolute paths here because the pipeline later moves into the output
# directory; Python is used because "realpath" differs between macOS and
# Linux.
absolute_path() {
    python -c \
        'import os,sys; print(os.path.abspath(sys.argv[1]))' "$1"
}

READS="$(absolute_path "$READS")"
BARCODES="$(absolute_path "$BARCODES")"
REFERENCE="$(absolute_path "$REFERENCE")"
OUTPUT="$(absolute_path "$OUTPUT")"

# Validate optional annotation configuration.
# If any SnpEff option is given, all of them must be valid and the database
# must already be built (snpEffectPredictor.bin exists). The SnpEff version
# is printed to confirm that the annotation environment works.
if [[ -n "$SNPEFF_DB" || -n "$SNPEFF_CONFIG" || -n "$SNPEFF_DATA" ]]; then

    [[ -n "$SNPEFF_DB" ]] ||
        fail "SnpEff database identifier is required"

    [[ -s "$SNPEFF_CONFIG" ]] ||
        fail "SnpEff configuration file not found"

    [[ -d "$SNPEFF_DATA" ]] ||
        fail "SnpEff data directory not found"

    SNPEFF_CONFIG="$(absolute_path "$SNPEFF_CONFIG")"
    SNPEFF_DATA="$(absolute_path "$SNPEFF_DATA")"

    [[ -s "$SNPEFF_DATA/$SNPEFF_DB/snpEffectPredictor.bin" ]] ||
        fail "SnpEff database not found"

    command -v conda >/dev/null 2>&1 ||
        fail "Conda not found"

    conda run -n "$SNPEFF_ENV" snpEff -version
fi

# Prevent accidental overwriting of previous analyses.
# Each run needs a new output directory, so earlier results are never mixed
# with new ones.
[[ ! -e "$OUTPUT" ]] ||
    fail "Output directory already exists: $OUTPUT"

mkdir -p "$OUTPUT"
cd "$OUTPUT"

# Create the output structure: one directory per analysis stage and one log
# directory per tool. All following paths are relative to the output
# directory.
mkdir -p \
    qc/raw qc/trimmed qc/multiqc \
    demultiplexed converted trimmed \
    alignment/stats variants annotation \
    logs/cutadapt logs/bwa logs/samtools \
    logs/bcftools logs/snpeff

# Copy everything printed on the screen (standard output and errors) into
# logs/pipeline.log, so a complete record of the run is always kept.
exec > >(tee -a logs/pipeline.log) 2>&1

# If a command fails, report the script line where the failure happened.
trap 'echo "ERROR: Pipeline failed at line $LINENO" >&2' ERR

echo "Pipeline started: $(date)"

# Record analysis parameters.
# All user-defined and fixed thresholds are written to logs/parameters.txt,
# so every result can be traced back to the exact settings used.
cat > logs/parameters.txt <<EOF
Reads=$READS
Barcodes=$BARCODES
Reference=$REFERENCE
Threads=$THREADS
Phred=$PHRED
Barcode_mismatch=$MISMATCH
Adapter=$ADAPTER
Minimum_length=$MIN_LENGTH
Trim_quality=$TRIM_QUALITY
Minimum_MAPQ=20
Minimum_base_quality=20
Maximum_base_quality=30
Ploidy=2
Minimum_site_QUAL=20
Minimum_site_DP=3
Minimum_genotype_DP=3
Minimum_genotype_GQ=20
Minimum_ALT_AD=2
EOF

# Record software versions.
# The current implementation records BWA and Sabre executable paths.
# Their tested versions are documented separately in the repository.
{
    python --version
    fastqc --version
    multiqc --version
    cutadapt --version
    samtools --version
    bcftools --version
    echo "BWA executable: $(command -v bwa)"
    echo "Sabre executable: $(command -v sabre)"
} > logs/software_versions.txt 2>&1

# Validate barcodes and prepare a portable Sabre input file.
# Sample names are read from the barcode file, never hardcoded. The script
# rejects malformed rows, invalid nucleotides, duplicate barcodes or samples,
# and barcode pairs that could be confused with the allowed mismatches.
# It writes demultiplexed/barcodes.txt (Sabre input) and samples.txt (the
# sample list used by all later steps).
python - "$BARCODES" "$MISMATCH" <<'PY'
import sys
import re
from itertools import combinations

source = sys.argv[1]
mismatch = int(sys.argv[2])

barcodes = {}
samples = set()

with open(source) as f:
    for number, line in enumerate(f, 1):
        # Ignore empty lines.
        if not line.strip():
            continue

        fields = line.split()

        # Each row must contain: barcode  sample_filename
        if len(fields) != 2:
            raise ValueError(f"Invalid barcode row: {number}")

        barcode, filename = fields
        barcode = barcode.upper()

        if not re.fullmatch(r"[ACGT]+", barcode):
            raise ValueError(f"Invalid barcode: {barcode}")

        # Sample filenames must be safe for file paths and end in .fq/.fastq.
        if not re.fullmatch(
            r"[A-Za-z0-9_-][A-Za-z0-9_.-]*\.(fq|fastq)",
            filename
        ):
            raise ValueError(f"Invalid sample filename: {filename}")

        # The sample name is the filename without its extension.
        sample = filename.rsplit(".", 1)[0]

        if barcode in barcodes:
            raise ValueError(f"Duplicate barcode: {barcode}")

        # "unknown" is reserved for reads without a matching barcode.
        if sample in samples or sample == "unknown":
            raise ValueError(f"Invalid or duplicate sample: {sample}")

        barcodes[barcode] = sample
        samples.add(sample)

if not barcodes:
    raise ValueError("Empty barcode table")

# Prevent overlapping barcode matching neighborhoods.
# With m allowed mismatches, two barcodes must differ at more than 2*m
# positions (compared over their shared prefix); otherwise one read could
# match both barcodes and be assigned to the wrong sample.
for a, b in combinations(barcodes, 2):
    distance = sum(x != y for x, y in zip(a, b))

    if distance <= 2 * mismatch:
        raise ValueError(f"Ambiguous barcode pair: {a}, {b}")

# Sabre barcode file: barcode<TAB>output FASTQ path.
with open("demultiplexed/barcodes.txt", "w") as f:
    for barcode, sample in barcodes.items():
        f.write(f"{barcode}\tdemultiplexed/{sample}.fq\n")

# Sorted sample list; it also defines the sample order in the final VCF.
with open("samples.txt", "w") as f:
    for sample in sorted(samples):
        f.write(sample + "\n")

print("Validated samples:", len(samples))
PY

# STEP 1: Raw quality control.
# FastQC evaluates the raw FASTQ before any processing: per-base quality,
# GC content, length distribution, adapter content and overrepresented
# sequences. Reports: qc/raw/. Log: logs/fastqc_raw.log.
echo "STEP 1: Raw quality control"

fastqc -t "$THREADS" \
    --outdir qc/raw "$READS" \
    > logs/fastqc_raw.log 2>&1

# STEP 2: Prepare the reference genome indices.
# BWA needs the .amb/.ann/.bwt/.pac/.sa index files and SAMtools/BCFtools
# need the .fai index. They are created next to the reference only if they
# are missing or older than the FASTA (-nt = "newer than"), which avoids
# re-indexing a large genome on every run. Log: logs/reference_bwa.log.
echo "STEP 2: Reference genome preparation"

REINDEX=0

for extension in amb ann bwt pac sa; do
    if [[ ! -s "$REFERENCE.$extension" ||
          "$REFERENCE" -nt "$REFERENCE.$extension" ]]; then
        REINDEX=1
    fi
done

if [[ "$REINDEX" == 1 ]]; then
    bwa index "$REFERENCE" > logs/reference_bwa.log 2>&1
fi

if [[ ! -s "$REFERENCE.fai" ||
      "$REFERENCE" -nt "$REFERENCE.fai" ]]; then
    samtools faidx "$REFERENCE"
fi

# STEP 3: Demultiplex reads.
# Sabre (single-end mode) assigns each read to a sample using the barcode
# at the start of the read and removes the barcode. -m sets the number of
# allowed mismatches. Reads without a matching barcode are written to
# demultiplexed/unknown.fq and are not analysed further.
# Log with per-barcode read counts: logs/sabre.log.
echo "STEP 3: Demultiplexing"

sabre se \
    -m "$MISMATCH" \
    -f "$READS" \
    -b demultiplexed/barcodes.txt \
    -u demultiplexed/unknown.fq \
    > logs/sabre.log 2>&1

# STEP 4: Phred conversion and trimming.
# Each sample listed in samples.txt is processed in turn.
echo "STEP 4: Adapter and quality trimming"

while IFS= read -r sample; do

    input="demultiplexed/${sample}.fq"

    # A sample without reads usually means a wrong barcode or orientation.
    [[ -s "$input" ]] ||
        fail "No demultiplexed reads for $sample"

    # Optional conversion: if the input uses Phred+64, qualities are
    # converted to Phred+33 so that all later tools read them correctly.
    if [[ "$PHRED" == 64 ]]; then

        python "$SCRIPT_DIR/scripts/convert_phred64.py" \
            "$input" "converted/${sample}.fq.gz"

        input="converted/${sample}.fq.gz"
    fi

    # Cutadapt trimming:
    #   -a    remove the 3' adapter
    #   -q    trim low-quality 3' ends below the quality threshold (Q20 =
    #         1% error probability)
    #   -m    discard reads shorter than the minimum length after trimming
    #         (very short reads align ambiguously)
    #   -O 5  require at least 5 bases of adapter overlap, so random matches
    #         of 1-4 bases at read ends are not removed
    #   -e 0.1  allow an adapter matching error rate of up to 10%
    #   --json  machine-readable statistics, also summarised by MultiQC
    # Log: logs/cutadapt/<sample>.log
    cutadapt \
        -j "$THREADS" \
        -a "$ADAPTER" \
        -q "$TRIM_QUALITY" \
        --quality-base=33 \
        -m "$MIN_LENGTH" \
        -O 5 \
        -e 0.1 \
        --json "logs/cutadapt/${sample}.cutadapt.json" \
        -o "trimmed/${sample}.trimmed.fq.gz" \
        "$input" \
        > "logs/cutadapt/${sample}.log" 2>&1

    # Reject samples with no reads remaining after trimming.
    # An empty gzip file may still pass the gzip integrity check.
    retained_reads=$(python -c \
        'import json,sys; print(json.load(open(sys.argv[1]))["read_counts"]["output"])' \
        "logs/cutadapt/${sample}.cutadapt.json")

    [[ "$retained_reads" -gt 0 ]] ||
        fail "No reads remaining after trimming for $sample. Check Phred encoding and trimming parameters."

    echo "Retained reads for $sample: $retained_reads"

done < samples.txt

# Check that every compressed trimmed file is complete and not corrupted.
gzip -t trimmed/*.fq.gz

# STEP 5: Post-trimming quality control.
# FastQC is repeated on the trimmed reads to confirm adapter removal and
# quality improvement. MultiQC combines raw FastQC, trimmed FastQC and
# Cutadapt results into one report: qc/multiqc/multiqc_report.html.
echo "STEP 5: Post-trimming quality control"

fastqc -t "$THREADS" \
    --outdir qc/trimmed \
    trimmed/*.fq.gz \
    > logs/fastqc_trimmed.log 2>&1

multiqc qc/raw qc/trimmed logs/cutadapt \
    --outdir qc/multiqc \
    > logs/multiqc.log 2>&1

# STEP 6: Align reads and prepare BAM files.
# Header of the per-sample mapping summary table.
echo "STEP 6: Read alignment"

printf 'Sample\tPrimary_reads\tMapped_reads\tMAPQ20\tMAPQ30\n' \
    > alignment/mapping_summary.tsv

while IFS= read -r sample; do

    input="trimmed/${sample}.trimmed.fq.gz"
    bam="alignment/${sample}.sorted.bam"

    echo "Aligning $sample"

    # BWA-MEM aligns the reads to the reference. -R adds a read group whose
    # SM field is the sample name; BCFtools uses it to keep samples separate
    # during joint calling. The SAM output is streamed directly into
    # samtools sort, so no large SAM file is written to disk; the result is
    # a coordinate-sorted BAM.
    # Logs: logs/bwa/<sample>.log and logs/samtools/<sample>.sort.log.
    bwa mem \
        -t "$THREADS" \
        -R "@RG\tID:${sample}\tSM:${sample}\tPL:IONTORRENT" \
        "$REFERENCE" "$input" \
        2> "logs/bwa/${sample}.log" |
    samtools sort -@ 2 -o "$bam" - \
        2> "logs/samtools/${sample}.sort.log"

    # quickcheck detects some header/end-of-file problems; the index (.bai)
    # allows fast access to genomic regions during variant calling.
    samtools quickcheck "$bam"
    samtools index "$bam"

    # Alignment statistics for each sample: alignment/stats/.
    samtools flagstat "$bam" \
        > "alignment/stats/${sample}.flagstat.txt"

    # Read counts for the mapping summary. SAM flag filters:
    #   -F 2304 excludes secondary (256) and supplementary (2048) alignments,
    #           so every read is counted only once (primary reads);
    #   -F 2308 also excludes unmapped reads (4), giving mapped reads;
    #   -q 20 / -q 30 count mapped reads with mapping quality >= 20 / >= 30.
    primary=$(samtools view -c -F 2304 "$bam")
    mapped=$(samtools view -c -F 2308 "$bam")
    mapq20=$(samtools view -c -F 2308 -q 20 "$bam")
    mapq30=$(samtools view -c -F 2308 -q 30 "$bam")

    printf '%s\t%s\t%s\t%s\t%s\n' \
        "$sample" "$primary" "$mapped" "$mapq20" "$mapq30" \
        >> alignment/mapping_summary.tsv

    # List of BAM files used for joint variant calling.
    echo "$bam" >> variants/bamlist.txt

done < samples.txt

# Duplicate reads are intentionally NOT removed. In GBS libraries reads
# from distinct molecules can share restriction-site coordinates, so
# coordinate-based removal may discard genuine data. Read filtering
# during variant calling excludes low mapping
# quality, unmapped, secondary, supplementary, QC-failed and duplicate-
# flagged reads are excluded by the mpileup filters in STEP 7.

# STEP 7: Joint variant calling.
# Ploidy file: all chromosomes diploid (2) for both sexes.
echo "STEP 7: Variant calling"

printf '*\t*\t*\tF\t2\n*\t*\t*\tM\t2\n' \
    > variants/ploidy.txt

# All samples are called together (joint calling), which uses evidence from
# every sample at each site while keeping individual genotypes.
# bcftools mpileup computes genotype likelihoods:
#   -q 20        ignore alignments with mapping quality < 20
#   -Q 20        ignore bases with base quality < 20
#   --max-BQ 30  cap base qualities at 30 to limit overconfident scores
#   --ff ...     skip unmapped, secondary, QC-failed, duplicate and
#                supplementary alignments
#   -d 250       maximum read depth per file at one position
#   -D           full BAQ: run the BAQ algorithm on all reads,
#                not only reads in suspected problematic regions
#   -a FORMAT/DP,FORMAT/AD  write per-sample depth and allele depths, needed
#                for genotype filtering in STEP 10
# bcftools call:
#   -m           multiallelic caller (allows more than one ALT allele)
#   -v           output variant sites only (SNPs and indels)
#   -f GQ        add genotype quality (newer BCFtools versions call this
#                option -a GQ and print a deprecation warning for -f)
# Logs: logs/bcftools/mpileup.log and logs/bcftools/call.log.
bcftools mpileup \
    -f "$REFERENCE" \
    -b variants/bamlist.txt \
    -q 20 \
    -Q 20 \
    --max-BQ 30 \
    --ff UNMAP,SECONDARY,QCFAIL,DUP,SUPPLEMENTARY \
    -d 250 \
    -D \
    -a FORMAT/DP,FORMAT/AD \
    -Ou \
    2> logs/bcftools/mpileup.log |
bcftools call \
    -m -v \
    --ploidy-file variants/ploidy.txt \
    -f GQ \
    --threads "$THREADS" \
    -Oz \
    -o variants/raw_variants.vcf.gz \
    2> logs/bcftools/call.log

bcftools index variants/raw_variants.vcf.gz

# STEP 8: Normalize variants against the reference.
# Indels are left-aligned and represented in a consistent way, so the same
# variant always has the same description. -c e stops the pipeline if a
# REF allele does not match the reference genome (wrong reference).
# Log: logs/bcftools/normalization.log.
echo "STEP 8: Variant normalization"

bcftools norm \
    -f "$REFERENCE" \
    -c e \
    -Oz \
    -o variants/normalized_variants.vcf.gz \
    variants/raw_variants.vcf.gz \
    2> logs/bcftools/normalization.log

# STEP 9: Site-level filtering.
# Keep only sites with variant quality QUAL >= 20 (about 1% probability that
# the site is not variable) and total read depth INFO/DP >= 3.
echo "STEP 9: Site-level filtering"

bcftools filter \
    -i 'QUAL>=20 && INFO/DP>=3' \
    -Oz \
    -o variants/site_filtered.vcf.gz \
    variants/normalized_variants.vcf.gz

# STEP 10: Genotype-level masking.
# A good site can still contain unreliable individual genotypes. Each
# genotype is set to missing (./.) when sample depth DP < 3, genotype
# quality GQ < 20, or a called ALT allele is supported by fewer than 2 reads.
# The site and the other samples are kept. Counts of masked genotypes by
# reason: logs/bcftools/genotype_masking.log.
echo "STEP 10: Genotype masking"

python "$SCRIPT_DIR/scripts/mask_genotypes.py" \
    variants/site_filtered.vcf.gz \
    --min-dp 3 \
    --min-gq 20 \
    --min-alt-ad 2 \
    2> logs/bcftools/genotype_masking.log |
bcftools view \
    -Oz \
    -o variants/genotype_masked.vcf.gz

# STEP 11: Update allele statistics.
# Masking changes the called genotypes, so allele count (AC), allele number
# (AN), allele frequency (AF), number of called samples (NS) and fraction of
# missing genotypes (F_MISSING) are recalculated.
echo "STEP 11: Allele statistics"

bcftools +fill-tags \
    variants/genotype_masked.vcf.gz \
    -Oz \
    -o variants/recalculated_variants.vcf.gz \
    -- -t AC,AN,AF,NS,F_MISSING

# Remove sites without supported alternative alleles.
# After masking, some sites have no remaining sample carrying the ALT
# allele (AC = 0); they are no longer variants and are removed.
bcftools filter \
    -i 'INFO/AC>0' \
    -Oz \
    -o variants/filtered_variants.vcf.gz \
    variants/recalculated_variants.vcf.gz

bcftools index variants/filtered_variants.vcf.gz

# Zero retained variants may be biologically valid.
# Warn the user without treating this as a fatal error.
final_variant_count=$(bcftools index -n variants/filtered_variants.vcf.gz)

if [[ "$final_variant_count" -eq 0 ]]; then
    echo "WARNING: No variants passed the final filters. Check coverage, input quality and filtering thresholds." >&2
fi

# STEP 12: Validate the final VCF.
# validate_vcf.py independently re-checks every threshold and recalculates
# AC, AN, AF, NS and F_MISSING; any error stops the pipeline.
# Log: logs/bcftools/validation.log.
echo "STEP 12: VCF validation"

python "$SCRIPT_DIR/scripts/validate_vcf.py" \
    variants/filtered_variants.vcf.gz \
    | tee logs/bcftools/validation.log

# Summary statistics (SNP/indel counts, Ts/Tv) before and after filtering.
bcftools stats variants/raw_variants.vcf.gz \
    > variants/raw_variant_stats.txt

bcftools stats variants/filtered_variants.vcf.gz \
    > variants/filtered_variant_stats.txt

# Confirm that the final VCF contains exactly the samples of the barcode
# file, in the same order; diff stops the pipeline if they differ.
bcftools query -l variants/filtered_variants.vcf.gz \
    > variants/vcf_samples.txt

diff samples.txt variants/vcf_samples.txt

# STEP 13: Optional functional annotation.
# SnpEff runs in its own Conda environment (separate Java dependencies) and
# predicts the effect of each variant on genes and proteins (ANN field,
# impact HIGH/MODERATE/LOW/MODIFIER). -nodownload uses only the locally
# prepared database. Reports: annotation/snpeff_summary.html and .csv.
# Log: logs/snpeff/annotation.log.
if [[ -n "$SNPEFF_DB" ]]; then

    echo "STEP 13: Functional annotation"

    conda run --no-capture-output -n "$SNPEFF_ENV" \
        snpEff -Xmx8g ann \
        -v -nodownload -noLog \
        -c "$SNPEFF_CONFIG" \
        -dataDir "$SNPEFF_DATA" \
        -stats annotation/snpeff_summary.html \
        -csvStats annotation/snpeff_summary.csv \
        "$SNPEFF_DB" \
        variants/filtered_variants.vcf.gz \
        2> logs/snpeff/annotation.log |
    bcftools view \
        -Oz \
        -o annotation/annotated_variants.vcf.gz

    bcftools index annotation/annotated_variants.vcf.gz

    # Ensure sample names, variant identities and FORMAT are unchanged.
    # Annotation must only add information: CHROM, POS, ID, REF, ALT and all
    # genotype columns are compared between the filtered and annotated VCF.
    python - <<'PY'
import gzip

# Read sample names and, for each record, the variant identity (first five
# columns) and the FORMAT/genotype columns.
def read_records(path):
    samples = []
    records = []

    with gzip.open(path, "rt") as f:
        for line in f:
            if line.startswith("#CHROM"):
                samples = line.rstrip("\n").split("\t")[9:]
            elif not line.startswith("#"):
                fields = line.rstrip("\n").split("\t")
                records.append((fields[:5], fields[8:]))

    return samples, records

original = read_records("variants/filtered_variants.vcf.gz")
annotated = read_records("annotation/annotated_variants.vcf.gz")

assert original == annotated, "Annotation integrity failure"

print("Annotation integrity validation passed.")
PY

else
    echo "STEP 13: Functional annotation skipped"
fi

# Final results.
# Short summary at the end of logs/pipeline.log.
echo "========================================"
echo "Pipeline completed successfully"
echo "Samples: $(wc -l < samples.txt)"
echo "Raw variants: $(bcftools index -n variants/raw_variants.vcf.gz)"
echo "Filtered variants: $(bcftools index -n variants/filtered_variants.vcf.gz)"
echo "Output directory: $OUTPUT"
echo "Finished: $(date)"
echo "========================================"
