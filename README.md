# `#embed` compile-time benchmark: big5 table (19782 × char32_t)

Self-contained reproduction of a compile-time regression when using `#embed` to
initialize a `constexpr char32_t` array, compared to a source-level literal
initializer.

## Quick start (GitHub Codespaces)

Click **Code → Codespaces → Create codespace on main**.  Once the container is
ready:

```bash
./bench.sh
```

The devcontainer uses the `gcc:16` Docker image (GCC 16.1.0, Debian Trixie).

## Local usage

```bash
# Any GCC 15+ with #embed support
./bench.sh g++-16

# Control iteration count (default 10)
./bench.sh g++-16 20
```

## Files

| File | What it does |
|---|---|
| `big5.bin` | 79128-byte binary (19782 × uint32 LE) from the WHATWG Big5 encoding index |
| `big5_literal.cpp` | **Control** — the array written as 19782 C++ hex literals |
| `big5_embed.cpp` | `#embed "big5.bin"` as bytes + constexpr loop to assemble char32_t |
| `bench.sh` | Times both, picks median, prints `-ftime-report` |

## The conversion pattern

The `#embed` variant reads `big5.bin` as raw bytes, then a constexpr function
reassembles every 4 bytes (little-endian) into `char32_t`:

```cpp
template <std::size_t N>
constexpr auto bytes_to_char32(const unsigned char (&raw)[N]) {
    static_assert(N % 4 == 0);
    constexpr std::size_t count = N / 4;
    std::array<char32_t, count> out{};
    for (std::size_t i = 0; i < count; ++i) {
        out[i] = static_cast<char32_t>(raw[i * 4])
               | (static_cast<char32_t>(raw[i * 4 + 1]) << 8)
               | (static_cast<char32_t>(raw[i * 4 + 2]) << 16)
               | (static_cast<char32_t>(raw[i * 4 + 3]) << 24);
    }
    return out;
}

inline constexpr unsigned char big5_raw[] = {
#embed "big5.bin"
};

inline constexpr auto big5 = bytes_to_char32(big5_raw);
```

## Results (GCC 16.1.1, `-O2`, x86-64)

```
Compiler: g++-16 (GCC) 16.1.1 20260524
Flags:    -std=c++23 -O2 -c
Runs:     10 (median reported)
Table:    big5 -- 19782 x char32_t (79128 bytes)

Results:
  literal char32_t[19782] (control)              .049 s (median of 10)
  #embed + constexpr byte->char32_t conversion   .250 s (median of 10)
```

### `-ftime-report` for `#embed` + constexpr conversion

```
Time variable                                  wall           GGC
 phase setup                        :   0.00 (  1%)  1849k (  5%)
 phase parsing                      :   0.22 ( 95%)    33M ( 92%)
 phase opt and generate             :   0.01 (  4%)   898k (  2%)
 constant expression evaluation     :   0.15 ( 64%)    16M ( 47%)
 TOTAL                              :   0.24           35M
```

### `-ftime-report` for literal array (control)

```
Time variable                                  wall           GGC
 phase setup                        :   0.00 (  7%)  1849k ( 18%)
 phase parsing                      :   0.03 ( 70%)  7344k ( 73%)
 phase opt and generate             :   0.01 ( 22%)   875k (  9%)
 parser (global)                    :   0.02 ( 52%)  6404k ( 64%)
 TOTAL                              :   0.04        10068k
```

The bottleneck is clear: 64% of wall time in "constant expression evaluation"
for the `#embed` variant (0.15s of 0.24s).  The literal variant spends nearly
all time in parsing with no constexpr eval at all.  Memory usage is also 3.5×
higher (35M vs 10M GGC).

## Context

The [beman.transcode](https://github.com/bemanproject/transcode) library ships
~30 WHATWG encoding tables as `constexpr char32_t` arrays, the largest being
Big5 at 19782 entries.  We wanted to use `#embed` to replace the source literals
and shrink the headers, but observed significantly longer compile times with the
`#embed`-plus-constexpr-conversion pattern on GCC.

The two files isolate the question:

1. **Literal** (`big5_literal.cpp`) — parser reads hex tokens, no constexpr eval.
2. **Byte embed + conversion** (`big5_embed.cpp`) — compiler `#embed`s 79128
   bytes, then a `constexpr` function loops over them to produce 19782 char32_t.
   This is the only option when the table element type does not match the
   `#embed` element type.

## License

BSD-0 (Zero-Clause BSD)
