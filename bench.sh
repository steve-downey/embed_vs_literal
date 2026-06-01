#!/bin/bash
# bench.sh -- Compare compile times: literal array vs #embed + constexpr conversion
#
# Usage:  ./bench.sh [CXX] [RUNS]
#   CXX  defaults to g++ if not specified.
#   RUNS defaults to 10 if not specified.
#
# Requires: GCC 15+ (for #embed support).
# The script compiles each variant RUNS times and reports median wall-clock time.

set -euo pipefail

CXX="${1:-g++}"
RUNS="${2:-10}"
CXXFLAGS="-std=c++23 -O2 -c"

echo "Compiler: $($CXX --version | head -1)"
echo "Flags:    $CXXFLAGS"
echo "Runs:     $RUNS (median reported)"
echo "Table:    big5 -- 19782 x char32_t (79128 bytes)"
echo ""

time_compile() {
    local src="$1"
    local label="$2"
    local times=()

    # Pre-flight: check it compiles at all
    if ! $CXX $CXXFLAGS "$src" -o "${src%.cpp}.o" 2>/dev/null; then
        printf "  %-45s  SKIPPED (does not compile)\n" "$label"
        return
    fi

    for ((i = 1; i <= RUNS; i++)); do
        rm -f "${src%.cpp}.o"
        t=$( { time $CXX $CXXFLAGS "$src" -o "${src%.cpp}.o" ; } 2>&1 | grep real | awk '{print $2}')
        # Convert NmS.SSS format to seconds
        min=$(echo "$t" | sed 's/m.*//')
        sec=$(echo "$t" | sed 's/.*m//' | sed 's/s//')
        total=$(echo "$min * 60 + $sec" | bc)
        times+=("$total")
    done

    # Sort and pick median
    IFS=$'\n' sorted=($(sort -n <<<"${times[*]}")); unset IFS
    median="${sorted[$(( RUNS / 2 ))]}"
    printf "  %-45s  %s s (median of %d)\n" "$label" "$median" "$RUNS"
}

echo "Results:"
time_compile big5_literal.cpp    "literal char32_t[19782] (control)"
time_compile big5_embed.cpp      "#embed + constexpr byte->char32_t conversion"
echo ""

# Also produce -ftime-report for the heaviest case
echo "--- -ftime-report for #embed + constexpr conversion ---"
rm -f big5_embed.o
$CXX $CXXFLAGS -ftime-report big5_embed.cpp -o big5_embed.o 2>&1 | head -40
echo ""
echo "--- -ftime-report for literal array (control) ---"
rm -f big5_literal.o
$CXX $CXXFLAGS -ftime-report big5_literal.cpp -o big5_literal.o 2>&1 | head -40

# Cleanup
rm -f big5_literal.o big5_embed.o
