import Testing
@testable import FauconConvert

struct AppInfoTests {
    @Test func displayNameIsNotEmpty() {
        #expect(!AppInfo.displayName.isEmpty)
    }

    @Test func feedbackEmailLooksValid() {
        #expect(AppInfo.feedbackEmail.contains("@"))
    }

    @Test func navigationItemsCoverAllGroups() {
        let groups = Set(NavigationItem.allCases.map(\.group))
        #expect(groups == Set(NavigationGroup.allCases))
    }
}
