import AppSecurity
import Core
import Testing

@testable import LoginFeature

@MainActor
struct LoginViewModelTests {
    private func makeModel(
        auth: FakeAuth = FakeAuth(),
        device: FakeDevice = FakeDevice(),
        onSignedIn: @escaping @MainActor () -> Void = {}
    ) -> LoginViewModel {
        let store = SessionTokenStore(secrets: InMemorySecretStore(), biometricKeys: InMemoryBiometricKeyStore())
        return LoginViewModel(signIn: SignInUseCase(auth: auth, session: store), device: device, onSignedIn: onSignedIn)
    }

    @Test func cannotSubmitWithEmptyFields() {
        let model = makeModel()
        #expect(!model.canSubmit)
        model.username = "  "
        model.password = "x"
        #expect(!model.canSubmit)
    }

    @Test func success_trimsTheUsernameAndClearsThePassword() async {
        let auth = FakeAuth()
        var signedIn = false
        let model = makeModel(auth: auth) { signedIn = true }
        model.username = " alex.demo "
        model.password = "coinflip-demo"

        await model.submit()

        #expect(signedIn)
        #expect(model.password.isEmpty)
        #expect(await auth.received == [Credentials(username: "alex.demo", password: "coinflip-demo")])
    }

    @Test func wrongCredentials_showTheMessageAndClearThePassword() async {
        let model = makeModel(auth: FakeAuth(.failure(.invalidCredentials)))
        model.username = "alex.demo"
        model.password = "wrong"

        await model.submit()

        #expect(model.error == SignInError.invalidCredentials.feedback)
        #expect(model.password.isEmpty)
        #expect(model.username == "alex.demo")
    }

    @Test func withoutDevicePasscode_signInIsBlockedAndNothingIsSent() async {
        let auth = FakeAuth()
        let model = makeModel(auth: auth, device: FakeDevice(passcode: false))
        model.username = "alex.demo"
        model.password = "coinflip-demo"

        await model.submit()

        #expect(model.passcodeMissing)
        #expect(!model.canSubmit)
        #expect(await auth.received.isEmpty)
    }
}
