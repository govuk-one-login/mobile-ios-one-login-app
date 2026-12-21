// swiftlint:disable file_length
import AppIntegrity
import Authentication
import DesignSystem
@testable import OneLogin
import SecureStore
import Testing
import UIKit

extension LoginCoordinator {
    static func make(mockNavigationController: UINavigationController = UINavigationController(),
                     mockAnalyticsService: MockAnalyticsService = MockAnalyticsService(),
                     mockSessionManager: SessionManager = MockSessionManager(),
                     mockNetworkMonitor: MockNetworkMonitor = MockNetworkMonitor(),
                     sessionState: AppSessionState = .notLoggedIn) -> LoginCoordinator {
        let appWindow = UIWindow()
        let mockAuthenticationService = MockAuthenticationService(sessionManager: mockSessionManager)
        appWindow.rootViewController = mockNavigationController
        appWindow.makeKeyAndVisible()

        return LoginCoordinator(appWindow: appWindow,
                               root: mockNavigationController,
                               analyticsService: mockAnalyticsService,
                               sessionManager: mockSessionManager,
                               networkMonitor: mockNetworkMonitor,
                               authService: mockAuthenticationService,
                               sessionState: sessionState,
                               serviceState: nil)
    }
    
    static func makeReauthLogin() -> LoginCoordinator {
        let mockSessionManager = MockSessionManager()
        mockSessionManager.isReturningUser = true
        
        return .make(mockSessionManager: mockSessionManager,
                     sessionState: .expired)
    }
}


enum AuthenticationError: Error {
    case generic
}

@MainActor
struct LoginCoordinatorTests {
    func given(errorFromStartSession: Error,
               when: (LoginCoordinator) -> Void) async throws -> GDSScreenViewModel {
        let (authSessionStarted, startContinuation) = AsyncStream.makeStream(of: Void.self)
        let (viewControllerPushed, pushContinuation) = AsyncStream.makeStream(of: Void.self)

        // GIVEN the authentication session returns an error
        let mockNavigationController = MockNavigationControllerExpectation(pushViewControllerAsFunction: { _, _ in
            pushContinuation.yield()
        })
        let mockSessionManager = MockSessionManager()
        let mockSessionManagerExpectation = MockSessionManagerExpectation(sessionManager: mockSessionManager, didStartAuthSessionAsFunction: { _, _ in
            startContinuation.yield()
        })
        
        mockSessionManager.errorFromStartSession = errorFromStartSession
        let sut: LoginCoordinator = .make(mockNavigationController: mockNavigationController, mockSessionManager: mockSessionManagerExpectation)

        when(sut)

        var startIterator = authSessionStarted.makeAsyncIterator()
        var pushIterator = viewControllerPushed.makeAsyncIterator()
        _ = await startIterator.next()
        _ = await pushIterator.next()
        #expect(mockSessionManager.didCallStartSession)
        
        let vc = try #require(mockNavigationController.topViewController as? GDSScreen)
        
        return vc.viewModel
    }
    
    func given(errorFromStartSession: Error,
               repeats count: Int,
               when: (LoginCoordinator) -> Void,
               then: (_ count: Int, _ topViewController: UIViewController?) throws -> Void) async rethrows {
        let mockNavigationController = MockNavigationControllerExpectation()
        let mockSessionManager = MockSessionManager()
        mockSessionManager.errorFromStartSession = errorFromStartSession
        let mockSessionManagerExpectation = MockSessionManagerExpectation(sessionManager: mockSessionManager)
        
        let sut: LoginCoordinator = .make(mockNavigationController: mockNavigationController, mockSessionManager: mockSessionManagerExpectation)

        for count in 1...count {
            let (authSessionStarted, startContinuation) = AsyncStream.makeStream(of: Void.self)
            mockSessionManagerExpectation.didStartAuthSessionAsFunction = { _, _ in
                startContinuation.yield()
            }
            
            mockSessionManager.didCallStartSession = false
            
            let (viewControllerPushed, pushContinuation) = AsyncStream.makeStream(of: Void.self)
            mockNavigationController.pushViewControllerAsFunction = { _, _ in
                pushContinuation.yield()
            }
            
            when(sut)
            
            var startIterator = authSessionStarted.makeAsyncIterator()
            var pushIterator = viewControllerPushed.makeAsyncIterator()
            _ = await startIterator.next()
            _ = await pushIterator.next()
            #expect(mockSessionManager.didCallStartSession)
            
            try then(count, mockNavigationController.topViewController)
        }
    }

    // MARK: Login
    @Test
    func start() {
        let sut: LoginCoordinator = .make()
        // WHEN the LoginCoordinator is started
        sut.start()
        // THEN the visible view controller should be the OneLoginIntroViewModel
        #expect(sut.root.viewControllers.count == 1)
        #expect(sut.root.topViewController is GDSScreen)
        #expect((sut.root.topViewController as? GDSScreen)?.viewModel is OneLoginIntroViewModel)
    }
    
    @Test
    func start_reauth() throws {
        // WHEN the LoginCoordinator is started in a reauth flow
        let sut: LoginCoordinator = .makeReauthLogin()
        sut.start()
        // THEN the user sees the session expired screen
        #expect(sut.root.viewControllers.count == 1)
        // THEN the visible view controller should be the GDSScreen
        let screen = try #require(sut.root.topViewController as? GDSScreen)
        // THEN the visible view controller's view model should be the SignInAgainViewModel
        #expect(screen.viewModel is SignInAgainViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func authenticate_launchAuthenticationService() async {
        let (started, continuation) = AsyncStream.makeStream(of: Void.self)
        let mockSessionManager = MockSessionManager()
        let mockSessionManagerExpectation = MockSessionManagerExpectation(sessionManager: mockSessionManager, didStartAuthSessionAsFunction: { _, _ in
            continuation.yield()
        })
        
        let sut: LoginCoordinator = .make(mockSessionManager: mockSessionManagerExpectation)
        
        // WHEN the LoginCoordinator's authenticate method is called
        sut.authenticate()
        // THEN the AuthenticationService should be launched
        var iterator = started.makeAsyncIterator()
        _ = await iterator.next()
        #expect(mockSessionManager.didCallStartSession)
    }
    
    @Test
    func authenticate_noNetwork() throws {
        let mockNetworkMonitor = MockNetworkMonitor()
        mockNetworkMonitor.isConnected = false
        
        let sut: LoginCoordinator = .make(mockNetworkMonitor: mockNetworkMonitor)
        // GIVEN the network is not connected
        // WHEN the LoginCoordinator's authenticate method is called
        sut.authenticate()
        // THEN the visible view controller should be the GDSScreen
        let errorScreen = try #require(sut.root.topViewController as? GDSScreen)
        // THEN the visible view controller's view model should be the NetworkConnectionErrorViewModel
        #expect(errorScreen.viewModel is NetworkConnectionErrorViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService() async {
        let (started, continuation) = AsyncStream.makeStream(of: Void.self)
        let mockSessionManager = MockSessionManager()
        let mockSessionManagerExpectation = MockSessionManagerExpectation(sessionManager: mockSessionManager,
                                                                          didStartAuthSessionAsFunction: { _, _ in
            continuation.yield()
        })
        
        let sut: LoginCoordinator = .make(mockSessionManager: mockSessionManagerExpectation)
        
        // WHEN the LoginCoordinator's launchAuthenticationService method is called
        sut.launchAuthenticationService()
        // THEN the AuthenticationService should be launched
        var iterator = started.makeAsyncIterator()
        _ = await iterator.next()
        #expect(mockSessionManager.didCallStartSession)
    }
    
    @Test
    func handleUniversalLink_catchAllError() throws {
        let navigationController = UINavigationController()
        let sut: LoginCoordinator = .make(mockNavigationController: navigationController)
        // GIVEN the authentication session returns a generic error
        let callbackURL = try #require(URL(string: "https://www.test.com"))
        // WHEN the LoginCoordinator's handleUniversalLink method is called
        sut.handleUniversalLink(callbackURL)
        // THEN the visible view controller should be the GDSScreen
        let vc = try #require(navigationController.topViewController as? GDSScreen)
        // THEN the visible view controller's view model should be the GenericErrorViewModel
        #expect(vc.viewModel is GenericErrorViewModel)
    }
    
    // MARK: Coordinator flow
    @Test
    func promptForAnalyticsPermissions() {
        let sut: LoginCoordinator = .make()
        sut.start()
        // WHEN the promptForAnalyticsPermissions method is called
        sut.loginCoordinatorDidDisplay()
        // THEN the OnboardingCoordinator should be launched
        #expect(sut.childCoordinators[0] is OnboardingCoordinator)
        let vc = sut.root.presentedViewController?.children[0] as? GDSScreen
        #expect(vc != nil)
        #expect(vc?.viewModel is AnalyticsPreferenceViewModel)
    }
    
    @Test
    func skip_promptForAnalyticsPermissions() {
        let mockAnalyticsService = MockAnalyticsService()
        let sut: LoginCoordinator = .make(mockAnalyticsService: mockAnalyticsService)
        sut.start()
        // GIVEN the the user has accepted analytics permissions and sessionState = .notLoggedIn
        mockAnalyticsService.analyticsPreferenceStore.hasAcceptedAnalytics = true
        // WHEN the promptForAnalyticsPermissions method is called
        sut.loginCoordinatorDidDisplay()
        // THEN the OnboardingCoordinator will not be launched
        #expect(sut.childCoordinators.count == 0)
    }
    
    @Test
    func showLogOutConfirmation() {
        // WHEN the LoginCoordinator is started with a userLogOut authState
        let sut: LoginCoordinator = .make(sessionState: .userLogOut)
        sut.start()
        // WHEN the promptForAnalyticsPermissions method is called
        sut.loginCoordinatorDidDisplay()
        // THEN the log out confirmation screen should be shown
        #expect(sut.root.presentedViewController is GDSScreen)
        #expect((sut.root.presentedViewController as? GDSScreen)?.viewModel is SignOutSuccessfulViewModel)
    }
    
    @Test
    func showSystemLogOutConfirmation() {
        // WHEN the LoginCoordinator is started with a userLogOut authState
        let sut: LoginCoordinator = .make(sessionState: .systemLogOut)
        
        sut.start()
        // WHEN the promptForAnalyticsPermissions method is called
        sut.loginCoordinatorDidDisplay()
        // THEN the log out confirmation screen should be shown
        #expect(sut.root.presentedViewController is GDSScreen)
        #expect((sut.root.presentedViewController as? GDSScreen)?.viewModel is DataDeletedWarningViewModel)
    }
    
    @Test
    func launchEnrolmentCoordinator() {
        let sut: LoginCoordinator = .make()
        // WHEN the LoginCoordinator's launchEnrolmentCoordinator method is called with the local authentication context
        sut.launchEnrolmentCoordinator()
        // THEN the LoginCoordinator should have an EnrolmentCoordinator as it's only child coordinator
        #expect(sut.childCoordinators.count == 1)
        #expect(sut.childCoordinators[0] is EnrolmentCoordinator)
    }
}

// MARK: Authentication errors
extension LoginCoordinatorTests {
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_sessionMismatch() async throws {
        // GIVEN the authentication session returns a sessionMismatch error
        let viewModel = try await given(errorFromStartSession: PersistentSessionError(.sessionMismatch), when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })

        // THEN the visible view controller's view model should be the DataDeletedWarningViewModel
        #expect(viewModel is DataDeletedWarningViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_cannotDeleteData() async throws {
        // GIVEN the authentication session returns a cannotDeleteData error
        let errorFromStartSession = PersistentSessionError(.cannotDeleteData,
                                                                          originalError: MockWalletError.cantDelete)
        let viewModel = try await given(errorFromStartSession: errorFromStartSession, when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })

        // THEN the visible view controller's view model should be the RecoverableLoginErrorViewModel
        #expect(viewModel is RecoverableLoginErrorViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_idTokenNotStored() async throws {
        // GIVEN the authentication session returns a idTokenNotStored error
        let viewModel = try await given(errorFromStartSession: PersistentSessionError(.idTokenNotStored), when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })

        // THEN the visible view controller's view model should be the GenericErrorViewModel
        #expect(viewModel is GenericErrorViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_accessDenied() async throws {
        // GIVEN the authentication session returns an access denied error
        let viewModel = try await given(errorFromStartSession: LoginError(.authorizationAccessDenied), when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })

        // THEN the visible view controller's view model should be the DataDeletedWarningViewModel
        #expect(viewModel is DataDeletedWarningViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_network() async throws {
        // GIVEN the authentication session returns a network error
        let viewModel = try await given(errorFromStartSession: LoginError(.network), when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })

        // THEN the visible view controller's view model should be the NetworkConnectionErrorViewModel
        #expect(viewModel is NetworkConnectionErrorViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_authInvalidRequest() async throws {
        // GIVEN the authentication session returns an invalidRequest error
        let viewModel = try await given(errorFromStartSession: LoginError(.authorizationInvalidRequest), when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })

        // THEN the visible view controller's view model should be the UnrecoverableLoginErrorViewModel
        #expect(viewModel is UnrecoverableLoginErrorViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_authUnauthorizedClient() async throws {
        // GIVEN the authentication session returns an unauthorizedClient error
        let viewModel = try await given(errorFromStartSession: LoginError(.authorizationUnauthorizedClient), when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })

        // THEN the visible view controller's view model should be the UnrecoverableLoginErrorViewModel
        #expect(viewModel is UnrecoverableLoginErrorViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_unsupportedResponse() async throws {
        // GIVEN the authentication session returns an unsupportedResponseType error
        let viewModel = try await given(errorFromStartSession: LoginError(.authorizationUnsupportedResponseType), when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })

        // THEN the visible view controller's view model should be the UnrecoverableLoginErrorViewModel
        #expect(viewModel is UnrecoverableLoginErrorViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_authInvalidScope() async throws {
        // GIVEN the authentication session returns an invalidScope error
        let viewModel = try await given(errorFromStartSession: LoginError(.authorizationInvalidScope), when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })

        // THEN the visible view controller's view model should be the UnrecoverableLoginErrorViewModel
        #expect(viewModel is UnrecoverableLoginErrorViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_temporarilyUnavailable() async throws {
        // GIVEN the authentication session returns an temporarilyUnavailable error
        let viewModel = try await given(errorFromStartSession: LoginError(.authorizationTemporarilyUnavailable), when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })

        // THEN the visible view controller's view model should be the UnrecoverableLoginErrorViewModel
        #expect(viewModel is UnrecoverableLoginErrorViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_tokenInvalidRequest() async throws {
        // GIVEN the authentication session returns an invalidRequest error
        let viewModel = try await given(errorFromStartSession: LoginError(.tokenInvalidRequest), when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })

        // THEN the visible view controller's view model should be the UnrecoverableLoginErrorViewModel
        #expect(viewModel is UnrecoverableLoginErrorViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_tokenUnauthorizedClient() async throws {
        // GIVEN the authentication session returns an tokenUnauthorizedClient error
        let viewModel = try await given(errorFromStartSession: LoginError(.tokenUnauthorizedClient), when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })

        // THEN the visible view controller's view model should be the UnrecoverableLoginErrorViewModel
        #expect(viewModel is UnrecoverableLoginErrorViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_tokenInvalidScope() async throws {
        // GIVEN the authentication session returns an tokenInvalidScope error
        let viewModel = try await given(errorFromStartSession: LoginError(.tokenInvalidScope), when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })
        // THEN the visible view controller's view model should be the UnrecoverableLoginErrorViewModel
        #expect(viewModel is UnrecoverableLoginErrorViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_invalidClient() async throws {
    // GIVEN the authentication session returns an tokenInvalidClient error
        let viewModel = try await given(errorFromStartSession: LoginError(.tokenInvalidClient), when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })

        // THEN the visible view controller's view model should be the UnrecoverableLoginErrorViewModel
        #expect(viewModel is UnrecoverableLoginErrorViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_invalidGrant() async throws {
        // GIVEN the authentication session returns an tokenInvalidGrant error
        let viewModel = try await given(errorFromStartSession: LoginError(.tokenInvalidGrant), when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })

        // THEN the visible view controller's view model should be the UnrecoverableLoginErrorViewModel
        #expect(viewModel is UnrecoverableLoginErrorViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_unsupportedGrant() async throws {
        // GIVEN the authentication session returns an tokenUnsupportedGrantType error
        let viewModel = try await given(errorFromStartSession: LoginError(.tokenUnsupportedGrantType), when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })

        // THEN the visible view controller's view model should be the UnrecoverableLoginErrorViewModel
        #expect(viewModel is UnrecoverableLoginErrorViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_clientError() async throws {
        // GIVEN the authentication session returns an tokenClientError error
        let viewModel = try await given(errorFromStartSession: LoginError(.tokenClientError), when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })

        // THEN the visible view controller's view model should be the UnrecoverableLoginErrorViewModel
        #expect(viewModel is UnrecoverableLoginErrorViewModel)
    }

    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_authServerError() async throws {
        let threeTimes = 3
        // GIVEN the authentication session returns a serverError error
        try await self.given(errorFromStartSession: LoginError(.authorizationServerError), repeats: threeTimes, when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        }, then: { attempt, vc in
            if attempt < threeTimes {
                // THEN the visible view controller's view model should be the RecoverableLoginErrorViewModel
                let vc = try #require(vc as? GDSScreen)
                #expect(vc.viewModel is RecoverableLoginErrorViewModel)
            } else {
                // 3rd server error should show non-recoverable error screen
                let vc = try #require(vc as? GDSScreen)
                #expect(vc.viewModel is UnrecoverableLoginErrorViewModel)
            }
        })
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_authUnknownError() async throws {
        // GIVEN the authentication session returns an authorizationUnknownError error
        let viewModel = try await given(errorFromStartSession: LoginError(.authorizationUnknownError), when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })

        // THEN the visible view controller's view model should be the RecoverableLoginErrorViewModel
        #expect(viewModel is RecoverableLoginErrorViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_tokenUnknownError() async throws {
        // GIVEN the authentication session returns an tokenUnknownError error
        let viewModel = try await given(errorFromStartSession: LoginError(.tokenUnknownError), when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })

        // THEN the visible view controller's view model should be the RecoverableLoginErrorViewModel
        #expect(viewModel is RecoverableLoginErrorViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_serverError() async throws {
        let threeTimes = 3
        try await self.given(errorFromStartSession: LoginError(.generalServerError), repeats: threeTimes, when: { sut in
            sut.launchAuthenticationService()
        }, then: { attempt, vc in
            if attempt < threeTimes {
                let vc = try #require(vc as? GDSScreen)
                #expect(vc.viewModel is RecoverableLoginErrorViewModel)
            } else {
                let vc = try #require(vc as? GDSScreen)
                #expect(vc.viewModel is UnrecoverableLoginErrorViewModel)
            }
        })
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_safariError() async throws {
        // GIVEN the authentication session returns an safariOpenError error
        let viewModel = try await given(errorFromStartSession: LoginError(.safariOpenError), when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })

        // THEN the visible view controller's view model should be the RecoverableLoginErrorViewModel
        #expect(viewModel is RecoverableLoginErrorViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_jwtFetchError() async throws {
        // GIVEN the authentication session returns an unableToFetchJWKs error
        let viewModel = try await given(errorFromStartSession: JWTVerifierError.unableToFetchJWKs, when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })

        // THEN the visible view controller's view model should be the RecoverableLoginErrorViewModel
        #expect(viewModel is RecoverableLoginErrorViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_jwtVerifyError() async throws {
        // GIVEN the authentication session returns an invalidJWTFormat error
        let viewModel = try await given(errorFromStartSession: JWTVerifierError.invalidJWTFormat, when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })

        // THEN the visible view controller's view model should be the RecoverableLoginErrorViewModel
        #expect(viewModel is RecoverableLoginErrorViewModel)
    }
}

// MARK: App integrity errors
extension LoginCoordinatorTests {
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_appIntegrityNetworkError() async throws {
        // GIVEN the authentication session returns an app integrity network error
        let errorFromStartSession = FirebaseAppCheckError(
            .network,
            reason: "test reason"
        )
        let viewModel = try await given(errorFromStartSession: errorFromStartSession, when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })

        // THEN the visible view controller's view model should be the AppIntegrityErrorViewModel
        #expect(viewModel is AppIntegrityErrorViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_appIntegrityUnknownError() async throws {
        // GIVEN the authentication session returns an app integrity unknown error
        let errorFromStartSession = FirebaseAppCheckError(
            .unknown,
            reason: "test reason"
        )
        let viewModel = try await given(errorFromStartSession: errorFromStartSession, when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })

        // THEN the visible view controller's view model should be the AppIntegrityErrorViewModel
        #expect(viewModel is AppIntegrityErrorViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_appIntegrityGenericError() async throws {
        // GIVEN the authentication session returns an app integrity generic error
        let errorFromStartSession = FirebaseAppCheckError(
            .generic,
            reason: "test reason"
        )
        let viewModel = try await given(errorFromStartSession: errorFromStartSession, when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })

        // THEN the visible view controller's view model should be the AppIntegrityErrorViewModel
        #expect(viewModel is AppIntegrityErrorViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_appIntegrityInvalidTokenError() async throws {
        // GIVEN the authentication session returns an app integrity invalid token error
        let errorFromStartSession = ClientAssertionError(
            .invalidToken,
            reason: "test reason"
        )
        let viewModel = try await given(errorFromStartSession: errorFromStartSession, when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })

        // THEN the visible view controller's view model should be the AppIntegrityErrorViewModel
        #expect(viewModel is AppIntegrityErrorViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_appIntegrityServerError() async throws {
        // GIVEN the authentication session returns an app integrity server error
        let errorFromStartSession = ClientAssertionError(
            .serverError,
            reason: "test reason"
        )
        let viewModel = try await given(errorFromStartSession: errorFromStartSession, when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })

        // THEN the visible view controller's view model should be the AppIntegrityErrorViewModel
        #expect(viewModel is AppIntegrityErrorViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_appIntegrityCantDecodeClientAssertionError() async throws {
        // GIVEN the authentication session returns an cant decode client assertion error
        let errorFromStartSession = ClientAssertionError(
            .cantDecodeClientAssertion,
            reason: "test reason"
        )
        let viewModel = try await given(errorFromStartSession: errorFromStartSession, when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })

        // THEN the visible view controller's view model should be the AppIntegrityErrorViewModel
        #expect(viewModel is AppIntegrityErrorViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_appIntegrityNotSupportedError() async throws {
        // GIVEN the authentication session returns an app integrity not supported error
        let errorFromStartSession = FirebaseAppCheckError(
            .notSupported,
            reason: "test reason"
        )
        let viewModel = try await given(errorFromStartSession: errorFromStartSession, when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })
        
        // THEN the visible view controller's view model should be the AppIntegrityErrorViewModel
        #expect(viewModel is AppIntegrityErrorViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_appIntegrityKeychainAccessError() async throws {
        // GIVEN the authentication session returns an app integrity keychain access error
        let errorFromStartSession = FirebaseAppCheckError(
            .keychainAccess,
            reason: "test reason"
        )
        let viewModel = try await given(errorFromStartSession: errorFromStartSession, when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })
        
        // THEN the visible view controller's view model should be the AppIntegrityErrorViewModel
        #expect(viewModel is AppIntegrityErrorViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_appIntegrityInvalidConfigurationError() async throws {
        // GIVEN the authentication session returns an app integrity invalid configuration error
        let errorFromStartSession = FirebaseAppCheckError(
            .invalidConfiguration,
            reason: "test reason"
        )
        let viewModel = try await given(errorFromStartSession: errorFromStartSession, when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })
        
        // THEN the visible view controller's view model should be the AppIntegrityErrorViewModel
        #expect(viewModel is AppIntegrityErrorViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_appIntegrityInvalidPublicKeyError() async throws {
        // GIVEN the authentication session returns an app integrity invalid public key error
        let errorFromStartSession = ClientAssertionError(
            .invalidPublicKey,
            reason: "test reason"
        )
        let viewModel = try await given(errorFromStartSession: errorFromStartSession, when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })

        // THEN the visible view controller's view model should be the AppIntegrityErrorViewModel
        #expect(viewModel is AppIntegrityErrorViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_appIntegrityCantGenerateProofOfPossessionPublicKeyJWK() async throws {
        // GIVEN the authentication session returns an app integrity cant generate a proof of possession public key error
        let errorFromStartSession = ProofOfPossessionError(
            .cantGenerateAttestationPublicKeyJWK,
            reason: "test reason"
        )
        let viewModel = try await given(errorFromStartSession: errorFromStartSession, when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })

        // THEN the visible view controller's view model should be the AppIntegrityErrorViewModel
        #expect(viewModel is AppIntegrityErrorViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_appIntegrityCantGenerateProofOfPossessionJWT() async throws {
        // GIVEN the authentication session returns an app integrity cant create attestation proof of possession error
        let errorFromStartSession = ProofOfPossessionError(
            .cantGenerateAttestationProofOfPossessionJWT,
            reason: "test reason"
        )
        let viewModel = try await given(errorFromStartSession: errorFromStartSession, when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })

        // THEN the visible view controller's view model should be the AppIntegrityErrorViewModel
        #expect(viewModel is AppIntegrityErrorViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_appIntegrityCantGenerateDemonstratingProofOfPossessionJWT() async throws {
        // GIVEN the authentication session returns an app integrity cant generate a DPoP public key error
        let errorFromStartSession = ProofOfPossessionError(
            .cantGenerateDemonstratingProofOfPossessionJWT,
            reason: "test reason"
        )
        let viewModel = try await given(errorFromStartSession: errorFromStartSession, when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })

        // THEN the visible view controller's view model should be the AppIntegrityErrorViewModel
        #expect(viewModel is AppIntegrityErrorViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_generic() async throws {
        // GIVEN the authentication session returns a generic error
        let errorFromStartSession = LoginError(.generic)
        let viewModel = try await given(errorFromStartSession: errorFromStartSession, when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })

        // THEN the visible view controller's view model should be the AppIntegrityErrorViewModel
        #expect(viewModel is GenericErrorViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func launchAuthenticationService_catchAllError() async throws {
        // GIVEN the authentication session returns a generic error
        let viewModel = try await given(errorFromStartSession: AuthenticationError.generic, when: { sut in
            // WHEN the LoginCoordinator's launchAuthenticationService method is called
            sut.launchAuthenticationService()
        })

        // THEN the visible view controller's view model should be the GenericErrorViewModel
        #expect(viewModel is GenericErrorViewModel)
    }
}
