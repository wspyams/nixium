#pragma once

#include <stdint.h>
#include <string.h>

#include <filesystem>
#include <stdexcept>
#include <string>
#include <string_view>

using std::string_view;

// Keeps damaged data from exhausting the stack
constexpr int kMaxDepth = 1000;

[[noreturn]] inline void fail(const std::string& message) {
  throw std::runtime_error(message);
}

class Reader {
 public:
  explicit Reader(string_view data) : data_(data) {
  }

  bool empty() const {
    return data_.empty();
  }

  string_view take(uint64_t size) {
    if (size > data_.size()) fail("the data ends too early");
    const string_view result = data_.substr(0, size);
    data_.remove_prefix(size);
    return result;
  }

  uint8_t byte() {
    return take(1)[0];
  }

  uint64_t integer(size_t size) {
    if (size > 8) fail("an integer is too long");
    uint64_t result = 0;
    const string_view bytes = take(size);
    for (size_t i = 0; i < size; i++) result |= uint64_t(uint8_t(bytes[i])) << (8 * i);
    if (result >> 63) fail("an integer is negative");
    return result;
  }

  uint64_t varint() {
    uint64_t result = 0;
    for (int shift = 0; shift < 63; shift += 7) {
      const uint8_t next = byte();
      result |= uint64_t(next & 0x7f) << shift;
      if (!(next & 0x80)) return result;
    }
    fail("an integer is too long");
  }

  double number() {
    double result;
    memcpy(&result, take(sizeof result).data(), sizeof result);
    return result;
  }

  string_view text() {
    return take(2 * varint());
  }

  string_view rest() {
    return take(data_.size());
  }

 private:
  string_view data_;
};

inline std::string varint(uint64_t value) {
  std::string result;
  for (; value >= 0x80; value >>= 7) result += char(value | 0x80);
  return result + char(value);
}

// The standard library converts these only for paths, and fails for what is not valid
inline std::u16string toUtf16(const std::string& text) {
  return std::filesystem::path(text).u16string();
}

inline std::string toUtf8(const std::u16string& text) {
  return std::filesystem::path(text).string();
}
