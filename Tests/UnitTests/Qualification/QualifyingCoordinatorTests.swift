import Coordination
import DesignSystem
import Networking
@testable import OneLogin
import Testing
import UIKit

@MainActor
struct QualifyingCoordinatorTests {
    private let window: UIWindow
    private let mockQualifyingService: MockQualifyingService
    private let mockAnalyticsService: MockAnalyticsService
    private let mockSessionManager: MockSessionManager
    private let networkClient: NetworkClient
    private let sut: QualifyingCoordinator
    
    init() {
        window = UIWindow()
        mockQualifyingService = MockQualifyingService()
        mockAnalyticsService = MockAnalyticsService()
        mockSessionManager = MockSessionManager()
        mockSessionManager.walletStoreID = "12345"
        networkClient = NetworkClient()
        networkClient.authorizationProvider = MockAuthenticationProvider()
        
        sut = QualifyingCoordinator(appWindow: window,
                                    appQualifyingService: mockQualifyingService,
                                    analyticsService: mockAnalyticsService,
                                    sessionManager: mockSessionManager,
                                    networkingService: networkClient)
    }

    // MARK: - App State updates
    @Test
    func start_displaysLoadingScreen() {
        // GIVEN I open the app
        sut.start()
        // THEN there should be no screen on the app window
        #expect(window.rootViewController == nil)
    }
    
    @Test
    func unconfirmedApp_remainsOnLoadingScreen() {
        // GIVEN I reopen the app
        // WHEN I have not yet received a result from `appInfo`
        sut.didChangeAppInfoState(state: .notChecked)
        // THEN there should be no screen on the app window
        #expect(window.rootViewController == nil)
    }
    
    @Test
    func appUnavailable_displaysAppUnavailableScreen() throws {
        // GIVEN I reopen the app
        // WHEN I receive an App Unavailable result from `appInfo`
        sut.didChangeAppInfoState(state: .unavailable)
        // THEN I am shown the App Unavailable screen
        let vc = try #require(
            window.rootViewController as? GDSScreen
        )
        #expect(vc.viewModel is AppUnavailableViewModel)
    }
    
    @Test
    func outdatedApp_displaysUpdateAppScreen() throws {
        // GIVEN I reopen the app
        // WHEN I receive an App outdated result from `appInfo`
        sut.didChangeAppInfoState(state: .outdated)
        // THEN I am shown the Update Required screen
        let vc = try #require(
            window.rootViewController as? GDSScreen
        )
        #expect(vc.viewModel is UpdateAppViewModel)
    }
    
    @Test
    func appOffline_displaysNetworkErrorScreen() throws {
        // GIVEN I reopen the app
        // AND I receive an offline result from `appInfo`
        sut.didChangeAppInfoState(state: .offline)
        // THEN I am shown the Network Error screen
        let vc = try #require(
            window.rootViewController as? GDSScreen
        )
        #expect(vc.viewModel is NetworkConnectionErrorViewModel)
    }
    
    @Test
    func networkError_buttonAction() throws {
        sut.didChangeAppInfoState(state: .offline)
        
        let vc = try #require(
            window.rootViewController as? GDSScreen
        )
        let button = vc.viewModel.movableFooter.first as? GDSButtonViewModel
        button?.buttonAction.perform()
        
        #expect(mockQualifyingService.didCallInitiate)
    }

    // MARK: - User State updates
    @Test
    func confirmedUser_displaysMainView() throws {
        // WHEN I authenticate as a valid user
        sut.didChangeSessionState(state: .loggedIn)
        // THEN I am shown the Main View
        let tabManagerCoordinator = try #require(sut.childCoordinators
            .lazy
            .compactMap { $0 as? TabManagerCoordinator }
            .first)
        #expect(window.rootViewController === tabManagerCoordinator.root)
        #expect(window.rootViewController is GDSOrientationLockingTabBarController)
    }
    
    @Test
    func unconfirmedUser_seesTheLoginScreen() throws {
        // WHEN I have no session
        sut.didChangeSessionState(state: .notLoggedIn)
        // THEN I am shown the Login Coordinator
        let loginCoordinator = try #require(sut.childCoordinators
            .lazy
            .compactMap { $0 as? LoginCoordinator }
            .first)
        #expect(window.rootViewController === loginCoordinator.root)
    }
    
    @Test
    func expiredUser_seesTheLoginScreen() throws {
        // WHEN my session has expired
        sut.didChangeSessionState(state: .expired)
        // THEN I am shown the Login Coordinator
        let loginCoordinator = try #require(sut.childCoordinators
            .lazy
            .compactMap { $0 as? LoginCoordinator }
            .first)
        #expect(window.rootViewController === loginCoordinator.root)
    }
    
    @Test
    func failedUser_seesTheUnableToLoginScreen() throws {
        // WHEN I fail to login
        enum MockLoginError: Error, LocalizedError {
            case failed
            
            var errorDescription: String? {
                "Unable to login"
            }
        }
        
        sut.didChangeSessionState(state: .failed(MockLoginError.failed))
        // THEN I am shown the Login Error screen
        let vc = try #require(
            window.rootViewController as? GDSScreen
        )
        let viewModel = try #require(vc.viewModel as? UnrecoverableLoginErrorViewModel)
        #expect(viewModel.errorDescription == "Unable to login")
    }
    
    @Test
    func appIntegrityCheckFailed_displaysErrorScreen() throws {
        // WHEN an account intervention notfication is posted
        sut.didChangeSessionState(state: .appIntegrityCheckFailed)
        
        // THEN I am shown an error
        let vc = try #require(
            window.rootViewController as? GDSScreen
        )
        #expect(vc.viewModel is AppIntegrityErrorViewModel)
    }
    
    @Test
    func handleUniversalLink_Wallet() async throws {
        // WHEN I open the app
        sut.start()
        // GIVEN I open the app with a wallet deeplink
        let deeplink = try #require(URL(string: "google.co.uk/wallet"))
        sut.handleUniversalLink(deeplink)
        // THEN the wallet deeplink should be stored
        #expect(sut.deeplink == deeplink)
        // GIVEN the user has authenticated
        sut.didChangeSessionState(state: .loggedIn)
        // THEN the deeplink should be consumed
        for _ in 0..<50 where sut.deeplink != nil {
            try await Task.sleep(for: .milliseconds(100))
        }
        #expect(sut.deeplink == nil)
    }
}
