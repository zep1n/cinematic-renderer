#!/bin/bash
set -eu
cd "$(dirname "$0")"
mkdir -p ../work
clang++ -std=c++20 -O3 -ffast-math -fobjc-arc -framework CoreGraphics -framework CoreText -framework Foundation -framework Metal run.mm -o ../work/film
