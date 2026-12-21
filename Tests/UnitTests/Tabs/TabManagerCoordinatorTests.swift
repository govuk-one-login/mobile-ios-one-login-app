import DesignSystem
import GDSAnalytics
import Networking
@testable import OneLogin
import Testing
import UIKit

@MainActor
struct TabManagerCoordinatorTests {
    let tabBarController: UITabBarController
    let mockAnalyticsService: MockAnalyticsService
    let mockSessionManager: MockSessionManager
    let sut: TabManagerCoordinator
    
    init() {
        tabBarController = UITabBarController()
        mockAnalyticsService = MockAnalyticsService()
        mockSessionManager = MockSessionManager()
        mockSessionManager.walletStoreID = "12345"
        let networkClient = NetworkClient()
        networkClient.authorizationProvider = MockAuthenticationProvider()
        sut = TabManagerCoordinator(root: tabBarController,
                                    analyticsService: mockAnalyticsService,
                                    networkingService: networkClient,
                                    sessionManager: mockSessionManager)
    }
    
    @Test
    func start() async {
        // WHEN the TabManagerCoordinator is started
        sut.start()
        await sut.addTabTask?.value
        // THEN the TabManagerCoordinator should have child coordinators
        #expect(sut.childCoordinators.count == 3)
        #expect(sut.childCoordinators[0] is HomeCoordinator)
        #expect(sut.childCoordinators[1] is WalletCoordinator)
        #expect(sut.childCoordinators[2] is SettingsCoordinator)
        // AND background should be clear
        #expect(sut.root.tabBar.backgroundColor == .clear)
    }
    
    @Test
    func handleUniversalLink() async throws {
        sut.start()
        await sut.addTabTask?.value
        // WHEN the handleUniversalLink receives a deeplink
        let deeplink = try #require(URL(string: "google.co.uk/wallet"))
        await sut.handleUniversalLink(deeplink)
        // THEN the wallet tab should be added and the selected index should be 1
        #expect(sut.childCoordinators.contains(where: { $0 is WalletCoordinator }))
        #expect(sut.root.selectedIndex == 1)
    }
    
    @Test
    func tabSwitching() async {
        sut.start()
        await sut.addTabTask?.value
        // start with home tab selected
        sut.root.selectedIndex = 0
        sut.updateSelectedTabIndex()
        #expect(sut.selectedTabIndex == 0)
        #expect(sut.isTabAlreadySelected())
        
        sut.root.selectedIndex = 1
        #expect(!sut.isTabAlreadySelected())
    }
}
