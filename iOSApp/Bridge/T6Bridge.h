#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Objective-C interface used by Swift. Returns metadata only.
@interface T6FileInspector : NSObject
+ (NSArray<NSDictionary<NSString *, id> *> *)scanFolderAtPath:(NSString *)path;
@end

NS_ASSUME_NONNULL_END
