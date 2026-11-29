#!/usr/bin/env bash

# BVG-7003 Assignment 2
# Automated single-end variant calling pipeline.
# Process raw FASTQ reads and produce a filtered VCF.

set -euo pipefail
export LC_ALL=C

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Default parameters
READS=""
BARCODES=""
REFERENCE=""
OUTPUT=""
THREADS=4
PHRED=33
MISMATCH=1
ADAPTER="AGATCGGAAGAGCGGG"
MIN_LENGTH=50
TRIM_QUALITY=20

SNPEFF_DB=""
SNPEFF_CONFIG=""
SNPEFF_DATA=""
SNPEFF_ENV="varcall_annotation"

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

fail() {
    echo "ERROR: $*" >&2
    exit 1
}

# Parse command-line arguments.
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
[[ -s "$READS" ]] || fail "FASTQ file not found or empty"
[[ -s "$BARCODES" ]] || fail "Barcode file not found or empty"
[[ -s "$REFERENCE" ]] || fail "Reference file not found or empty"
[[ -n "$OUTPUT" ]] || fail "Output directory is required"
[[ "$PHRED" == 33 || "$PHRED" == 64 ]] ||
    fail "Phred encoding must be 33 or 64"

[[ "$MISMATCH" == 0 || "$MISMATCH" == 1 ]] ||
    fail "Barcode mismatches must be 0 or 1"

[[ "$THREADS" =~ ^[1-9][0-9]*$ ]] ||
    fail "Invalid thread count"

[[ "$MIN_LENGTH" =~ ^[1-9][0-9]*$ ]] ||
    fail "Invalid minimum read length"

[[ "$TRIM_QUALITY" =~ ^[0-9]+$ ]] ||
    fail "Invalid trimming quality"

[[ "$ADAPTER" =~ ^[ACGTNacgtn]+$ ]] ||
    fail "Invalid adapter sequence"

# Check software dependencies.
for tool in python fastqc multiqc sabre cutadapt \
            bwa samtools bcftools gzip; do

    command -v "$tool" >/dev/null 2>&1 ||
        fail "Required software not found: $tool"
done

for helper in convert_phred64.py mask_genotypes.py validate_vcf.py; do
    [[ -s "$SCRIPT_DIR/scripts/$helper" ]] ||
        fail "Missing helper script: $helper"
done

# Resolve paths dynamically for portability.
absolute_path() {
    python -c \
        'import os,sys; print(os.path.abspath(sys.argv[1]))' "$1"
}

READS="$(absolute_path "$READS")"
BARCODES="$(absolute_path "$BARCODES")"
REFERENCE="$(absolute_path "$REFERENCE")"
OUTPUT="$(absolute_path "$OUTPUT")"

# Validate optional annotation configuration.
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
[[ ! -e "$OUTPUT" ]] ||
    fail "Output directory already exists: $OUTPUT"

mkdir -p "$OUTPUT"
cd "$OUTPUT"

mkdir -p \
    qc/raw qc/trimmed qc/multiqc \
    demultiplexed converted trimmed \
    alignment/stats variants annotation \
    logs/cutadapt logs/bwa logs/samtools \
    logs/bcftools logs/snpeff

exec > >(tee -a logs/pipeline.log) 2>&1

trap 'echo "ERROR: Pipeline failed at line $LINENO" >&2' ERR

echo "Pipeline started: $(date)"

# Record analysis parameters.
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
        if not line.strip():
            continue

        fields = line.split()

        if len(fields) != 2:
            raise ValueError(f"Invalid barcode row: {number}")

        barcode, filename = fields
        barcode = barcode.upper()

        if not re.fullmatch(r"[ACGT]+", barcode):
            raise ValueError(f"Invalid barcode: {barcode}")

        if not re.fullmatch(
            r"[A-Za-z0-9_-][A-Za-z0-9_.-]*\.(fq|fastq)",
            filename
        ):
            raise ValueError(f"Invalid sample filename: {filename}")

        sample = filename.rsplit(".", 1)[0]

        if barcode in barcodes:
            raise ValueError(f"Duplicate barcode: {barcode}")

        if sample in samples or sample == "unknown":
            raise ValueError(f"Invalid or duplicate sample: {sample}")

        barcodes[barcode] = sample
        samples.add(sample)

if not barcodes:
    raise ValueError("Empty barcode table")

# Prevent overlapping barcode matching neighborhoods.
for a, b in combinations(barcodes, 2):
    distance = sum(x != y for x, y in zip(a, b))

    if distance <= 2 * mismatch:
        raise ValueError(f"Ambiguous barcode pair: {a}, {b}")

with open("demultiplexed/barcodes.txt", "w") as f:
    for barcode, sample in barcodes.items():
        f.write(f"{barcode}\tdemultiplexed/{sample}.fq\n")

with open("samples.txt", "w") as f:
    for sample in sorted(samples):
        f.write(sample + "\n")

print("Validated samples:", len(samples))
PY

# STEP 1: Raw quality control.
echo "STEP 1: Raw quality control"

fastqc -t "$THREADS" \
    --outdir qc/raw "$READS" \
    > logs/fastqc_raw.log 2>&1

# STEP 2: Prepare the reference genome indices.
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
echo "STEP 3: Demultiplexing"

sabre se \
    -m "$MISMATCH" \
    -f "$READS" \
    -b demultiplexed/barcodes.txt \
    -u demultiplexed/unknown.fq \
    > logs/sabre.log 2>&1

# STEP 4: Phred conversion and trimming.
echo "STEP 4: Adapter and quality trimming"

while IFS= read -r sample; do

    input="demultiplexed/${sample}.fq"

    [[ -s "$input" ]] ||
        fail "No demultiplexed reads for $sample"

    if [[ "$PHRED" == 64 ]]; then

        python "$SCRIPT_DIR/scripts/convert_phred64.py" \
            "$input" "converted/${sample}.fq.gz"

        input="converted/${sample}.fq.gz"
    fi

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

done < samples.txt

gzip -t trimmed/*.fq.gz

# STEP 5: Post-trimming quality control.
echo "STEP 5: Post-trimming quality control"

fastqc -t "$THREADS" \
    --outdir qc/trimmed \
    trimmed/*.fq.gz \
    > logs/fastqc_trimmed.log 2>&1

multiqc qc/raw qc/trimmed logs/cutadapt \
    --outdir qc/multiqc \
    > logs/multiqc.log 2>&1

# STEP 6: Align reads and prepare BAM files.
echo "STEP 6: Read alignment"

printf 'Sample\tPrimary_reads\tMapped_reads\tMAPQ20\tMAPQ30\n' \
    > alignment/mapping_summary.tsv

while IFS= read -r sample; do

    input="trimmed/${sample}.trimmed.fq.gz"
    bam="alignment/${sample}.sorted.bam"

    echo "Aligning $sample"

    bwa mem \
        -t "$THREADS" \
        -R "@RG\tID:${sample}\tSM:${sample}\tPL:IONTORRENT" \
        "$REFERENCE" "$input" \
        2> "logs/bwa/${sample}.log" |
    samtools sort -@ 2 -o "$bam" - \
        2> "logs/samtools/${sample}.sort.log"

    samtools quickcheck "$bam"
    samtools index "$bam"

    samtools flagstat "$bam" \
        > "alignment/stats/${sample}.flagstat.txt"

    primary=$(samtools view -c -F 2304 "$bam")
    mapped=$(samtools view -c -F 2308 "$bam")
    mapq20=$(samtools view -c -F 2308 -q 20 "$bam")
    mapq30=$(samtools view -c -F 2308 -q 30 "$bam")

    printf '%s\t%s\t%s\t%s\t%s\n' \
        "$sample" "$primary" "$mapped" "$mapq20" "$mapq30" \
        >> alignment/mapping_summary.tsv

    echo "$bam" >> variants/bamlist.txt

done < samples.txt

# STEP 7: Joint variant calling.
echo "STEP 7: Variant calling"

printf '*\t*\t*\tF\t2\n*\t*\t*\tM\t2\n' \
    > variants/ploidy.txt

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
echo "STEP 8: Variant normalization"

bcftools norm \
    -f "$REFERENCE" \
    -c e \
    -Oz \
    -o variants/normalized_variants.vcf.gz \
    variants/raw_variants.vcf.gz \
    2> logs/bcftools/normalization.log

# STEP 9: Site-level filtering.
echo "STEP 9: Site-level filtering"

bcftools filter \
    -i 'QUAL>=20 && INFO/DP>=3' \
    -Oz \
    -o variants/site_filtered.vcf.gz \
    variants/normalized_variants.vcf.gz

# STEP 10: Genotype-level masking.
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
echo "STEP 11: Allele statistics"

bcftools +fill-tags \
    variants/genotype_masked.vcf.gz \
    -Oz \
    -o variants/recalculated_variants.vcf.gz \
    -- -t AC,AN,AF,NS,F_MISSING

# Remove sites without supported alternative alleles.
bcftools filter \
    -i 'INFO/AC>0' \
    -Oz \
    -o variants/filtered_variants.vcf.gz \
    variants/recalculated_variants.vcf.gz

bcftools index variants/filtered_variants.vcf.gz

# STEP 12: Validate the final VCF.
echo "STEP 12: VCF validation"

python "$SCRIPT_DIR/scripts/validate_vcf.py" \
    variants/filtered_variants.vcf.gz \
    | tee logs/bcftools/validation.log

bcftools stats variants/raw_variants.vcf.gz \
    > variants/raw_variant_stats.txt

bcftools stats variants/filtered_variants.vcf.gz \
    > variants/filtered_variant_stats.txt

bcftools query -l variants/filtered_variants.vcf.gz \
    > variants/vcf_samples.txt

diff samples.txt variants/vcf_samples.txt

# STEP 13: Optional functional annotation.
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
    python - <<'PY'
import gzip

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
echo "========================================"
echo "Pipeline completed successfully"
echo "Samples: $(wc -l < samples.txt)"
echo "Raw variants: $(bcftools index -n variants/raw_variants.vcf.gz)"
echo "Filtered variants: $(bcftools index -n variants/filtered_variants.vcf.gz)"
echo "Output directory: $OUTPUT"
echo "Finished: $(date)"
echo "========================================"
