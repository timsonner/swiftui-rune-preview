import Foundation

struct Persisted: Codable {
    var type: String
    var bool: Bool?
    var int: Int?
    var double: Double?
    var string: String?
    var null: Bool?
}

struct StateFile: Codable {
    var boxes: [String: Persisted]
}

struct StateCodec {
    var encode: (Any) -> Persisted?
    var decode: (Persisted) -> Any?
}

enum StateCodecs {
    static func make<T>(_ value: inout T) -> StateCodec? {
        if T.self == Bool.self { return boolCodec() }
        if T.self == Int.self { return intCodec() }
        if T.self == Double.self { return doubleCodec() }
        if T.self == String.self { return stringCodec() }
        if T.self == Optional<Bool>.self { return optionalBoolCodec() }
        if T.self == Optional<Int>.self { return optionalIntCodec() }
        if T.self == Optional<Double>.self { return optionalDoubleCodec() }
        if T.self == Optional<String>.self { return optionalStringCodec() }
        if let raw = value as? any RawRepresentable<String> { return stringRaw(raw) }
        if let raw = value as? any RawRepresentable<Int> { return intRaw(raw) }
        return nil
    }

    static func boolCodec() -> StateCodec {
        StateCodec(
            encode: { any in
                guard let value = any as? Bool else { return nil }
                return Persisted(type: "bool", bool: value)
            },
            decode: { blob in
                guard blob.type == "bool" else { return nil }
                return blob.bool
            }
        )
    }

    static func intCodec() -> StateCodec {
        StateCodec(
            encode: { any in
                guard let value = any as? Int else { return nil }
                return Persisted(type: "int", int: value)
            },
            decode: { blob in
                guard blob.type == "int" else { return nil }
                return blob.int
            }
        )
    }

    static func doubleCodec() -> StateCodec {
        StateCodec(
            encode: { any in
                guard let value = any as? Double else { return nil }
                return Persisted(type: "double", double: value)
            },
            decode: { blob in
                guard blob.type == "double" else { return nil }
                return blob.double
            }
        )
    }

    static func stringCodec() -> StateCodec {
        StateCodec(
            encode: { any in
                guard let value = any as? String else { return nil }
                return Persisted(type: "string", string: value)
            },
            decode: { blob in
                guard blob.type == "string" else { return nil }
                return blob.string
            }
        )
    }

    static func optionalBoolCodec() -> StateCodec {
        StateCodec(
            encode: { any in
                guard let value = any as? Bool? else { return nil }
                if let value { return Persisted(type: "optional-bool", bool: value) }
                return Persisted(type: "optional-bool", null: true)
            },
            decode: { blob in
                guard blob.type == "optional-bool" else { return nil }
                if blob.null == true { return Optional<Bool>.none as Any }
                guard let value = blob.bool else { return nil }
                return Optional(value) as Any
            }
        )
    }

    static func optionalIntCodec() -> StateCodec {
        StateCodec(
            encode: { any in
                guard let value = any as? Int? else { return nil }
                if let value { return Persisted(type: "optional-int", int: value) }
                return Persisted(type: "optional-int", null: true)
            },
            decode: { blob in
                guard blob.type == "optional-int" else { return nil }
                if blob.null == true { return Optional<Int>.none as Any }
                guard let value = blob.int else { return nil }
                return Optional(value) as Any
            }
        )
    }

    static func optionalDoubleCodec() -> StateCodec {
        StateCodec(
            encode: { any in
                guard let value = any as? Double? else { return nil }
                if let value { return Persisted(type: "optional-double", double: value) }
                return Persisted(type: "optional-double", null: true)
            },
            decode: { blob in
                guard blob.type == "optional-double" else { return nil }
                if blob.null == true { return Optional<Double>.none as Any }
                guard let value = blob.double else { return nil }
                return Optional(value) as Any
            }
        )
    }

    static func optionalStringCodec() -> StateCodec {
        StateCodec(
            encode: { any in
                guard let value = any as? String? else { return nil }
                if let value { return Persisted(type: "optional-string", string: value) }
                return Persisted(type: "optional-string", null: true)
            },
            decode: { blob in
                guard blob.type == "optional-string" else { return nil }
                if blob.null == true { return Optional<String>.none as Any }
                guard let value = blob.string else { return nil }
                return Optional(value) as Any
            }
        )
    }

    static func stringRaw<R: RawRepresentable>(_ value: R) -> StateCodec where R.RawValue == String {
        _ = value
        let typeName = "raw-string:\(String(describing: R.self))"
        return StateCodec(
            encode: { any in
                guard let current = any as? R else { return nil }
                return Persisted(type: typeName, string: current.rawValue)
            },
            decode: { blob in
                guard blob.type == typeName, let raw = blob.string else { return nil }
                return R(rawValue: raw)
            }
        )
    }

    static func intRaw<R: RawRepresentable>(_ value: R) -> StateCodec where R.RawValue == Int {
        _ = value
        let typeName = "raw-int:\(String(describing: R.self))"
        return StateCodec(
            encode: { any in
                guard let current = any as? R else { return nil }
                return Persisted(type: typeName, int: current.rawValue)
            },
            decode: { blob in
                guard blob.type == typeName, let raw = blob.int else { return nil }
                return R(rawValue: raw)
            }
        )
    }
}

extension PreviewSession {
    public func exportStateJSON() -> String {
        var boxesOut: [String: Persisted] = [:]
        for (key, codec) in codecs {
            if let value = boxes[key], let blob = codec.encode(value) {
                boxesOut[key] = blob
            }
        }
        let file = StateFile(boxes: boxesOut)
        guard let data = try? JSONEncoder().encode(file),
              let text = String(data: data, encoding: .utf8) else {
            return "{\"boxes\":{}}"
        }
        return text
    }

    public func importStateJSON(_ json: String) {
        guard let data = json.data(using: .utf8),
              let file = try? JSONDecoder().decode(StateFile.self, from: data) else {
            return
        }
        pendingRestore = file.boxes
    }
}
