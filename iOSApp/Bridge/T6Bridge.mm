#import "T6Bridge.h"
#include "../T6Inspector/T6Loader.hpp"

@implementation T6FileInspector

+ (NSArray<NSDictionary<NSString *, id> *> *)scanFolderAtPath:(NSString *)path {
    try {
        const auto records = t6::T6Loader::scanFolder(path.UTF8String ?: "");
        NSMutableArray<NSDictionary<NSString *, id> *> *result =
            [NSMutableArray arrayWithCapacity:records.size()];

        for (const auto& record : records) {
            NSString *kind = record.kind == t6::PackageKind::fastFile
                ? @"FF" : (record.kind == t6::PackageKind::imagePackage ? @"IPAK" : @"OTHER");
            NSString *relativePath = [NSString stringWithUTF8String:record.relativePath.c_str()] ?: @"";
            NSString *extension = [NSString stringWithUTF8String:record.extension.c_str()] ?: @"";
            NSString *signature = [NSString stringWithUTF8String:record.signatureHex.c_str()] ?: @"";
            NSString *text = [NSString stringWithUTF8String:record.signatureText.c_str()] ?: @"";

            [result addObject:@{
                @"path": relativePath,
                @"kind": kind,
                @"extension": extension,
                @"size": @(record.fileSize),
                @"signatureHex": signature,
                @"signatureText": text,
                @"headerStatus": [NSString stringWithUTF8String:record.headerStatus.c_str()] ?: @""
            }];
        }
        return result;
    } catch (...) {
        return @[@{@"error": @"No se pudo completar la inspección."}];
    }
}

@end
