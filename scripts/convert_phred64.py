#!/usr/bin/env python3

"""Convert Phred+64 FASTQ quality characters to Phred+33."""

import argparse
import gzip

parser = argparse.ArgumentParser()
parser.add_argument("input")
parser.add_argument("output")
args = parser.parse_args()

reads = 0
bases = 0

open_input = gzip.open if args.input.endswith(".gz") else open
open_output = gzip.open if args.output.endswith(".gz") else open

with open_input(args.input, "rt") as source, \
     open_output(args.output, "wt") as target:

    while True:
        header = source.readline()

        if not header:
            break

        sequence = source.readline().rstrip("\r\n")
        separator = source.readline()
        quality = source.readline().rstrip("\r\n")

        if not header.startswith("@") or not separator.startswith("+"):
            raise ValueError("Invalid FASTQ record")

        if len(sequence) != len(quality):
            raise ValueError("Sequence and quality lengths differ")

        if any(not 64 <= ord(c) <= 126 for c in quality):
            raise ValueError("Invalid Phred+64 quality character")

        converted = "".join(chr(ord(c) - 31) for c in quality)

        target.write(header)
        target.write(sequence + "\n")
        target.write(separator)
        target.write(converted + "\n")

        reads += 1
        bases += len(sequence)

print("Reads converted:", reads)
print("Bases converted:", bases)
