import GDSAnalytics
import Networking
@testable import OneLogin
import Testing
import UIKit

@MainActor
struct HomeCoordinatorTests {
    let mockAnalyticsService: MockAnalyticsService
    let mockNetworkClient: NetworkClient
    let sut: HomeCoordinator
    
    init() {
        mockAnalyticsService = MockAnalyticsService()
        mockNetworkClient = NetworkClient()
        mockNetworkClient.authorizationProvider = MockAuthenticationProvider()
        sut = HomeCoordinator(analyticsService: mockAnalyticsService,
                              networkingService: mockNetworkClient)
    }
    
    @Test
    func tabBarItem() {
        // WHEN the HomeCoordinator has started
        sut.start()
        // THEN the bar button item of the root is correctly configured
        let homeTab = UITabBarItem(title: "Home",
                                   image: UIImage(systemName: "house.fill"),
                                   tag: 0)
        #expect(sut.root.tabBarItem.title == homeTab.title)
        #expect(sut.root.tabBarItem.image == homeTab.image)
        #expect(sut.root.tabBarItem.tag == homeTab.tag)
    }
    
    @Test
    func didBecomeSelected() {
        #expect(mockAnalyticsService.eventsLogged.count == 0)
        sut.didBecomeSelected()
        let event = IconEvent(textKey: "app_homeTitle")
        #expect(mockAnalyticsService.eventsLogged.count == 1)
        #expect(mockAnalyticsService.eventsLogged == [event.name.name])
        #expect(mockAnalyticsService.eventsParamsLogged == event.parameters)
        #expect(mockAnalyticsService.additionalParameters[OLTaxonomyKey.level2] as? String == nil)
        #expect(mockAnalyticsService.additionalParameters[OLTaxonomyKey.level3] as? String == nil)
    }
}
