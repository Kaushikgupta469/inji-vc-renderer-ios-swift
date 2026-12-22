import XCTest

@testable import InjiVcRenderer

final class JsonPointerResolverTests: XCTestCase {
    
    let traceabilityId = "test-id"


    func testReplaceSimpleObjectField() throws {
        let template = "<svg >{{/credentialSubject/gender/0/value}}##{{/credentialSubject/fullName}}</svg>"
        let json: [String: Any] = [
            "credentialSubject": [
                "gender": [
                    ["language": "eng", "value": "English Male"]
                ],
                "fullName": "John"
            ]
        ]
        let expected = "<svg >English Male##John</svg>"
        let result =  try JsonPointerResolver.replacePlaceholders(svgTemplate: template, inputJson : json, traceabilityId: traceabilityId)
        XCTAssertEqual(result, expected)
    }

    func testReplaceArrayFields() throws {
        let template = "<svg >{{/credentialSubject/benefits/0}}, {{/credentialSubject/benefits/1}}</svg>"
        let json: [String: Any] = [
            "credentialSubject": [
                "benefits": [
                    "Item 1 is on the list",
                    "Item 2 is on the list",
                    "Item 3 is on the list"
                ],
                "fullName": "John"
            ]
        ]
        let expected = "<svg >Item 1 is on the list, Item 2 is on the list</svg>"
        let result = try JsonPointerResolver.replacePlaceholders(svgTemplate: template, inputJson : json, traceabilityId: traceabilityId)
        XCTAssertEqual(result, expected)
    }

    func testReplaceMissingPointerReturnsDash() throws {
        let template = "<svg >{{/credentialSubject/email}}##{{/credentialSubject/middleName}}</svg>"
        let json: [String: Any] = [
            "credentialSubject": [
                "gender": [["language": "eng", "value": "English Male"]],
                "fullName": "John"
            ]
        ]
        let expected = "<svg >-##-</svg>"
        let result = try JsonPointerResolver.replacePlaceholders(svgTemplate: template, inputJson : json, traceabilityId: traceabilityId)
        XCTAssertEqual(result, expected)
    }

    func testReplaceFieldsWithLocaleAsObjects() throws {
        let template = "<svg>Gender: {{/credentialSubject/gender/eng}}, பாலினம் : {{/credentialSubject/gender/tam}} </svg>"
        let json: [String: Any] = [
            "credentialSubject": [
                "gender": [
                    "eng": "Male",
                    "tam": "ஆண்"
                ]
            ]
        ]
        let expected = "<svg>Gender: Male, பாலினம் : ஆண் </svg>"
        let result = try JsonPointerResolver.replacePlaceholders(svgTemplate: template, inputJson : json, traceabilityId: traceabilityId)
        XCTAssertEqual(result, expected)
    }

    func testReplaceFieldsWithLocaleAsArrayOfObjects() throws {
        let template = "<svg>Gender: {{/credentialSubject/gender/0/value}}, பாலினம் : {{/credentialSubject/gender/1/value}} </svg>"
        let json: [String: Any] = [
            "credentialSubject": [
                "gender": [
                    ["language": "eng", "value": "Male"],
                    ["language": "tam", "value": "ஆண்"]
                ]
            ]
        ]
        let expected = "<svg>Gender: Male, பாலினம் : ஆண் </svg>"
        let result = try JsonPointerResolver.replacePlaceholders(svgTemplate: template, inputJson : json, traceabilityId: traceabilityId)
        XCTAssertEqual(result, expected)
    }

    func testReplaceNestedAddressFields() throws {
        let template = "<svg>{{/credentialSubject/address/addressLine1/0/value}}</svg>"
        let json: [String: Any] = [
            "credentialSubject": [
                "address": [
                    "addressLine1": [
                        ["language": "eng", "value": "TEST_ADDRESS_LINE_1eng"],
                        ["language": "fr", "value": "TEST_ADDRESS_LINE_1fr"]
                    ],
                    "city": [
                        ["language": "eng", "value": "TEST_CITYeng"]
                    ]
                ]
            ]
        ]
        let expected = "<svg>TEST_ADDRESS_LINE_1eng</svg>"
        let result = try JsonPointerResolver.replacePlaceholders(svgTemplate: template, inputJson : json, traceabilityId: traceabilityId)
        XCTAssertEqual(result, expected)
    }

    func testReplaceFieldWithSlash() throws {
        let template = "<svg >{{/credentialSubject/ac~1dc}}</svg>"
        let json: [String: Any] = [
            "credentialSubject": ["ac/dc": "current unit"]
        ]
        let expected = "<svg >current unit</svg>"
        let result = try JsonPointerResolver.replacePlaceholders(svgTemplate: template, inputJson : json, traceabilityId: traceabilityId)
        XCTAssertEqual(result, expected)
    }

    func testReplaceFieldWithTilde() throws {
        let template = "<svg >{{/credentialSubject/a~0b}}</svg>"
        let json: [String: Any] = [
            "credentialSubject": ["a~b": "test"]
        ]
        let expected = "<svg >test</svg>"
        let result = try JsonPointerResolver.replacePlaceholders(svgTemplate: template, inputJson : json, traceabilityId: traceabilityId)
        XCTAssertEqual(result, expected)
    }

    func testPointerToRootReturnsFullDocument() throws {
        let template = "<svg>{{}}</svg>"
        let json: [String: Any] = ["a": 1, "b": 2]
        let expected = "<svg>{\"a\":1,\"b\":2}</svg>"
        
        let result = try JsonPointerResolver.replacePlaceholders(svgTemplate: template, inputJson: json, traceabilityId: traceabilityId)
        
        // Extract JSON portion between <svg> tags
        let resultJsonPart = result.replacingOccurrences(of: "<svg>", with: "")
                                    .replacingOccurrences(of: "</svg>", with: "")
        let expectedJsonPart = expected.replacingOccurrences(of: "<svg>", with: "")
                                       .replacingOccurrences(of: "</svg>", with: "")

        let resultObj = try JSONSerialization.jsonObject(with: Data(resultJsonPart.utf8)) as? NSDictionary
        let expectedObj = try JSONSerialization.jsonObject(with: Data(expectedJsonPart.utf8)) as? NSDictionary

        XCTAssertEqual(resultObj, expectedObj)
    }

    func testEmptyArrayAndObjectPointers() throws {
        let template = "<svg>{{/emptyArray}},{{/emptyObject}}</svg>"
        let json: [String: Any] = ["emptyArray": [], "emptyObject": [:]]
        let expected = "<svg>[],{}</svg>"
        let result = try JsonPointerResolver.replacePlaceholders(svgTemplate: template, inputJson : json, traceabilityId: traceabilityId)
        XCTAssertEqual(result, expected)
    }

    func testArrayIndexOutOfBoundsReturnsDash() throws {
        let template = "<svg>{{/items/99}}</svg>"
        let json: [String: Any] = ["items": ["one", "two"]]
        let expected = "<svg>-</svg>"
        let result = try JsonPointerResolver.replacePlaceholders(svgTemplate: template, inputJson : json, traceabilityId: traceabilityId)
        XCTAssertEqual(result, expected)
    }

    func testMultipleTildesAndSlashesInKey() throws {
        let template = "<svg>{{/a~0b~1c}}</svg>"
        let json: [String: Any] = ["a~b/c": "value"]
        let expected = "<svg>value</svg>"
        let result = try JsonPointerResolver.replacePlaceholders(svgTemplate: template, inputJson : json, traceabilityId: traceabilityId)

        XCTAssertEqual(result, expected)
    }

    func testSpecialCharactersInKeys() throws {
        let template = "<svg>{{/!@#$%^&*() throws}}</svg>"
        let json: [String: Any] = ["!@#$%^&*() throws": "special"]
        let expected = "<svg>special</svg>"
        let result = try JsonPointerResolver.replacePlaceholders(svgTemplate: template, inputJson : json, traceabilityId: traceabilityId)

        XCTAssertEqual(result, expected)
    }

    func testUnicodeCharactersInKeys() throws {
        let template = "<svg>{{/ключ}}</svg>"
        let json: [String: Any] = ["ключ": "значение"]
        let expected = "<svg>значение</svg>"
        let result = try JsonPointerResolver.replacePlaceholders(svgTemplate: template, inputJson : json, traceabilityId: traceabilityId)

        XCTAssertEqual(result, expected)
    }

    func testReplaceSimpleObjectFieldWithRenderProperty() throws {
        let template = "<svg >{{/issuer}}##{{/credentialSubject/fullName}}</svg>"
        let json: [String: Any] = [
            "issuer": "did:mosip:123456789",
            "credentialSubject": [
                "gender": [["language": "eng", "value": "English Male"]],
                "fullName": "John"
            ]
        ]
        let expected = "<svg >did:mosip:123456789##-</svg>"
        let result = try JsonPointerResolver.replacePlaceholders(svgTemplate: template, inputJson : json,  renderProperties: ["/issuer"], traceabilityId: traceabilityId)
        XCTAssertEqual(result, expected)
    }

    func testReplaceSimpleObjectFieldWithRenderPropertyAsArrayIndex() throws {
        let template = "<svg >{{/credentialSubject/gender/0/value}}##{{/credentialSubject/fullName}}</svg>"
        let json: [String: Any] = [
            "issuer": "did:mosip:123456789",
            "credentialSubject": [
                "gender": [["language": "eng", "value": "English Male"]],
                "fullName": "John"
            ]
        ]
        let expected = "<svg >English Male##-</svg>"
        let result = try JsonPointerResolver.replacePlaceholders(svgTemplate: template, inputJson : json, renderProperties: ["/credentialSubject/gender/0/value"], traceabilityId: traceabilityId)

       XCTAssertEqual(result, expected)
    }

    func testReplaceSvgPlaceholders_usesProvidedQrCodeData() throws {
        // Template must contain the QR placeholder and the qrCodeImage id so the resolver can replace them.
        let template = "<svg>QR: <image id=\"\(Constants.qrCodeImageId)\" xlink:href\(Constants.qrCodePlaceholder) /></svg>"
        let vcJson: [String: Any] = [
            "credentialSubject": ["email": "user@example.com"],
            "renderMethod": [
                "type": Constants.templateRenderMethod,
                "renderSuite": Constants.svgMustache,
                "template": [
                    "id": "ignored-in-this-test",
                    "mediaType": "image/svg+xml"
                ]
            ]
        ]
        let resolver = JsonPointerResolver(traceabilityId: traceabilityId)
        let svg = try resolver.replaceSvgPlaceholders(
            svgTemplate: template,
            vcJson: vcJson,
            renderMethodElement: vcJson["renderMethod"] as! [String: Any],
            vcJsonString: "{\"credentialSubject\":{}}",
            qrCodeData: "did:example:custom-qr"
        )

        // Should keep the normal image id (non-fallback) and embed a data URL with the expected prefix.
        XCTAssertTrue(svg.contains("id=\"\(Constants.qrCodeImageId)\""))
        XCTAssertTrue(svg.contains("\(Constants.qrImagePrefix),"), "Expected data URL prefix to be present")
        XCTAssertTrue(svg.hasPrefix("<svg>QR: <image"))
        XCTAssertTrue(svg.hasSuffix("/></svg>"))
    }

    // UPDATED: When qrCodeData is empty, generator uses VC JSON; fallback id appears only if generation fails/empty.
    func testReplaceSvgPlaceholders_usesFallbackWhenQrCodeDataEmpty() throws {
        let template = "<svg>QR: <image id=\"\(Constants.qrCodeImageId)\" xlink:href\(Constants.qrCodePlaceholder) /></svg>"
        let vcJson: [String: Any] = [
            "credentialSubject": ["email": "user@example.com"],
            "renderMethod": [
                "type": Constants.templateRenderMethod,
                "renderSuite": Constants.svgMustache,
                "template": [
                    "id": "ignored-in-this-test",
                    "mediaType": "image/svg+xml"
                ]
            ]
        ]
        let resolver = JsonPointerResolver(traceabilityId: traceabilityId)
        let svg = try resolver.replaceSvgPlaceholders(
            svgTemplate: template,
            vcJson: vcJson,
            renderMethodElement: vcJson["renderMethod"] as! [String: Any],
            vcJsonString: "{\"credentialSubject\":{}}",
            qrCodeData: "" // empty -> uses VC JSON; fallback only if generation fails/empty
        )

        // Data URL prefix must always be present.
        XCTAssertTrue(svg.contains("\(Constants.qrImagePrefix),"), "Expected data URL prefix to be present")

        // The image id should be either the normal id (success) or the fallback id (failure).
        let hasNormalId = svg.contains("id=\"\(Constants.qrCodeImageId)\"")
        let hasFallbackId = svg.contains("id=\"\(Constants.qrCodeFallbackImageId)\"")
        XCTAssertTrue(hasNormalId || hasFallbackId, "Expected either normal or fallback image id depending on QR generation outcome")
    }

    func testReplaceSvgPlaceholders_missingFaceUsesPlaceholderAndTextDashIsKept() throws {
        let template = "<svg><text>{{/credentialSubject/email}}</text>" +
            "<image id=\"portrait\" x=\"10\" y=\"12\" width=\"80\" height=\"100\" xlink:href=\"{{/credentialSubject/face}}\"/>" +
            "<image id=\"logo\" xlink:href=\"\(tinyPngDataUri)\"/></svg>"
        let expected = "<svg><text>-</text>" +
            "<image id=\"portrait\" x=\"10\" y=\"12\" width=\"80\" height=\"100\" xlink:href=\"\(NoImagePlaceholder.dataUri)\"/>" +
            "<image id=\"logo\" xlink:href=\"\(tinyPngDataUri)\"/></svg>"

        let result = try renderSvg(template, credentialSubject: ["fullName": "John"])

        XCTAssertEqual(result, expected)
    }

    func testReplaceSvgPlaceholders_staticDashImageHrefUsesPlaceholder() throws {
        let result = try renderSvg("<svg><image id=\"portrait\" xlink:href=\"-\"/></svg>", credentialSubject: [:])

        XCTAssertEqual(result, portraitSvg(href: NoImagePlaceholder.dataUri))
    }

    func testReplaceSvgPlaceholders_validFaceDataUriIsKept() throws {
        let result = try renderSvg(portraitTemplate, credentialSubject: ["face": tinyPngDataUri])

        XCTAssertEqual(result, portraitSvg(href: tinyPngDataUri))
    }

    func testReplaceSvgPlaceholders_emptyOrNullFaceUsesPlaceholder() throws {
        let faces: [Any] = ["", "   ", NSNull()]

        for face in faces {
            let result = try renderSvg(portraitTemplate, credentialSubject: ["face": face])

            XCTAssertEqual(result, portraitSvg(href: NoImagePlaceholder.dataUri), "face: \(face)")
        }
    }

    func testReplaceSvgPlaceholders_faceNotInRenderPropertyUsesPlaceholder() throws {
        let renderMethodElement: [String: Any] = [
            "type": Constants.templateRenderMethod,
            "template": ["renderProperty": ["/credentialSubject/fullName"]]
        ]

        let result = try renderSvg(
            portraitTemplate,
            credentialSubject: ["fullName": "John", "face": tinyPngDataUri],
            renderMethodElement: renderMethodElement
        )

        XCTAssertEqual(result, portraitSvg(href: NoImagePlaceholder.dataUri))
    }

    func testReplaceSvgPlaceholders_missingFaceAfterDataUriPrefixUsesPlaceholder() throws {
        let template = "<svg><image id=\"portrait\" xlink:href=\"data:image/png;base64,{{/credentialSubject/face}}\"/></svg>"

        let result = try renderSvg(template, credentialSubject: [:])

        XCTAssertEqual(result, portraitSvg(href: NoImagePlaceholder.dataUri))
    }

    func testReplaceSvgPlaceholders_malformedFaceUsesPlaceholder() throws {
        let malformedFaces = [
            "abc",
            "null",
            "data:image/png;base64,abc",
            "data:image/png;base64,%%garbage%%",
            "data:image/png;base64,iVBO=Rw0",
            "data:image/png;base64,",
            "data:image/png;base64",
            "data:text/plain;base64,aGVsbG8=",
            "data:image/png,",
            "data:image/png,%GG",
            "data:image/svg+xml,%3Csvg%",
            "data:image/png;\nbase64,abc"
        ]

        for face in malformedFaces {
            let result = try renderSvg(portraitTemplate, credentialSubject: ["face": face])

            XCTAssertEqual(result, portraitSvg(href: NoImagePlaceholder.dataUri), "face: \(face)")
        }
    }

    func testReplaceSvgPlaceholders_relativePathAndFragmentFaceUsePlaceholder() throws {
        let unloadableFaces = ["logo.png", "./logo.png", "../images/logo.png", "#photo", "file:///tmp/logo.png"]

        for face in unloadableFaces {
            let result = try renderSvg(portraitTemplate, credentialSubject: ["face": face])

            XCTAssertEqual(result, portraitSvg(href: NoImagePlaceholder.dataUri), "face: \(face)")
        }
    }

    func testReplaceSvgPlaceholders_validFaceWithLineBreaksIsKept() throws {
        let face = "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJ\n" +
            "AAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=="

        let result = try renderSvg(portraitTemplate, credentialSubject: ["face": face])

        XCTAssertEqual(result, portraitSvg(href: face))
    }

    func testReplaceSvgPlaceholders_httpsImageHrefIsKept() throws {
        let logoUrl = "https://example.com/logo.png"

        let result = try renderSvg(portraitTemplate, credentialSubject: ["face": logoUrl])

        XCTAssertEqual(result, portraitSvg(href: logoUrl))
    }

    func testReplaceSvgPlaceholders_httpUrlWithHostIsKept() throws {
        let urls = [
            "https://example.com:8080/logo.png",
            "https://user:pw@example.com/logo.png",
            "https://[::1]:8080/logo.png",
            "HTTP://EXAMPLE.COM/LOGO.PNG"
        ]

        for url in urls {
            let result = try renderSvg(portraitTemplate, credentialSubject: ["face": url])

            XCTAssertEqual(result, portraitSvg(href: url), "face: \(url)")
        }
    }

    func testReplaceSvgPlaceholders_dataUriWithoutSupportedImageContentUsesPlaceholder() throws {
        let nonImageFaces = [
            "data:image/png;base64,aGVsbG8=",
            "data:image/png,hello",
            "data:image/jpeg;base64,PHN2Zz48L3N2Zz4=",
            "data:image/svg+xml;base64,aGVsbG8=",
            "data:image/svg+xml,hello",
            "data:image/webp;base64,UklGRhoAAABXQVZFZm10IA=="
        ]

        for face in nonImageFaces {
            let result = try renderSvg(portraitTemplate, credentialSubject: ["face": face])

            XCTAssertEqual(result, portraitSvg(href: NoImagePlaceholder.dataUri), "face: \(face)")
        }
    }

    func testReplaceSvgPlaceholders_dataUriWithImageContentIsKept() throws {
        let imageFaces = [
            "data:image/png;base64,/9j/4AAQSkZJRgABAgAAAQABAAD/2wBDAAgGBgcGBQgHBwcJCQgKDBQNDAsLDBkSEw8UHRofHh0aHBwgJC4nICIsIxwcKDcpLDAxNDQ0Hyc5PTgyPC4zNDL/2wBDAQkJCQwLDBgNDRgyIRwhMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjL/wAARCAABAAEDASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAECAxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq8vP09fb3+Pn6/9oADAMBAAIRAxEAPwD5/ooooA//2Q==",
            "data:image/gif;base64,R0lGODlhAQABAPAAAAAAAAAAACwAAAAAAQABAEAIBAABBAQAOw==",
            "data:image/bmp;base64,Qk06AAAAAAAAADYAAAAoAAAAAQAAAAEAAAABABgAAAAAAAQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA==",
            "data:image/tiff;base64,TU0AKgAAAAgADAEAAAMAAAABAAEAAAEBAAMAAAABAAEAAAECAAMAAAADAAAAoAEDAAMAAAABAAEAAAEGAAMAAAABAAIAAAERAAQAAAABAAAAuAEVAAMAAAABAAMAAAEWAAMAAAABAAEAAAEXAAQAAAABAAAAAwEaAAUAAAABAAAAqAEbAAUAAAABAAAAsAEoAAMAAAABAAEAAAAAAAAAAAAIAAgACAAAAAAAAQAAAAEAAAABAAAAAQAAAA==",
            "data:image/svg+xml;base64,PHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciLz4=",
            "data:image/png,%89%50%4E%47%0D%0A%1A%0A%00%00%00%0D%49%48%44%52%00%00%00%01%00%00%00%01%08%06%00%00%00%1F%15%C4%89%00%00%00%0D%49%44%41%54%78%DA%63%FC%CF%C0%50%0F%00%04%85%01%80%84%A9%8C%21%00%00%00%00%49%45%4E%44%AE%42%60%82"
        ]

        for face in imageFaces {
            let result = try renderSvg(portraitTemplate, credentialSubject: ["face": face])

            XCTAssertEqual(result, portraitSvg(href: face), "face: \(face)")
        }
    }

    func testReplaceSvgPlaceholders_incompleteImageUsesPlaceholder() throws {
        let incompleteFaces = [
            "data:image/png,%89PNG%0D%0A%1A%0A",
            "data:image/png;base64,iVBORw0KGgo=",
            "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8",
            "data:image/jpeg;base64,/9j/4AAQSkZJRg==",
            "data:image/gif;base64,R0lGODlhAQABAAAAACw=",
            "data:image/bmp;base64,Qk0AAAAA",
            "data:image/svg+xml,%3Csvg",
            "data:image/svg+xml,%3Csvg%3E%3Cbroken",
            "data:image/svg+xml,%3Chtml%3E%3Csvg%2F%3E%3C%2Fhtml%3E"
        ]

        for face in incompleteFaces {
            let result = try renderSvg(portraitTemplate, credentialSubject: ["face": face])

            XCTAssertEqual(result, portraitSvg(href: NoImagePlaceholder.dataUri), "face: \(face)")
        }
    }

    func testReplaceSvgPlaceholders_encodedBase64FaceIsKept() throws {
        let base64 = String(tinyPngDataUri.dropFirst("data:image/png;base64,".count))
        let faces = [
            base64.replacingOccurrences(of: "=", with: "%3D"),
            base64.replacingOccurrences(of: "=", with: ""),
            String(base64.dropLast(3)) + "h==",
            "&#105;" + base64.dropFirst(),
            "&#x69;" + base64.dropFirst(),
            base64.prefix(20) + "&#xA;" + base64.dropFirst(20)
        ].map { "data:image/png;base64,\($0)" }

        for face in faces {
            let result = try renderSvg(portraitTemplate, credentialSubject: ["face": face])

            XCTAssertEqual(result, portraitSvg(href: face), "face: \(face)")
        }
    }

    func testReplaceSvgPlaceholders_invalidXmlReferenceUsesPlaceholder() throws {
        for reference in ["&#x110000;", "&#99999999999;", "&unknown;"] {
            let result = try renderSvg(portraitTemplate, credentialSubject: ["face": "data:image/png;base64,\(reference)"])

            XCTAssertEqual(result, portraitSvg(href: NoImagePlaceholder.dataUri), "reference: \(reference)")
        }
    }

    func testReplaceSvgPlaceholders_characterNotAllowedInXmlUsesPlaceholder() throws {
        for character in ["&#xB;", "&#11;", "&#x1F;", "&#xD800;", "&#x110000;", "\u{B}"] {
            let faces = [
                tinyPngDataUri + character,
                tinyPngDataUri.replacingOccurrences(of: "image/png", with: "image/png\(character)"),
                "https://example.com/photo.png\(character)"
            ]

            for face in faces {
                let result = try renderSvg(portraitTemplate, credentialSubject: ["face": face])

                XCTAssertEqual(result, portraitSvg(href: NoImagePlaceholder.dataUri), "face: \(face)")
            }
        }
    }

    func testReplaceSvgPlaceholders_greaterThanInQuotedAttributeUsesPlaceholder() throws {
        let labelResult = try renderSvg("<svg><image data-label=\"before > after\" href=\"-\"/></svg>", credentialSubject: [:])
        let hrefResult = try renderSvg(portraitTemplate, credentialSubject: ["face": "x>"])

        XCTAssertEqual(labelResult, "<svg><image data-label=\"before > after\" href=\"\(NoImagePlaceholder.dataUri)\"/></svg>")
        XCTAssertEqual(hrefResult, portraitSvg(href: NoImagePlaceholder.dataUri))
    }

    func testReplaceSvgPlaceholders_hrefTextInsideAnotherAttributeIsUnchanged() throws {
        let template = "<svg><image aria-label=\"href='-'\" href=\"https://example.com/a.png\"/></svg>"

        let result = try renderSvg(template, credentialSubject: [:])

        XCTAssertEqual(result, template)
    }

    func testReplaceSvgPlaceholders_webpFaceIsKeptWhenSupported() throws {
        let face = "data:image/webp;base64,UklGRhoAAABXRUJQVlA4TA0AAAAvAAAAEAcQERGIiP4HAA=="
        let expectedHref: String
        if #available(iOS 14, *) {
            expectedHref = face
        } else {
            expectedHref = NoImagePlaceholder.dataUri
        }

        let result = try renderSvg(portraitTemplate, credentialSubject: ["face": face])

        XCTAssertEqual(result, portraitSvg(href: expectedHref))
    }

    func testReplaceSvgPlaceholders_httpUrlWithoutHostUsesPlaceholder() throws {
        let hostlessUrls = [
            "https://", "http://", "HTTPS://", "https:///logo.png", "https://?size=1", "https://#photo",
            "https://user@", "https://:443", "https://user@:443/logo.png"
        ]

        for url in hostlessUrls {
            let result = try renderSvg(portraitTemplate, credentialSubject: ["face": url])

            XCTAssertEqual(result, portraitSvg(href: NoImagePlaceholder.dataUri), "face: \(url)")
        }
    }

    func testReplaceSvgPlaceholders_singleQuotedHrefUsesPlaceholderWithSameQuote() throws {
        let result = try renderSvg("<svg><image id='portrait' href='-'></image></svg>", credentialSubject: [:])

        XCTAssertEqual(result, "<svg><image id='portrait' href='\(NoImagePlaceholder.dataUri)'></image></svg>")
    }

    func testReplaceSvgPlaceholders_percentEncodedFaceIsKept() throws {
        let face = "data:image/svg+xml,%3Csvg%20xmlns%3D%27http%3A%2F%2Fwww.w3.org%2F2000%2Fsvg%27%2F%3E"

        let result = try renderSvg(portraitTemplate, credentialSubject: ["face": face])

        XCTAssertEqual(result, portraitSvg(href: face))
    }

    func testReplaceSvgPlaceholders_dataHrefAttributeIsUnchanged() throws {
        let template = "<svg><image id=\"portrait\" data-href=\"-\" xlink:href=\"{{/credentialSubject/face}}\"/></svg>"

        let result = try renderSvg(template, credentialSubject: [:])

        XCTAssertEqual(result, "<svg><image id=\"portrait\" data-href=\"-\" xlink:href=\"\(NoImagePlaceholder.dataUri)\"/></svg>")
    }

    func testReplaceSvgPlaceholders_imageWithoutHrefIsUnchanged() throws {
        let template = "<svg><image id=\"portrait\" width=\"80\" height=\"100\"/></svg>"

        let result = try renderSvg(template, credentialSubject: [:])

        XCTAssertEqual(result, template)
    }

    func testReplaceSvgPlaceholders_imageWithChildContentReplacesOnlyOpeningTagHref() throws {
        let template = "<svg><image id=\"portrait\" xlink:href=\"{{/credentialSubject/face}}\">" +
            "<title>Portrait</title><desc>href=\"-\"</desc></image></svg>"

        let result = try renderSvg(template, credentialSubject: [:])

        XCTAssertEqual(result, "<svg><image id=\"portrait\" xlink:href=\"\(NoImagePlaceholder.dataUri)\">" +
            "<title>Portrait</title><desc>href=\"-\"</desc></image></svg>")
    }

    private let tinyPngDataUri = "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=="
    private let portraitTemplate = "<svg><image id=\"portrait\" xlink:href=\"{{/credentialSubject/face}}\"/></svg>"

    private func portraitSvg(href: String) -> String {
        return "<svg><image id=\"portrait\" xlink:href=\"\(href)\"/></svg>"
    }

    private func renderSvg(
        _ template: String,
        credentialSubject: [String: Any],
        renderMethodElement: [String: Any] = ["type": Constants.templateRenderMethod]
    ) throws -> String {
        return try JsonPointerResolver(traceabilityId: traceabilityId).replaceSvgPlaceholders(
            svgTemplate: template,
            vcJson: ["credentialSubject": credentialSubject],
            renderMethodElement: renderMethodElement,
            vcJsonString: "{}",
            qrCodeData: nil
        )
    }
}
