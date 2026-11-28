#include "T6Loader.hpp"

#include <algorithm>
#include <array>
#include <cctype>
#include <cerrno>
#include <cstring>
#include <filesystem>
#include <iomanip>
#include <limits>
#include <sstream>
#include <system_error>

#include <fcntl.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <unistd.h>

namespace fs = std::filesystem;

namespace t6 {
namespace {

constexpr std::size_t kHeaderBytes = 16;
constexpr std::size_t kMaximumRecords = 10000;

std::string lower(std::string value) {
    std::transform(value.begin(), value.end(), value.begin(),
        [](unsigned char c) { return static_cast<char>(std::tolower(c)); });
    return value;
}

std::string toHex(const uint8_t* bytes, std::size_t count) {
    std::ostringstream out;
    out << std::hex << std::setfill('0');
    for (std::size_t i = 0; i < count; ++i) {
        if (i) out << ' ';
        out << std::setw(2) << static_cast<unsigned>(bytes[i]);
    }
    return out.str();
}

std::string printablePrefix(const uint8_t* bytes, std::size_t count) {
    std::string value;
    value.reserve(count);
    for (std::size_t i = 0; i < count; ++i) {
        const unsigned char c = bytes[i];
        if (c == 0) break;
        if (c < 32 || c > 126) break;
        value.push_back(static_cast<char>(c));
    }
    return value;
}

bool inspectOne(const fs::path& path, const fs::path& root, PackageRecord& out) {
    const std::string ext = lower(path.extension().string());
    if (ext != ".ff" && ext != ".ipak") return false;

    const int fd = ::open(path.c_str(), O_RDONLY);
    if (fd < 0) return false;

    struct stat info {};
    if (::fstat(fd, &info) != 0 || !S_ISREG(info.st_mode) || info.st_size < 0) {
        ::close(fd);
        return false;
    }

    const uint64_t size = static_cast<uint64_t>(info.st_size);
    out.fileSize = size;
    out.extension = ext.substr(1);
    out.kind = ext == ".ff" ? PackageKind::fastFile : PackageKind::imagePackage;
    out.relativePath = fs::relative(path, root).generic_string();

    if (size == 0 || size > static_cast<uint64_t>(std::numeric_limits<std::size_t>::max())) {
        ::close(fd);
        return true; // Inventory the file even if it cannot be mapped.
    }

    // mmap reserves a read-only virtual mapping. Only the first header page is touched.
    void* mapping = ::mmap(nullptr, static_cast<std::size_t>(size), PROT_READ, MAP_PRIVATE, fd, 0);
    if (mapping != MAP_FAILED) {
        const auto* bytes = static_cast<const uint8_t*>(mapping);
        const std::size_t count = static_cast<std::size_t>(
            std::min<uint64_t>(size, kHeaderBytes));
        out.signatureHex = toHex(bytes, count);
        out.signatureText = printablePrefix(bytes, count);
        if (ext == ".ff") {
            const std::string magic(reinterpret_cast<const char*>(bytes), std::min<std::size_t>(8, count));
            out.headerStatus = (magic == "TAffu100" || magic == "TAff0100")
                ? "MAGIC T6 RECONOCIDO" : "MAGIC NO RECONOCIDO";
        } else {
            out.headerStatus = "IPAK: SOLO INVENTARIO";
        }
        ::munmap(mapping, static_cast<std::size_t>(size));
    }

    ::close(fd);
    return true;
}

} // namespace

std::vector<PackageRecord> T6Loader::scanFolder(const std::string& folderPath) {
    std::vector<PackageRecord> records;
    const fs::path root(folderPath);

    std::error_code error;
    if (!fs::exists(root, error) || error || !fs::is_directory(root, error) || error) {
        return records;
    }

    fs::recursive_directory_iterator it(
        root, fs::directory_options::skip_permission_denied, error);
    const fs::recursive_directory_iterator end;

    while (!error && it != end && records.size() < kMaximumRecords) {
        const auto entry = *it;
        std::error_code typeError;
        if (entry.is_regular_file(typeError) && !typeError) {
            PackageRecord record;
            if (inspectOne(entry.path(), root, record)) {
                records.push_back(std::move(record));
            }
        }
        it.increment(error);
    }

    std::sort(records.begin(), records.end(),
        [](const PackageRecord& a, const PackageRecord& b) {
            return a.relativePath < b.relativePath;
        });
    return records;
}

} // namespace t6
