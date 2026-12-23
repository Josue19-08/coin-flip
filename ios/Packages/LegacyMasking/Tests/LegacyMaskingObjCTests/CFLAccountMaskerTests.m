@import XCTest;
// The Swift module: the compiler generates its Objective-C header from the `@objc` declarations.
@import AccountMasking;

/// Objective-C calling Swift.
@interface CFLAccountMaskerTests : XCTestCase
@end

@implementation CFLAccountMaskerTests

- (void)testObjectiveCCallsTheSwiftAdapter {
    CFLAccountMasker *masker = [[CFLAccountMasker alloc] init];

    XCTAssertEqualObjects([masker maskedAccountNumber:@"CF000000004821"], @"•••• 4821");
    XCTAssertEqualObjects([masker maskedCardNumber:@"4000123456789010"], @"•••• •••• •••• 9010");
}

@end
