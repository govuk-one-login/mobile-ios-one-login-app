import DesignSystem
import GDSAnalytics
import Networking
@testable import OneLogin
import SecureStore
import Testing
import UIKit

extension SettingsCoordinator {
    static func make(mockNavigationController: UINavigationController? = nil,
                     mockAnalyticsService: MockAnalyticsService = MockAnalyticsService(),
                     mockSessionManager: SessionManager = MockSessionManager()) -> SettingsCoordinator {
        let root = mockNavigationController ?? UINavigationController()
        let window = UIWindow()
        let mockNetworkClient = NetworkClient()
        mockNetworkClient.authorizationProvider = MockAuthenticationProvider()
        let urlOpener = MockURLOpener()
        window.rootViewController = root
        window.makeKeyAndVisible()

        return SettingsCoordinator(root: root,
                                   analyticsService: mockAnalyticsService,
                                   sessionManager: mockSessionManager,
                                   networkingService: mockNetworkClient,
                                   urlOpener: urlOpener)
    }
}

@MainActor
struct SettingsCoordinatorTests {
    @Test
    func tabBarItem() {
        let sut: SettingsCoordinator = .make()
        // WHEN the SettingsCoordinator has started
        sut.start()
        let settingsTab = UITabBarItem(title: "Settings",
                                       image: UIImage(systemName: "gearshape.fill"),
                                       tag: 2)
        // THEN the bar button item of the root is correctly configured
        #expect(sut.root.tabBarItem.title == settingsTab.title)
        #expect(sut.root.tabBarItem.image == settingsTab.image)
        #expect(sut.root.tabBarItem.tag == settingsTab.tag)
    }
    
    @Test
    func didBecomeSelected() {
        let mockAnalyticsService = MockAnalyticsService()
        let sut: SettingsCoordinator = .make(mockAnalyticsService: mockAnalyticsService)
        #expect(mockAnalyticsService.eventsLogged.count == 0)
        sut.didBecomeSelected()
        let event = IconEvent(textKey: "app_settingsTitle")
        #expect(mockAnalyticsService.eventsLogged.count == 1)
        #expect(mockAnalyticsService.eventsLogged == [event.name.name])
        #expect(mockAnalyticsService.eventsParamsLogged == event.parameters)
    }
    
    @Test
    func openSignOutPage() throws {
        // WHEN the SettingsCoordinator is started
        let sut: SettingsCoordinator = .make()
        sut.start()
        // WHEN the openSignOutPage method is called
        sut.openSignOutPage()
        // THEN the presented view controller's view model is the SignOutConfirmationViewModel
        let presentedVC = try #require(sut.root.presentedViewController as? UINavigationController)
        let viewController = try #require(presentedVC.topViewController as? GDSScreen)
        #expect(viewController.viewModel is SignOutConfirmationViewModel)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func tapSignoutClearsData() async throws {
        let logoutNotifications = NotificationCenter.default.notifications(named: .userDidLogout).makeAsyncIterator()
        let mockSessionManager = MockSessionManager()
        let sut: SettingsCoordinator = .make(mockSessionManager: mockSessionManager)
        // GIVEN the user is on the signout page
        sut.start()
        // WHEN the openSignOutPage method is called
        sut.openSignOutPage()
        let presentedVC = try #require(sut.root.presentedViewController as? UINavigationController)
        // WHEN the button on the screen is hit
        let viewController = try #require(presentedVC.topViewController as? GDSScreen)
        let viewModel = try #require(viewController.viewModel as? SignOutConfirmationViewModel)
        let signOutButton = viewModel.movableFooter.first as? GDSButtonViewModel
        signOutButton?.buttonAction.perform()
        
        // THEN clear all session data is called
        #expect(await logoutNotifications.next() != nil)
        #expect(mockSessionManager.didCallClearAllSessionData)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func tapSignOut_errors() async throws {
        // GIVEN an error is returned from clearAllSessionData
        let (presentations, continuation) = AsyncStream.makeStream(of: UIViewController.self)
        let mockNavigationController = MockNavigationControllerExpectation(presentAsFunction: { vc, _, _ in
            continuation.yield(vc)
        })
        let mockSessionManager = MockSessionManager()
        let mockSessionManagerExpectation = MockSessionManagerExpectation(sessionManager: mockSessionManager)
        mockSessionManager.errorFromClearAllSessionData = MockWalletError.cantDelete
        let sut: SettingsCoordinator = .make(mockNavigationController: mockNavigationController,
                                             mockSessionManager: mockSessionManagerExpectation)

        // GIVEN the user is on the signout page
        sut.start()
        // WHEN the openSignOutPage method is called
        sut.openSignOutPage()
        let presentedVC = try #require(sut.root.presentedViewController as? UINavigationController)
        // WHEN the user signs out
        let viewController = try #require(presentedVC.topViewController as? GDSScreen)
        let viewModel = try #require(viewController.viewModel as? SignOutConfirmationViewModel)
        let signOutButton = viewModel.movableFooter.first as? GDSButtonViewModel
        signOutButton?.buttonAction.perform()
        
        // AND the sign out confirmation and then the error screen are presented
        var iterator = presentations.makeAsyncIterator()
        _ = await iterator.next()
        let errorScreen = await iterator.next()

        // THEN the presented sign out error screen is shown
        let vc = try #require(errorScreen as? GDSScreen)
        #expect(vc.viewModel is SignOutErrorViewModel)
    }
    
    @Test
    func showDeveloperMenu() throws {
        let sut: SettingsCoordinator = .make()
        sut.start()
        // WHEN the showDeveloperMenu method is called
        sut.openDeveloperMenu()
        // THEN the presented view controller is the DeveloperMenuViewController
        let presentedViewController = try #require(sut.root.presentedViewController as? UINavigationController)
        #expect(presentedViewController.topViewController is DeveloperMenuViewController)
    }
}
