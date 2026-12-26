import Foundation
import Testing
@testable import Domain

/// Stored goal text must read back into its format, so the app can show it in another language.
struct PhraseTests {
    @Test func fillsInOrder() {
        #expect(Phrase("Gain %@ to %@", "2", "3 kg").english == "Gain 2 to 3 kg")
        #expect(Phrase("Keep Your Strength").english == "Keep Your Strength")
    }

    @Test func readsBackWhatItWrote() {
        let phrase = Phrase("Add %@ to %@", "5%", "Bench Press and Back Squat")
        #expect(Phrase.read(phrase.english, formats: GoalWriter.formats) == phrase)
    }

    @Test func theMoreSpecificFormatWins() {
        #expect(Phrase.read("Add 5% to Your Main Lifts", formats: GoalWriter.formats)?.format == "Add %@ to Your Main Lifts")
    }

    @Test func textWithoutAFormatIsNil() {
        #expect(Phrase.read("Keep Your Strength", formats: GoalWriter.formats) == nil)
    }

    @Test(arguments: TrainingGoal.allCases, [false, true])
    func everyGoalWithANumberReadsBack(goal: TrainingGoal, knowsLifts: Bool) {
        var a = PlanBuilderTests.example
        a.goal = goal
        if knowsLifts { a.experience = .experienced }
        for g in PlanBuilder.build(a).goals {
            for text in [g.title, g.detail] where !GoalWriter.fixedTexts.contains(text) {
                #expect(Phrase.read(text, formats: GoalWriter.formats)?.english == text, "\(text)")
            }
        }
    }

    /// Titles written before the formats existed read back the same way.
    @Test func olderTitlesReadBack() {
        #expect(Phrase.read("Gain 2 to 3 kg", formats: GoalWriter.formats)?.arguments == ["2", "3 kg"])
        #expect(Phrase.read("Walk 8,000 Steps", formats: GoalWriter.formats)?.arguments == ["8,000"])
    }
}
