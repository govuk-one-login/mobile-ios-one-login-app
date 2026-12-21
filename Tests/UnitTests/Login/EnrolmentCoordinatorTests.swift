import DesignSystem
import LocalAuthenticationWrapper
@testable import OneLogin
import SecureStore
import Testing
import UIKit

@MainActor
struct EnrolmentCoordinatorTests {
    private let navigationController: UINavigationController
    private let mockAnalyticsService: MockAnalyticsService
    private let mockSessionManager: MockSessionManager
    private let mockLocalAuthManager: MockLocalAuthManager
    private let sut: EnrolmentCoordinator
    
    init() throws {
        navigationController = .init()
        mockAnalyticsService = MockAnalyticsService()
        mockSessionManager = MockSessionManager()

        mockLocalAuthManager = try #require(
            mockSessionManager.localAuthentication as? MockLocalAuthManager
        )

        sut = EnrolmentCoordinator(root: navigationController,
                                   analyticsService: mockAnalyticsService,
                                   sessionManager: mockSessionManager,
                                   localAuthContext: mockLocalAuthManager)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func start_deviceLocalAuthSet_none() async {
        let notifications = NotificationCenter.default.notifications(named: .enrolmentComplete).makeAsyncIterator()
        // GIVEN the local authentication's biometry type is none
        mockLocalAuthManager.type = .none
        // WHEN the EnrolmentCoordinator is started
        sut.start()
        // THEN the enrolment complete notification is fired
        #expect(await notifications.next() != nil)
    }
    
    @Test(.timeLimit(.minutes(1)))
    func start_deviceLocalAuthSet_passcodeOnly() async {
        let notifications = NotificationCenter.default.notifications(named: .enrolmentComplete).makeAsyncIterator()
        // GIVEN the local authentication's biometry type is passcode
        mockLocalAuthManager.type = .passcode
        // WHEN the EnrolmentCoordinator is started
        sut.start()
        // THEN the enrolment complete notification is fired
        #expect(await notifications.next() != nil)
    }
    
    @Test
    func start_deviceLocalAuthSet_touchID() throws {
        // GIVEN the local authentication's biometry type is touch id
        mockLocalAuthManager.type = .touchID
        // WHEN the EnrolmentCoordinator is started
        sut.start()
        // THEN the 'touch id information' screen is shown
        #expect(navigationController.viewControllers.count == 1)
        let vc = try #require(navigationController.topViewController as? GDSScreen)
        #expect(vc.viewModel is BiometricsEnrolmentViewModel)
    }
    
    @Test
    func start_deviceLocalAuthSet_faceID() throws {
        // GIVEN the local authentication's biometry type is face id
        mockLocalAuthManager.type = .faceID
        // WHEN the EnrolmentCoordinator is started
        sut.start()
        // THEN the 'face id information' screen is shown
        #expect(navigationController.viewControllers.count == 1)
        let vc = try #require(navigationController.topViewController as? GDSScreen)
        #expect(vc.viewModel is BiometricsEnrolmentViewModel)
    }
}
