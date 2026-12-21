@testable import DesignSystem
import GDSAnalytics
@testable import OneLogin
import Testing
import UIKit

@MainActor
struct SettingsTabViewModelTests {
    var mockAnalyticsService: MockAnalyticsService!
    var mockSessionManager: MockSessionManager!
    var mockUrlOpener: MockURLOpener!
    var sut: SettingsTabViewModel!
    
    init() {
        mockAnalyticsService = MockAnalyticsService()
        mockSessionManager = MockSessionManager()
        mockUrlOpener = MockURLOpener()
        sut = SettingsTabViewModel(analyticsService: mockAnalyticsService,
                                   userProvider: mockSessionManager,
                                   urlOpener: mockUrlOpener,
                                   openSignOutPage: {},
                                   openDeveloperMenu: {})
    }
    
    private func multiRow(at index: Int) throws -> GDSMultiRowViewModel {
        try #require(sut.body[index] as? GDSMultiRowViewModel)
    }
    
    private func text(at index: Int) throws -> GDSTextViewModel {
        try #require(sut.body[index] as? GDSTextViewModel)
    }
}

// MARK: - Screen configuration
extension SettingsTabViewModelTests {
    @Test
    func test_page() {
        #expect(sut.navigationTitle.stringKey == "app_settingsTitle")
        #expect(sut.rightBarButtonTitle == nil)
        #expect(sut.backButtonIsHidden)
        #expect(sut.backButtonTitle == nil)
        #expect(sut.didDismiss == nil)
    }
    
    @Test
    func test_layout() {
        #expect(sut.movableFooter.isEmpty)
        #expect(sut.footer.isEmpty)
        #expect(sut.backgroundColor == .systemGroupedBackground)
        #expect(sut.footerBackgroundColor == nil)
        #expect(sut.safeAreaEdgesToIgnore == .bottom)
    }
    
    @Test
    func test_body_count() {
        #if DEBUG
        #expect(sut.body.count == 10)
        #else
        #expect(sut.body.count == 9)
        #endif
    }
}

// MARK: - Manage details section
extension SettingsTabViewModelTests {
    @Test
    func test_manageDetails_profileRow() throws {
        let section = try multiRow(at: 0)
        #expect(section.rows.count == 2)
        
        let profileRow = section.rows[0]
        #expect(profileRow.title == GDSLocalisedString(stringKey: "app_settingsSignInDetailsTile", "app_nameString").value)
        #expect(profileRow.type == .tall)
        #expect(profileRow.action == nil)
        
        let footnote = try text(at: 1)
        #expect(footnote.title.stringKey == "app_settingsSignInDetailsFootnote")
    }
    
    @Test
    func test_manageDetails_showsUserEmail() throws {
        mockSessionManager.user.send(MockUser())
        let sut = SettingsTabViewModel(analyticsService: mockAnalyticsService,
                                       userProvider: mockSessionManager,
                                       urlOpener: mockUrlOpener,
                                       openSignOutPage: {},
                                       openDeveloperMenu: {})
        let section = try #require(sut.body[0] as? GDSMultiRowViewModel)
        #expect(section.rows[0].subtitle == "test@example.com")
    }
    
    @Test
    func test_manageDetails_signInDetailsLink() throws {
        let row = try multiRow(at: 0).rows[1]
        #expect(row.title == GDSLocalisedString(stringKey: "app_settingsSignInDetailsLink").value)
        #expect(row.type == .regular)
        
        #expect(!mockUrlOpener.didOpenURL)
        row.action?.perform()
        #expect(mockUrlOpener.didOpenURL)
        let event = LinkEvent(textKey: "app_settingsSignInDetailsTile",
                              variableKeys: "app_nameString",
                              linkDomain: AppEnvironment.manageAccountURL.absoluteString,
                              external: .false)
        #expect(mockAnalyticsService.eventsLogged == [event.name.name])
        #expect(mockAnalyticsService.eventsParamsLogged == event.parameters)
    }
}

// MARK: - Help section
extension SettingsTabViewModelTests {
    @Test
    func test_help_heading() throws {
        #expect(try text(at: 2).title.stringKey == "app_settingsSubtitle1")
    }
    
    @Test
    func test_help_rows() throws {
        let rows = try multiRow(at: 3).rows
        #expect(rows.map(\.title) == [
            GDSLocalisedString(stringKey: "app_proveYourIdentityLink").value,
            GDSLocalisedString(stringKey: "app_addDocumentsLink").value,
            GDSLocalisedString(stringKey: "app_contactLink", "app_nameString").value
        ])
        #expect(rows.allSatisfy { $0.type == .regular })
    }
    
    @Test
    func test_help_proveIdentityLink() throws {
        let row = try multiRow(at: 3).rows[0]
        row.action?.perform()
        #expect(mockUrlOpener.didOpenURL)
        let event = LinkEvent(textKey: "app_addDocumentsLink",
                              linkDomain: AppEnvironment.appHelpURL.absoluteString,
                              external: .false)
        #expect(mockAnalyticsService.eventsLogged == [event.name.name])
        #expect(mockAnalyticsService.eventsParamsLogged == event.parameters)
    }
    
    @Test
    func test_help_addDocumentsLink() throws {
        let row = try multiRow(at: 3).rows[1]
        row.action?.perform()
        #expect(mockUrlOpener.didOpenURL)
        let event = LinkEvent(textKey: "app_addDocumentsLink",
                              linkDomain: AppEnvironment.addingDocumentsURL.absoluteString,
                              external: .false)
        #expect(mockAnalyticsService.eventsLogged == [event.name.name])
        #expect(mockAnalyticsService.eventsParamsLogged == event.parameters)
    }
    
    @Test
    func test_help_contactLink() throws {
        let row = try multiRow(at: 3).rows[2]
        row.action?.perform()
        #expect(mockUrlOpener.didOpenURL)
        let event = LinkEvent(textKey: "app_contactLink",
                              variableKeys: "app_nameString",
                              linkDomain: AppEnvironment.contactURL.absoluteString,
                              external: .false)
        #expect(mockAnalyticsService.eventsLogged == [event.name.name])
        #expect(mockAnalyticsService.eventsParamsLogged == event.parameters)
    }
}

// MARK: - Analytics section
extension SettingsTabViewModelTests {
    @Test
    func test_analyticsToggle() throws {
        #expect(try text(at: 4).title.stringKey == "app_settingsSubtitle2")
        
        let rows = try multiRow(at: 5).rows
        #expect(rows.count == 1)
        #expect(rows[0].title == GDSLocalisedString(stringKey: "app_settingsAnalyticsToggle").value)
        #expect(rows[0].type == .regular)
        
        #expect(try text(at: 6).title.stringKey == "app_settingsAnalyticsToggleFootnote")
    }
}

// MARK: - Notices section
extension SettingsTabViewModelTests {
    @Test
    func test_notices_rows() throws {
        let rows = try multiRow(at: 7).rows
        #expect(rows.map(\.title) == [
            GDSLocalisedString(stringKey: "app_privacyNoticeLink2", "app_nameString").value,
            GDSLocalisedString(stringKey: "app_accessibilityStatement").value,
            GDSLocalisedString(stringKey: "app_termsAndConditionsLink").value
        ])
        #expect(rows.allSatisfy { $0.type == .regular })
    }
    
    @Test
    func test_notices_privacyNoticeLink() throws {
        let row = try multiRow(at: 7).rows[0]
        row.action?.perform()
        #expect(mockUrlOpener.didOpenURL)
        let event = LinkEvent(textKey: "app_privacyNoticeLink2",
                              variableKeys: "app_nameString",
                              linkDomain: AppEnvironment.privacyPolicyURL.absoluteString,
                              external: .false)
        #expect(mockAnalyticsService.eventsLogged == [event.name.name])
        #expect(mockAnalyticsService.eventsParamsLogged == event.parameters)
    }
    
    @Test
    func test_notices_accessibilityStatementLink() throws {
        let row = try multiRow(at: 7).rows[1]
        row.action?.perform()
        #expect(mockUrlOpener.didOpenURL)
        let event = LinkEvent(textKey: "app_accessibilityStatement",
                              linkDomain: AppEnvironment.accessibilityStatementURL.absoluteString,
                              external: .false)
        #expect(mockAnalyticsService.eventsLogged == [event.name.name])
        #expect(mockAnalyticsService.eventsParamsLogged == event.parameters)
    }
    
    @Test
    func test_notices_termsAndConditionsLink() throws {
        let row = try multiRow(at: 7).rows[2]
        row.action?.perform()
        #expect(mockUrlOpener.didOpenURL)
        let event = LinkEvent(textKey: "app_termsAndConditionsLink",
                              linkDomain: AppEnvironment.termsAndConditionsURL.absoluteString,
                              external: .false)
        #expect(mockAnalyticsService.eventsLogged == [event.name.name])
        #expect(mockAnalyticsService.eventsParamsLogged == event.parameters)
    }
}

// MARK: - Sign out and developer sections
extension SettingsTabViewModelTests {
    @Test
    func test_signOutRow() throws {
        var didOpenSignOutPage = false
        let sut = SettingsTabViewModel(analyticsService: mockAnalyticsService,
                                       userProvider: mockSessionManager,
                                       urlOpener: mockUrlOpener,
                                       openSignOutPage: {
            didOpenSignOutPage = true
        }, openDeveloperMenu: {})
        
        let section = try #require(sut.body[8] as? GDSMultiRowViewModel)
        let row = try #require(section.rows.first)
        #expect(row.title == GDSLocalisedString(stringKey: "app_signOutButton").value)
        #expect(row.type == .regular)
        
        #expect(!didOpenSignOutPage)
        row.action?.perform()
        #expect(didOpenSignOutPage)
        let event = ButtonEvent(textKey: "app_signOutButton")
        #expect(mockAnalyticsService.eventsLogged == [event.name.name])
        #expect(mockAnalyticsService.eventsParamsLogged == event.parameters)
    }
    
    #if DEBUG
    @Test
    func test_developerMenuRow() throws {
        var didOpenDeveloperMenu = false
        let sut = SettingsTabViewModel(analyticsService: mockAnalyticsService,
                                       userProvider: mockSessionManager,
                                       urlOpener: mockUrlOpener,
                                       openSignOutPage: {},
                                       openDeveloperMenu: {
            didOpenDeveloperMenu = true
        })
        
        let section = try #require(sut.body.last as? GDSMultiRowViewModel)
        let row = try #require(section.rows.first)
        #expect(row.title == "Developer Menu")
        #expect(row.type == .regular)
        
        #expect(!didOpenDeveloperMenu)
        row.action?.perform()
        #expect(didOpenDeveloperMenu)
    }
    #endif
}

// MARK: - Styling
extension SettingsTabViewModelTests {
    @Test
    func test_profileRow_styling() throws {
        let row = try multiRow(at: 0).rows[0]
        #expect(row.image == UIImage(named: "userAccountIcon"))
        #expect(row.titleColour == DesignSystem.Color.GDSRow.title)
        #expect(row.subtitleColour == RowType.tall.subtitleColour)
        #expect(row.iconStyle == nil)
    }
    
    @Test
    func test_sectionHeadings_styling() throws {
        for index in [2, 4] {
            let heading = try text(at: index)
            #expect(heading.titleFont == DesignSystem.Font.Base.bodySemiBold)
            #expect(heading.textColor == DesignSystem.Color.Text.primary)
        }
    }
    
    @Test
    func test_footnotes_styling() throws {
        for index in [1, 6] {
            let footnote = try text(at: index)
            #expect(footnote.titleFont == DesignSystem.Font.Base.footnote)
            #expect(footnote.textColor == DesignSystem.Color.Text.secondary)
        }
    }
    
    @Test
    func test_linkRows_showExternalLinkIcon() throws {
        let linkRows = try [multiRow(at: 0).rows[1]]
            + multiRow(at: 3).rows
            + multiRow(at: 7).rows
        #expect(linkRows.count == 7)
        #expect(linkRows.allSatisfy { $0.iconStyle == .arrowUpRight })
    }
    
    @Test
    func test_signOutRow_styling() throws {
        let row = try #require(multiRow(at: 8).rows.first)
        #expect(row.titleColour == .accent)
        #expect(row.iconStyle == nil)
    }
    
    @Test
    func test_sections_styling() throws {
        let sections = sut.body.compactMap { $0 as? GDSMultiRowViewModel }
        #if DEBUG
        #expect(sections.count == 6)
        #else
        #expect(sections.count == 5)
        #endif
        #expect(sections.allSatisfy { $0.backgroundColor == .secondarySystemGroupedBackground })
        #expect(sections.allSatisfy { $0.cornerRadius == DesignSystem.CornerRadius.row })
    }
}

// MARK: - Analytics and callbacks
extension SettingsTabViewModelTests {
    @Test
    func test_didAppear() {
        #expect(mockAnalyticsService.screenViews.count == 0)
        sut.didAppear?.perform()
        #expect(mockAnalyticsService.screenViews.count == 1)
        let screen = ScreenView(id: SettingsAnalyticsScreenID.settingsScreen.rawValue,
                                screen: SettingsAnalyticsScreen.settingsScreen,
                                titleKey: "app_settingsTitle")
        #expect(mockAnalyticsService.screenViews as? [ScreenView] == [screen])
        #expect(mockAnalyticsService.screenParamsLogged == screen.parameters)
        #expect(mockAnalyticsService.additionalParameters[OLTaxonomyKey.level2] as? String == OLTaxonomyValue.settings)
        #expect(mockAnalyticsService.additionalParameters[OLTaxonomyKey.level3] as? String == OLTaxonomyValue.undefined)
    }
    
    @Test
    func test_openSignOutPage() {
        var didOpenSignOutPage: Bool = false
        let sut = SettingsTabViewModel(analyticsService: mockAnalyticsService,
                                       userProvider: mockSessionManager,
                                       urlOpener: mockUrlOpener,
                                       openSignOutPage: {
            didOpenSignOutPage = true
        }, openDeveloperMenu: {})
        #expect(!didOpenSignOutPage)
        sut.openSignOutPage()
        #expect(didOpenSignOutPage)
    }
    
    @Test
    func test_openDeveloperMenu() {
        var didOpenDeveloperMenu: Bool = false
        let sut = SettingsTabViewModel(analyticsService: mockAnalyticsService,
                                       userProvider: mockSessionManager,
                                       urlOpener: mockUrlOpener,
                                       openSignOutPage: {},
                                       openDeveloperMenu: {
            didOpenDeveloperMenu = true
        })
        #expect(!didOpenDeveloperMenu)
        sut.openDeveloperMenu()
        #expect(didOpenDeveloperMenu)
    }
}
