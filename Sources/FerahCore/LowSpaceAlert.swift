import Foundation

/// Disk kritik seviyeye düştüğünde ne zaman uyarı gösterileceğine karar verir.
/// Aynı uyarıyı tekrar tekrar göstermemek için bekleme süresi uygular; disk
/// rahatlayıp yeniden kritik seviyeye düşerse beklemeden yeniden uyarır.
public struct LowSpaceAlertPolicy: Sendable {
    /// İki uyarı arasındaki en kısa süre.
    public var cooldown: TimeInterval

    public init(cooldown: TimeInterval = 12 * 3600) {
        self.cooldown = cooldown
    }

    public struct State: Equatable, Sendable {
        public var lastAlert: Date?
        /// Son uyarıdan sonra disk rahat seviyeye döndü mü?
        public var recoveredSinceAlert: Bool

        public init(lastAlert: Date? = nil, recoveredSinceAlert: Bool = true) {
            self.lastAlert = lastAlert
            self.recoveredSinceAlert = recoveredSinceAlert
        }
    }

    /// Yeni disk ölçümünü değerlendirir; uyarı gösterilmesi gerekiyorsa `true` döner
    /// ve durumu günceller.
    public func evaluate(_ level: DiskInfo.Level, state: inout State, now: Date = Date()) -> Bool {
        switch level {
        case .comfortable:
            state.recoveredSinceAlert = true
            return false
        case .tight:
            return false
        case .critical:
            let cooledDown = state.lastAlert.map { now.timeIntervalSince($0) >= cooldown } ?? true
            guard cooledDown || state.recoveredSinceAlert else { return false }
            state.lastAlert = now
            state.recoveredSinceAlert = false
            return true
        }
    }
}
