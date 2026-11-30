# 1. Installation and Dependencies

## Objective

The pipeline requires several bioinformatics programs.
Their versions were recorded to improve reproducibility
and reduce software-related differences between analyses.

## Software Versions

| Software | Version | Purpose |
|---|---|---|
| Python | 3.11.18 | Helper scripts and validation |
| FastQC | 0.13.0 | Sequencing quality control |
| MultiQC | 1.35 | Combined QC reporting |
| Sabre | 1.000 | Barcode demultiplexing |
| Cutadapt | 5.2 | Adapter and quality trimming |
| BWA | 0.7.19 | Read alignment |
| SAMtools | 1.25 | BAM processing |
| BCFtools | 1.25 | Variant calling and filtering |
| HTSlib | 1.25 | Genomic file processing |
| SnpEff | 5.4c | Functional annotation |
| OpenJDK | 27.0.1.1 | Java runtime |

## Main Environment

The repository provides an environment.yml file.

```bash
conda env create -f environment.yml
conda activate varcall
```

Software versions are pinned to reduce differences
between software installations.

## Sabre Installation

Sabre was installed from its source repository.

```bash
git clone https://github.com/najoshi/sabre.git
cd sabre
git checkout 039a55e500ba07b7e6432ea6ec2ddcfb3471d949
make
cp sabre "$CONDA_PREFIX/bin/"
cd ..
sabre --version
```

A C compiler and zlib are required.

The tested executable was compiled for macOS ARM64.

The source commit and executable checksum are
recorded in docs/environments/sabre_build.txt.

Sabre must be installed separately because the
manually compiled executable is not included
in Conda environment exports.

## Annotation Environment

```bash
conda env create -f environment_annotation.yml
```

SnpEff is maintained in a separate environment
to isolate its Java dependencies.

A compatible annotation database must also be prepared.

## Troubleshooting

| Problem | Possible solution |
|---|---|
| Command not found | Activate the correct Conda environment |
| Sabre not found | Compile Sabre and add it to PATH |
| Compilation error | Check the C compiler and zlib installation |
| Java error | Check the annotation environment |
| Conda dependency conflict | Review package versions and platform compatibility |

## Reproducibility

Exact Conda package records are provided for the
tested macOS ARM64 platform.

The pipeline was executed successfully using the
recorded software environment.

Fresh installation from the YAML files and
cross-platform execution have not yet been tested.
