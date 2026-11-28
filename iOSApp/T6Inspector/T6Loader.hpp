#pragma once

#include <cstdint>
#include <string>
#include <vector>

namespace t6 {

enum class PackageKind { fastFile, imagePackage, other };

struct PackageRecord {
    std::string relativePath;
    std::string extension;
    std::string signatureHex;
    std::string signatureText;
    std::string headerStatus;
    uint64_t fileSize = 0;
    PackageKind kind = PackageKind::other;
};

/// Read-only, metadata-only inspector. It does not decompress or decode archives.
class T6Loader final {
public:
    static std::vector<PackageRecord> scanFolder(const std::string& folderPath);
};

} // namespace t6
