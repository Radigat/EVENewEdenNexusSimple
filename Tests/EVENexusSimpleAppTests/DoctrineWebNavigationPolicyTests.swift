import EVENexusCore
import Foundation
import Testing

@testable import EVENexusSimpleApp

@Suite("Doctrine sign-in web navigation policy")
struct DoctrineWebNavigationPolicyTests {
  private let wiki = DoctrineSignInCheck.dokuWiki(host: "wiki.bravecollective.com")
  private let allumis = DoctrineSignInCheck.allumis(.braveDoctrineMarket)

  @Test
  func documentedWikiAuthenticationOriginsRemainEmbedded() {
    for address in [
      "https://wiki.bravecollective.com/start?do=login",
      "https://account.bravecollective.com/login",
      "https://login.eveonline.com/v2/oauth/authorize",
      "https://wiki.bravecollective.com:443/member/",
      "HTTPS://WIKI.BRAVECOLLECTIVE.COM./member/",
    ] {
      #expect(wiki.navigationDisposition(for: URL(string: address)) == .allow)
    }
    #expect(
      wiki.displayedOrigin(for: URL(string: "https://login.eveonline.com/v2/oauth/authorize"))
        == "https://login.eveonline.com")
  }

  @Test
  func documentedAllumisAuthenticationOriginsRemainEmbedded() {
    for address in [
      "https://api.allumis.co.uk/login/",
      "https://allumis.co.uk/",
      "https://login.eveonline.com/v2/oauth/authorize",
    ] {
      #expect(allumis.navigationDisposition(for: URL(string: address)) == .allow)
    }
  }

  @Test
  func externalHTTPSOriginsLeaveTheEmbeddedView() {
    let external = URL(string: "https://example.net/account")!
    let deceptiveSuffix = URL(string: "https://wiki.bravecollective.com.example.net/login")!
    let deceptiveAllumisSuffix = URL(string: "https://api.allumis.co.uk.example.net/login")!
    let deceptiveUser = URL(string: "https://wiki.bravecollective.com@evil.example/login")!

    #expect(wiki.navigationDisposition(for: external) == .openExternally(external))
    #expect(
      wiki.navigationDisposition(for: deceptiveSuffix) == .openExternally(deceptiveSuffix))
    #expect(
      allumis.navigationDisposition(for: deceptiveAllumisSuffix)
        == .openExternally(deceptiveAllumisSuffix))
    #expect(wiki.navigationDisposition(for: deceptiveUser) == .openExternally(deceptiveUser))
    #expect(wiki.displayedOrigin(for: external) == nil)
  }

  @Test
  func unsafeSchemesAndPortsAreCanceled() {
    for address in [
      "http://wiki.bravecollective.com/start?do=login",
      "eveauth://wiki.bravecollective.com/callback",
      "https://wiki.bravecollective.com:8443/start?do=login",
      "http://example.net/login",
    ] {
      #expect(wiki.navigationDisposition(for: URL(string: address)) == .cancel)
    }
    #expect(wiki.navigationDisposition(for: nil) == .cancel)
  }

  @Test
  func allumisHTTPQuirkIsNarrowlyUpgraded() {
    let insecure = URL(string: "http://api.allumis.co.uk:80/login/")!
    let secure = URL(string: "https://api.allumis.co.uk/login/")!

    #expect(allumis.navigationDisposition(for: insecure) == .replace(with: secure))
    #expect(
      allumis.navigationDisposition(for: URL(string: "http://api.allumis.co.uk:8443/login/"))
        == .cancel)
    #expect(
      allumis.navigationDisposition(for: URL(string: "http://login.eveonline.com/")) == .cancel)
  }
}
