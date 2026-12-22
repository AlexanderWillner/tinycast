import Foundation

/// A preference as UserDefaults stores it, for preferences with no typed settings file key.
indirect enum SettingsStoredValue: Equatable, Sendable {
    case bool(Bool)
    case int(Int)
    case double(Double)
    case string(String)
    case data(Data)
    case array([SettingsStoredValue])
    case dictionary([String: SettingsStoredValue])

    init?(_ propertyList: Any) {
        if let number = propertyList as? NSNumber {
            if CFGetTypeID(number) == CFBooleanGetTypeID() {
                self = .bool(number.boolValue)
            } else if CFNumberIsFloatType(number) {
                self = .double(number.doubleValue)
            } else {
                self = .int(number.intValue)
            }
        } else if let string = propertyList as? String {
            self = .string(string)
        } else if let data = propertyList as? Data {
            self = .data(data)
        } else if let array = propertyList as? [Any] {
            var values: [SettingsStoredValue] = []
            for item in array {
                guard let value = SettingsStoredValue(item) else { return nil }
                values.append(value)
            }
            self = .array(values)
        } else if let dictionary = propertyList as? [String: Any] {
            var values: [String: SettingsStoredValue] = [:]
            for (key, item) in dictionary {
                guard let value = SettingsStoredValue(item) else { return nil }
                values[key] = value
            }
            self = .dictionary(values)
        } else {
            return nil
        }
    }

    var propertyList: Any {
        switch self {
        case .bool(let value): return value
        case .int(let value): return value
        case .double(let value): return value
        case .string(let value): return value
        case .data(let value): return value
        case .array(let values): return values.map(\.propertyList)
        case .dictionary(let values): return values.mapValues(\.propertyList)
        }
    }
}
