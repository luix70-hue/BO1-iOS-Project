#pragma once

#include <cstdint>
#include <string>
#include <vector>

namespace t6 {

enum class PackageKind { fastFile, soundBank, soundLookup, other };

struct PackageRecord {
    std::string relativePath;
    std::string extension;
    std::string signatureHex;
    std::string signatureText;
    std::string headerStatus;
    uint64_t fileSize = 0;
    PackageKind kind = PackageKind::other;
};

/// Bounded, read-only inventory for FF and audio package files. No archive decoding.
class T6Loader final {
public:
    static std::vector<PackageRecord> scanFolder(const std::string& folderPath);
};

} // namespace t6
