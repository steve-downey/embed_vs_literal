// big5_embed.cpp -- #embed raw bytes, constexpr-convert to char32_t[19782].
// Compile with: g++ -std=c++23 -c -ftime-report big5_embed.cpp
//
// The #embed directive reads big5.bin as unsigned char values (79128 bytes).
// A constexpr helper reassembles every 4 bytes (little-endian) into one
// char32_t.  This is the pattern you are forced into when element_width(32)
// is unavailable or unsupported.
//
// Compare compile time against big5_literal.cpp (the control).

#include <array>
#include <cstddef>
#include <cstdint>

// -- constexpr conversion from a byte blob to a char32_t array ----------------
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

// -- embed the binary blob and convert at compile time ------------------------
inline constexpr unsigned char big5_raw[] = {
#embed "big5.bin"
};

inline constexpr auto big5 = bytes_to_char32(big5_raw);

// Force the table to be ODR-used so the compiler cannot discard it.
const char32_t* use() { return big5.data(); }
