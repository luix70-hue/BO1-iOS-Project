#import "T6Bridge.h"
#include "../T6Inspector/T6Loader.hpp"

@implementation T6FileInspector

+ (NSArray<NSDictionary<NSString *, id> *> *)scanFolderAtPath:(NSString *)path {
    try {
        const auto records = t6::T6Loader::scanFolder(path.UTF8String ?: "");
        NSMutableArray<NSDictionary<NSString *, id> *> *result =
            [NSMutableArray arrayWithCapacity:records.size()];
        for (const auto& record : records) {
            NSString *kind = @"OTHER";
            switch (record.kind) {
                case t6::PackageKind::fastFile: kind = @"FF"; break;
                case t6::PackageKind::soundBank: kind = @"SABS"; break;
                case t6::PackageKind::soundLookup: kind = @"SABL"; break;
                case t6::PackageKind::other: break;
            }
            [result addObject:@{
                @"path": [NSString stringWithUTF8String:record.relativePath.c_str()] ?: @"",
                @"kind": kind,
                @"extension": [NSString stringWithUTF8String:record.extension.c_str()] ?: @"",
                @"size": @(record.fileSize),
                @"signatureHex": [NSString stringWithUTF8String:record.signatureHex.c_str()] ?: @"",
                @"signatureText": [NSString stringWithUTF8String:record.signatureText.c_str()] ?: @"",
                @"headerStatus": [NSString stringWithUTF8String:record.headerStatus.c_str()] ?: @""
            }];
        }
        return result;
    } catch (...) {
        return @[@{@"error": @"No se pudo completar la inspección."}];
    }
}
@end
