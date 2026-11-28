#include "T6Loader.hpp"

#include <algorithm>
#include <array>
#include <cctype>
#include <cerrno>
#include <filesystem>
#include <iomanip>
#include <sstream>
#include <system_error>

#include <fcntl.h>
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
    for (std::size_t i = 0; i < count; ++i) {
        const unsigned char c = bytes[i];
        if (c == 0 || c < 32 || c > 126) break;
        value.push_back(static_cast<char>(c));
    }
    return value;
}
bool inspectOne(const fs::path& path, const fs::path& root, PackageRecord& out) {
    const std::string ext = lower(path.extension().string());
    const int fd = ::open(path.c_str(), O_RDONLY);
    if (fd < 0) return false;
    struct stat info {};
    if (::fstat(fd, &info) != 0 || !S_ISREG(info.st_mode) || info.st_size < 0) {
        ::close(fd);
        return false;
    }

    out.fileSize = static_cast<uint64_t>(info.st_size);
    out.extension = ext.empty() ? "" : ext.substr(1);
    out.relativePath = path.lexically_relative(root).generic_string();
    if (ext == ".ff") out.kind = PackageKind::fastFile;
    else if (ext == ".sabs") out.kind = PackageKind::soundBank;
    else if (ext == ".sabl") out.kind = PackageKind::soundLookup;
    else out.kind = PackageKind::other;

    std::array<uint8_t, kHeaderBytes> header{};
    std::size_t bytesRead = 0;
    while (bytesRead < header.size()) {
        const ssize_t amount = ::pread(fd, header.data() + bytesRead,
            header.size() - bytesRead, static_cast<off_t>(bytesRead));
        if (amount < 0 && errno == EINTR) continue;
        if (amount <= 0) break;
        bytesRead += static_cast<std::size_t>(amount);
    }
    if (bytesRead) {
        out.signatureHex = toHex(header.data(), bytesRead);
        out.signatureText = printablePrefix(header.data(), bytesRead);
    }

    if (ext == ".ff") {
        if (bytesRead < 8) out.headerStatus = "FF TRUNCADO: MENOS DE 8 BYTES";
        else {
            const std::string magic(reinterpret_cast<const char*>(header.data()), 8);
            out.headerStatus = (magic == "TAffu100" || magic == "TAff0100")
                ? (bytesRead < kHeaderBytes ? "MAGIC T6 RECONOCIDO · HEADER PARCIAL"
                                            : "MAGIC T6 RECONOCIDO")
                : "MAGIC NO RECONOCIDO";
        }
    } else if (ext == ".sabs") {
        out.headerStatus = bytesRead >= 4 ? "SABS DETECTADO · CONTENIDO OPACO"
                                          : "SABS VACÍO O TRUNCADO";
    } else if (ext == ".sabl") {
        out.headerStatus = bytesRead >= 4 ? "SABL DETECTADO · CONTENIDO OPACO"
                                          : "SABL VACÍO O TRUNCADO";
    } else {
        out.headerStatus = "ARCHIVO INVENTARIADO · FORMATO NO INTERPRETADO";
    }
    ::close(fd);
    return true;
}
} // namespace

std::vector<PackageRecord> T6Loader::scanFolder(const std::string& folderPath) {
    std::vector<PackageRecord> records;
    const fs::path root(folderPath);
    std::error_code error;
    if (!fs::exists(root, error) || error || !fs::is_directory(root, error) || error)
        return records;

    fs::recursive_directory_iterator it(
        root, fs::directory_options::skip_permission_denied, error);
    const fs::recursive_directory_iterator end;
    while (!error && it != end && records.size() < kMaximumRecords) {
        const auto entry = *it;
        std::error_code typeError;
        if (entry.is_regular_file(typeError) && !typeError) {
            PackageRecord record;
            if (inspectOne(entry.path(), root, record))
                records.push_back(std::move(record));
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
