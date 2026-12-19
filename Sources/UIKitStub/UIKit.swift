@_exported import CoreGraphics
import Foundation

public typealias UIColor = Never
public typealias UIImage = Never
public typealias UIView = Never
public typealias UIViewController = Never

public enum UIKeyboardType: Int {
    case `default` = 0
    case asciiCapable
    case numbersAndPunctuation
    case URL
    case numberPad
    case phonePad
    case namePhonePad
    case emailAddress
    case decimalPad
    case twitter
    case webSearch
    case asciiCapableNumberPad
}

public enum UITextAutocapitalizationType: Int {
    case none = 0
    case words
    case sentences
    case allCharacters
}

public enum UIReturnKeyType: Int {
    case `default` = 0
    case go
    case google
    case join
    case next
    case route
    case search
    case send
    case yahoo
    case done
    case emergencyCall
    case `continue`
}

public final class UIPasteboard {
    public static let general = UIPasteboard()
    public var string: String?
    public var strings: [String]?
    public init() {}
}
