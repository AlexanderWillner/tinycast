import Foundation

/// Host-name lookups for the `dgram` and `dns` shims: the system resolver answers `.local`
/// through Bonjour.
enum ExtensionNameResolver {
    struct Address: Sendable, Equatable {
        let address: String
        let family: Int
    }

    static func resolve(_ name: RenderValue?) async -> [String] {
        await lookup(name, family: 4).map(\.address)
    }

    /// `family` is 4, 6 or 0/other for both; `dns.lookup` returns the family beside each address.
    static func lookup(_ name: RenderValue?, family: Int) async -> [Address] {
        let host = name?.stringValue ?? ""
        guard !host.isEmpty else { return [] }
        return await Task.detached(priority: .userInitiated) {
            addresses(of: host, family: family)
        }.value
    }

    /// Blocking, hence the detached task.
    private static func addresses(of host: String, family: Int) -> [Address] {
        var hints = addrinfo()
        hints.ai_family = family == 6 ? AF_INET6 : family == 4 ? AF_INET : AF_UNSPEC
        hints.ai_socktype = SOCK_STREAM
        var head: UnsafeMutablePointer<addrinfo>?
        guard getaddrinfo(host, nil, &hints, &head) == 0, let first = head else { return [] }
        defer { freeaddrinfo(first) }

        var found: [Address] = []
        var entry: UnsafeMutablePointer<addrinfo>? = first
        while let current = entry {
            var text = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            if getnameinfo(
                current.pointee.ai_addr, current.pointee.ai_addrlen, &text, socklen_t(text.count),
                nil, 0, NI_NUMERICHOST) == 0
            {
                let digits = text.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
                let rawAddress = String(decoding: digits, as: UTF8.self)
                let address = rawAddress.split(separator: "%").first.map(String.init) ?? rawAddress
                let family = current.pointee.ai_family == AF_INET6 ? 6 : 4
                if !found.contains(where: { $0.address == address && $0.family == family }) {
                    found.append(Address(address: address, family: family))
                }
            }
            entry = current.pointee.ai_next
        }
        return found
    }
}
