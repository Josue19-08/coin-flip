import Testing

@testable import Core

struct UserProfileTests {
    @Test(arguments: [("Alex Demo", "AD", "Alex"), ("Sam", "S", "Sam"), ("ana maría ruiz", "AM", "ana")])
    func initialsAndFirstName(name: String, initials: String, firstName: String) {
        let profile = UserProfile(displayName: name)
        #expect(profile.initials == initials)
        #expect(profile.firstName == firstName)
    }
}
