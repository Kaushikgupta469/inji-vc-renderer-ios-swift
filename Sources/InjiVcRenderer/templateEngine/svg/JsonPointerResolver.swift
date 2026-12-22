import AEXML
import Foundation
import ImageIO

enum JsonPointerError: Error {
    case invalidPointer
    case notFound
    case typeMismatch
}

final class JsonPointerResolver {
    private let traceabilityId: String

    private static let placeholderRegex = try! NSRegularExpression(
        pattern: #"\{\{(/[^}]*)\}\}|\{\{\}\}"#
    )
    private static let imageTagRegex = try! NSRegularExpression(
        pattern: #"<(?:[\w.-]+:)?image\b[^"'<>]*(?:(?:"[^"]*"|'[^']*')[^"'<>]*)*>"#,
        options: [.caseInsensitive]
    )
    private static let attributeRegex = try! NSRegularExpression(
        pattern: #"(?<![^\s"'<>/=])([^\s"'<>/=]+)\s*=\s*(?:"([^"]*)"|'([^']*)')"#
    )
    private static let xmlReferenceRegex = try! NSRegularExpression(
        pattern: "&(#x[0-9A-Fa-f]+|#[0-9]+|[a-z]+);"
    )
    private static let xmlEntities: [String: Unicode.Scalar] = ["amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'"]
    private static let malformedPercentEscapeRegex = try! NSRegularExpression(
        pattern: "%(?![0-9A-Fa-f]{2})"
    )
    private static let httpUrlRegex = try! NSRegularExpression(
        pattern: #"^https?://(?:[^/?#@\s]*@)?[^/?#@:\s][^/?#@\s]*(?:[/?#]|$)"#,
        options: [.caseInsensitive]
    )
    private static let imageSignatures: [[UInt8]] = [
        [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A],
        [0xFF, 0xD8, 0xFF],
        Array("GIF87a".utf8),
        Array("GIF89a".utf8),
        [0x42, 0x4D],
        [0x49, 0x49, 0x2A, 0x00],
        [0x4D, 0x4D, 0x00, 0x2A]
    ]
    public static let className = String(describing: JsonPointerResolver.self)
    private let qrCodeGenerator: QrCodeGeneratorProtocol = QrCodeGenerator() as QrCodeGeneratorProtocol

    
    init(traceabilityId: String) {
        self.traceabilityId = traceabilityId
    }



    private static func toReplaceMentString(_ value: Any?) -> String {
        switch value {
        case nil:
            return "-"
        case let v as String:
            return v
        case let v as NSNumber:
            return v.stringValue
        case let v as [Any]:
            return jsonString(from: v) ?? "\(v)"
        case let v as [String: Any]:
            return jsonString(from: v) ?? "\(v)"
        default:
            return "-"
        }
    }
    
    /// Replaces placeholders in an SVG template using a Verifiable Credential JSON.
    /// Supports optional whitelist of allowed placeholders.
    static func replacePlaceholders(svgTemplate: String,
                                    inputJson: Any,
                                    renderProperties: [String]? = nil,
                                    traceabilityId: String
    ) throws -> String {
        let nsRange = NSRange(svgTemplate.startIndex..<svgTemplate.endIndex,
                              in: svgTemplate)
        var result = svgTemplate
        let matches = placeholderRegex.matches(in: svgTemplate,
                                               range: nsRange).reversed()

        for match in matches {
            let range = match.range(at: 1)
            let pointerPath: String
            if let r = Range(range, in: svgTemplate) {
                pointerPath = String(svgTemplate[r])
            } else {
                pointerPath = ""
            }

            if let props = renderProperties, !props.contains(pointerPath) {
                result.replaceSubrange(Range(match.range, in: result)!, with: "-")
                continue
            }

            let value: Any?
            if pointerPath.isEmpty {
                value = inputJson
            } else {
                do {
                        value = try resolvePointer(root: inputJson, pointer: pointerPath)
                    } catch JsonPointerError.notFound {
                        print("ERROR [\(VcRendererErrorCodes.missingJsonPath)] - Missing: \(pointerPath) | Class: \(className) | TraceabilityId: \(traceabilityId)")
                        value = nil
                    } catch let error {
                        print("ERROR while resolving pointer \(pointerPath): \(error) | Class: \(className) | TraceabilityId: \(traceabilityId)")
                        value = nil
                    }
            }

            let replacement: String = toReplaceMentString(value)

            result.replaceSubrange(Range(match.range, in: result)!, with: replacement)
        }

        return result
    }

    /// Strict RFC 6901 JSON Pointer resolution
    static func resolvePointer(root: Any, pointer: String) throws -> Any {
        if pointer.isEmpty {
            return root
        }
        guard pointer.first == "/" else { throw JsonPointerError.invalidPointer }

        let tokens = pointer.dropFirst().split(separator: "/").map {
            $0.replacingOccurrences(of: "~1", with: "/")
              .replacingOccurrences(of: "~0", with: "~")
        }

        var current: Any = root
        for token in tokens {
            if let dict = current as? [String: Any] {
                guard let next = dict[token] else { throw JsonPointerError.notFound }
                current = next
            } else if let arr = current as? [Any],
                      let idx = Int(token), idx >= 0, idx < arr.count {
                current = arr[idx]
            } else {
                throw JsonPointerError.typeMismatch
            }
        }
        return current
    }

    private static func jsonString(from value: Any) -> String? {
        guard JSONSerialization.isValidJSONObject(value) else { return nil }
        if let data = try? JSONSerialization.data(withJSONObject: value,
                                                  options: []),
           let str = String(data: data, encoding: .utf8) {
            return str
        }
        return nil
    }
    
    func replaceSvgPlaceholders(
        svgTemplate: String,
        vcJson: [String: Any],
        renderMethodElement: [String: Any],
        vcJsonString: String,
        qrCodeData: String?
    ) throws -> String {
        let svgWithQrCodeReplaced = replaceQrCodePlaceholder(svgTemplate: svgTemplate, vcJsonString: vcJsonString, qrCodeData: qrCodeData)
        let svgWithValues = try replaceVcPlaceholders(svgTemplate: svgWithQrCodeReplaced, vcJson: vcJson, element: renderMethodElement)
        return JsonPointerResolver.replaceInvalidImageHrefs(svgTemplate: svgWithValues)
    }
    
    private func replaceVcPlaceholders(svgTemplate: String, vcJson: [String: Any], element: [String: Any])throws -> String {
        var renderProperties: [String]? = nil
                if let template = element[Constants.template] as? [String: Any],
                   let renderProperty = template[Constants.renderProperty] as? [String] {
                    renderProperties = renderProperty
                }
        return  try JsonPointerResolver.replacePlaceholders(
             svgTemplate: svgTemplate,
             inputJson: vcJson,
            renderProperties: renderProperties,
            traceabilityId: traceabilityId
        )

    }
    
    private func replaceQrCodePlaceholder(
        svgTemplate: String,
            vcJsonString: String,
        qrCodeData: String?
        ) -> String {
            guard svgTemplate.contains(Constants.qrCodePlaceholder) else {
                return svgTemplate
            }
        

            let qrBase64: String?
            do {
                if let qrData = qrCodeData, !qrData.isEmpty {
                        qrBase64 = try qrCodeGenerator.generateFromQrData(
                            qrData: qrData,
                            traceabilityId: traceabilityId
                        )
                    } else {
                    qrBase64 = try qrCodeGenerator.generateFromVcJson(
                        vcJson: vcJsonString,
                        traceabilityId: traceabilityId
                    )
                }
            } catch {
                qrBase64 = nil
            }

            let (finalQrBase64, imageId): (String, String) = {
                if let qr = qrBase64, !qr.isEmpty {
                    return (qr, Constants.qrCodeImageId)
                } else {
                    return (Constants.fallbackQrCode, Constants.qrCodeFallbackImageId)
                }
            }()

            let qrImageTag = "\(Constants.qrImagePrefix),\(finalQrBase64)"

            return svgTemplate
                .replacingOccurrences(of: Constants.qrCodePlaceholder, with: qrImageTag)
                .replacingOccurrences(of: Constants.qrCodeImageId, with: imageId)
        }

    private static func replaceInvalidImageHrefs(svgTemplate: String) -> String {
        var result = svgTemplate
        let imageMatches = imageTagRegex.matches(
            in: svgTemplate,
            range: NSRange(svgTemplate.startIndex..<svgTemplate.endIndex, in: svgTemplate)
        ).reversed()

        for imageMatch in imageMatches {
            guard let imageRange = Range(imageMatch.range, in: result) else { continue }
            result.replaceSubrange(imageRange, with: replaceInvalidHrefs(imageTag: String(result[imageRange])))
        }
        return result
    }

    private static func replaceInvalidHrefs(imageTag: String) -> String {
        var result = imageTag
        let attributeMatches = attributeRegex.matches(
            in: imageTag,
            range: NSRange(imageTag.startIndex..<imageTag.endIndex, in: imageTag)
        ).reversed()

        for attributeMatch in attributeMatches {
            guard let nameRange = Range(attributeMatch.range(at: 1), in: result),
                  let valueRange = Range(attributeMatch.range(at: 2), in: result) ?? Range(attributeMatch.range(at: 3), in: result),
                  result[nameRange].split(separator: ":").last?.lowercased() == "href",
                  !isRenderableImageHref(decodeXmlReferences(String(result[valueRange]))) else {
                continue
            }
            result.replaceSubrange(valueRange, with: NoImagePlaceholder.dataUri)
        }
        return result
    }

    private static func decodeXmlReferences(_ value: String) -> String {
        var result = value
        let matches = xmlReferenceRegex.matches(
            in: value,
            range: NSRange(value.startIndex..<value.endIndex, in: value)
        ).reversed()

        for match in matches {
            guard let range = Range(match.range, in: result),
                  let referenceRange = Range(match.range(at: 1), in: result),
                  let scalar = xmlScalar(String(result[referenceRange])) else {
                continue
            }
            result.replaceSubrange(range, with: String(Character(scalar)))
        }
        return result
    }

    private static func isXmlCharacter(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x9, 0xA, 0xD, 0x20...0xD7FF, 0xE000...0xFFFD, 0x10000...0x10FFFF: return true
        default: return false
        }
    }

    private static func xmlScalar(_ reference: String) -> Unicode.Scalar? {
        if reference.hasPrefix("#x") {
            return UInt32(reference.dropFirst(2), radix: 16).flatMap(Unicode.Scalar.init) ?? "\0"
        }
        if reference.hasPrefix("#") {
            return UInt32(reference.dropFirst()).flatMap(Unicode.Scalar.init) ?? "\0"
        }
        return xmlEntities[reference]
    }

    private static func isRenderableImageHref(_ href: String) -> Bool {
        guard href.unicodeScalars.allSatisfy(isXmlCharacter) else { return false }
        let value = href.trimmingCharacters(in: .whitespacesAndNewlines)
        if httpUrlRegex.firstMatch(in: value, range: NSRange(value.startIndex..<value.endIndex, in: value)) != nil {
            return true
        }
        return hasPrefixIgnoringCase(value, "data:") && isValidImageDataUri(value)
    }

    private static func isValidImageDataUri(_ dataUri: String) -> Bool {
        let content = dataUri.dropFirst("data:".count)
        guard let commaIndex = content.firstIndex(of: ",") else { return false }

        let metadata = content[..<commaIndex]
            .split(separator: ";", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
        guard let mediaType = metadata.first, mediaType.hasPrefix("image/") else { return false }

        let payload = String(content[content.index(after: commaIndex)...]).filter { !$0.isWhitespace }
        let decodedPayload = decodePercentEncoded(payload)
        let bytes = metadata.dropFirst().contains("base64")
            ? decodedPayload.flatMap { decodeBase64(String(decoding: $0, as: UTF8.self)) }
            : decodedPayload
        return bytes.map { isImageContent($0, mediaType: mediaType) } ?? false
    }

    private static func decodeBase64(_ value: String) -> Data? {
        let content = value.filter { !$0.isWhitespace }
        guard isBase64(content) else { return nil }
        let missingPadding = (4 - content.count % 4) % 4
        return Data(base64Encoded: content + String(repeating: "=", count: missingPadding))
    }

    private static func decodePercentEncoded(_ value: String) -> Data? {
        guard isPercentEncoded(value) else { return nil }
        let utf8 = Array(value.utf8)
        var bytes = Data()
        var index = 0
        while index < utf8.count {
            if utf8[index] == UInt8(ascii: "%"), index + 2 < utf8.count,
               let byte = UInt8(String(decoding: utf8[(index + 1)...(index + 2)], as: UTF8.self), radix: 16) {
                bytes.append(byte)
                index += 3
            } else {
                bytes.append(utf8[index])
                index += 1
            }
        }
        return bytes
    }

    private static func isImageContent(_ bytes: Data, mediaType: String) -> Bool {
        if mediaType == "image/svg+xml" {
            return isSvgDocument(bytes)
        }
        return (imageSignatures.contains { bytes.starts(with: $0) } || isWebP(bytes)) && isCompleteImage(bytes)
    }

    private static func isSvgDocument(_ bytes: Data) -> Bool {
        guard let document = try? AEXMLDocument(xml: bytes) else { return false }
        return document.root.name.split(separator: ":").last == "svg"
    }

    private static func isCompleteImage(_ bytes: Data) -> Bool {
        // ImageIO reports a PNG with cut-off image data as complete
        if bytes.starts(with: imageSignatures[0]) && bytes.range(of: Data("IEND".utf8)) == nil { return false }
        guard let source = CGImageSourceCreateWithData(bytes as CFData, nil) else { return false }
        return CGImageSourceGetStatusAtIndex(source, 0) == .statusComplete
            && CGImageSourceCreateImageAtIndex(source, 0, nil) != nil
    }

    private static func isWebP(_ bytes: Data) -> Bool {
        guard #available(iOS 14, *) else { return false }
        return bytes.starts(with: Array("RIFF".utf8)) && bytes.dropFirst(8).starts(with: Array("WEBP".utf8))
    }

    private static func isPercentEncoded(_ value: String) -> Bool {
        let range = NSRange(value.startIndex..<value.endIndex, in: value)
        return !value.isEmpty && malformedPercentEscapeRegex.firstMatch(in: value, range: range) == nil
    }

    private static func isBase64(_ value: String) -> Bool {
        let paddingCount = value.reversed().prefix(while: { $0 == "=" }).count
        let content = value.dropLast(paddingCount)
        return !content.isEmpty
            && content.count % 4 != 1
            && (paddingCount == 0 || (paddingCount <= 2 && value.count % 4 == 0))
            && content.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "+" || $0 == "/") }
    }

    private static func hasPrefixIgnoringCase(_ value: String, _ prefix: String) -> Bool {
        return value.range(of: prefix, options: [.anchored, .caseInsensitive]) != nil
    }
}
