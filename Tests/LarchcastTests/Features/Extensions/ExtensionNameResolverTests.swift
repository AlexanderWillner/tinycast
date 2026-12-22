import Foundation
import Testing

@testable import Larchcast

struct ExtensionNameResolverTests {
    @Test func lookupReturnsNumericAddressesWithTheirFamily() async {
        let ipv4 = await ExtensionNameResolver.lookup(.string("127.0.0.1"), family: 0)
        #expect(ipv4 == [.init(address: "127.0.0.1", family: 4)])
        let ipv6 = await ExtensionNameResolver.lookup(.string("::1"), family: 6)
        #expect(ipv6 == [.init(address: "::1", family: 6)])
    }

    @Test func lookupHonoursTheRequestedFamily() async {
        let onlyV4 = await ExtensionNameResolver.lookup(.string("localhost"), family: 4)
        #expect(!onlyV4.isEmpty)
        #expect(onlyV4.allSatisfy { $0.family == 4 })
        let onlyV6 = await ExtensionNameResolver.lookup(.string("localhost"), family: 6)
        #expect(onlyV6.allSatisfy { $0.family == 6 })
    }

    @Test func lookupRejectsAnEmptyHost() async {
        let empty = await ExtensionNameResolver.lookup(.string(""), family: 0)
        #expect(empty.isEmpty)
    }

    @Test func resolveKeepsReturningIPv4Addresses() async {
        let addresses = await ExtensionNameResolver.resolve(.string("127.0.0.1"))
        #expect(addresses == ["127.0.0.1"])
    }
}
