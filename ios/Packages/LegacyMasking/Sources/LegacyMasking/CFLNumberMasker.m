#import "CFLNumberMasker.h"

static NSString *const CFLHiddenGroup = @"••••";
static NSUInteger const CFLVisibleCount = 4;

@implementation CFLNumberMasker

+ (NSString *)maskedAccountNumber:(nullable NSString *)number {
    return [self maskedNumber:number hiddenGroups:1 minimumLength:CFLVisibleCount + 1];
}

+ (NSString *)maskedCardNumber:(nullable NSString *)number {
    return [self maskedNumber:number hiddenGroups:3 minimumLength:CFLVisibleCount];
}

/// `hiddenGroups` is fixed per kind and not taken from the number, so the result never tells how
/// long the real number is.
+ (NSString *)maskedNumber:(nullable NSString *)number
              hiddenGroups:(NSUInteger)hiddenGroups
             minimumLength:(NSUInteger)minimumLength {
    NSMutableArray<NSString *> *groups = [NSMutableArray arrayWithCapacity:hiddenGroups + 1];
    for (NSUInteger index = 0; index < hiddenGroups; index++) {
        [groups addObject:CFLHiddenGroup];
    }
    // A message to nil returns nil, so a nil number ends up here as an empty one.
    NSString *compact = [[number componentsSeparatedByCharactersInSet:[self separators]]
        componentsJoinedByString:@""];
    if (compact.length >= minimumLength) {
        [groups addObject:[compact substringFromIndex:compact.length - CFLVisibleCount]];
    }
    return [groups componentsJoinedByString:@" "];
}

+ (NSCharacterSet *)separators {
    return [NSCharacterSet characterSetWithCharactersInString:@" -"];
}

@end
