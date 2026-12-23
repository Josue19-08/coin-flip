#import <Foundation/Foundation.h>

// Everything below is non-null unless marked `nullable`: Swift then sees `String`, not `String!`.
NS_ASSUME_NONNULL_BEGIN

/// Hides account and card numbers, keeping the last four characters (RF-07).
///
/// Spaces and dashes are ignored.
NS_SWIFT_NAME(LegacyNumberMasker)
@interface CFLNumberMasker : NSObject

/// "CF000000004821" becomes "•••• 4821". With four characters or fewer it is hidden whole, because
/// showing "the last four" would show all of it.
+ (NSString *)maskedAccountNumber:(nullable NSString *)number NS_SWIFT_NAME(maskedAccountNumber(_:));

/// "4000 1234 5678 9010" becomes "•••• •••• •••• 9010". So does "9010": the server only sends the
/// last four digits of a card, so four are enough here.
+ (NSString *)maskedCardNumber:(nullable NSString *)number NS_SWIFT_NAME(maskedCardNumber(_:));

- (instancetype)init NS_UNAVAILABLE;
+ (instancetype)new NS_UNAVAILABLE;

@end

NS_ASSUME_NONNULL_END
