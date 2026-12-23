import AccountMasking
import Core
import LegacyMasking
import Testing

/// The Objective-C class, called from Swift.
struct LegacyNumberMaskerTests {
    @Test func anAccountNumber_keepsOnlyTheLastFour() {
        #expect(LegacyNumberMasker.maskedAccountNumber("CF000000004821") == "•••• 4821")
    }

    @Test func aCardNumber_isShownInFourGroups() {
        #expect(LegacyNumberMasker.maskedCardNumber("4000 1234-5678 9010") == "•••• •••• •••• 9010")
    }

    @Test(arguments: ["", "12", "4821", " 48-21 "])
    func aNumberTooShortToHide_isHiddenWhole(number: String) {
        #expect(LegacyNumberMasker.maskedAccountNumber(number) == "••••")
    }

    @Test func aCard_needsOnlyItsLastFour_andHidesLess() {
        #expect(LegacyNumberMasker.maskedCardNumber("9010") == "•••• •••• •••• 9010")
        #expect(LegacyNumberMasker.maskedCardNumber("901") == "•••• •••• ••••")
    }

    @Test func aNilNumber_isHiddenWhole() {
        #expect(LegacyNumberMasker.maskedAccountNumber(nil) == "••••")
    }

    @Test func numbersOfDifferentLength_lookTheSame() {
        #expect(
            LegacyNumberMasker.maskedCardNumber("99999010") == LegacyNumberMasker.maskedCardNumber("4000123456789010"))
    }
}

struct LegacyAccountMaskerTests {
    @Test func theAdapter_answersAsTheProtocolSays() {
        let masker: any AccountMasker = LegacyAccountMasker()

        #expect(masker.maskedAccountNumber("CF000000009034") == "•••• 9034")
        #expect(masker.maskedCardNumber("4000123456789010") == "•••• •••• •••• 9010")
    }
}
