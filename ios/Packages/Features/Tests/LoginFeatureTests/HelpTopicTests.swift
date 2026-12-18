import Foundation
import Testing

@testable import LoginFeature

@Suite struct HelpTopicTests {
    @Test func anEmptySearch_showsEveryQuestion() {
        #expect(HelpTopic.matching("  ", locale: Locale(identifier: "en")) == HelpTopic.all)
    }

    @Test func searchesQuestionsAndAnswers_ignoringCaseAndAccents() {
        let spanish = HelpTopic.matching("CONEXION", locale: Locale(identifier: "es"))
        let english = HelpTopic.matching("twice", locale: Locale(identifier: "en"))

        #expect(spanish.map(\.id) == ["duplicate"])
        #expect(english.map(\.id) == ["duplicate"])
    }

    @Test func noMatch_showsNothing() {
        #expect(HelpTopic.matching("mortgage", locale: Locale(identifier: "en")).isEmpty)
    }
}
