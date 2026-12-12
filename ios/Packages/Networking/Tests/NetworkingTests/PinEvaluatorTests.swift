import Foundation
import Security
import Testing

@testable import Networking

/// Three self-signed certificates, each with its own key (generated with openssl; the pins
/// were computed with `backend/scripts/print-pin.sh`).
private enum Fixture {
    static let current = certificate(
        """
        MIICxzCCAa+gAwIBAgIJAIryZHf/FxUsMA0GCSqGSIb3DQEBCwUAMBYxFDASBgNVBAMMC2xvY2FsaG9zdC1hMB4XDTI2MTIxMjA1
        MTkyN1oXDTM2MTIwOTA1MTkyN1owFjEUMBIGA1UEAwwLbG9jYWxob3N0LWEwggEiMA0GCSqGSIb3DQEBAQUAA4IBDwAwggEKAoIB
        AQC/mQa2RhHX2dBR8xsqw/6JmNMJaCMZqEpiVRRhWw/xXJDBfAO+SqgbK7ewMO/Q/c+J+DvoUkW9OmsF5yqwYq1/CVwgGXqCoEEz
        gLqCSZuL3N0/LuRLiTMze4bpngsgEZaVIOwxlBfkJUnWW6BYZ76X+++FWJsAtt0ATN9FDnyjVz/J3tK8UPCfiYdjwg5Tl0yjwSny
        KUBMVPbX65BIZalONof/qqAsYaaNAIF+9QF5TO8B4wOReCl4gYv+7Ji60NDtC9q8Og28FZHcQYpgvRE+/437ZVG9ppb6/Y0i51Qz
        /AzdpWktAzSTJ3pzLtyJxAKibPeAMl/uhuuOmFdAoLdfAgMBAAGjGDAWMBQGA1UdEQQNMAuCCWxvY2FsaG9zdDANBgkqhkiG9w0B
        AQsFAAOCAQEAbiHGv2xshJvFzJhnCBajm9CFyJ/Etgn1MR34cRRMEJKedVKwiopHDQfycqJPOcjJh+Q1GpTSW2jhuDnRgjy4w/r1
        YL/Zn6aVeA5n7MPRRBBGzt1+DJmLNJStxpLgwa5qw12LCUJCO/agNllSwNGR5jG9x4ACU4SsiPF8a2t2sba1DRRtSsGQO1YqvJGQ
        GqaehHctnp3VKsYXOGYAayPoiR9KPniLOnwYI3T2ldYMkv194CSm+XXo+vmeF/LSXHSLxUNpCk5B86LH3FGmFMzUlKQHr6s16fa0
        GIufeSAnRU8jIH+AYV6lU7YschuFkteKW4XVc4TbcOwl1BxIatnEpQ==
        """
    )
    static let backup = certificate(
        """
        MIICxzCCAa+gAwIBAgIJAL5j3VgwdgrvMA0GCSqGSIb3DQEBCwUAMBYxFDASBgNVBAMMC2xvY2FsaG9zdC1iMB4XDTI2MTIxMjA1
        MTkyN1oXDTM2MTIwOTA1MTkyN1owFjEUMBIGA1UEAwwLbG9jYWxob3N0LWIwggEiMA0GCSqGSIb3DQEBAQUAA4IBDwAwggEKAoIB
        AQCtiXtkiKH+yPJlpWHgNA+s/xdlkyUnuWARnhSuubybuTUPL8iC0YulvpurS+2ePHjyoMG/na+u5LREZmUfrDZQTuJf/iJC0+nH
        Hn/uh/r2PBjzxwltWD0UdAI9CmRwjZcGJP3K7/iX7ZTpDR8qrrfxj7aLe85p6GipA9L+JFYY4HGzcVmlM7pc4xD8F0BijnESgKD6
        MMlnlP3VdjXFdVO+jMFVuMqnXT64FsttEjpJAiaJWu3al3bCu91Px5EGDUAjVCOVaZ90ROLQEXTTzYkG0btbmfUGVG7Rr0YceI4j
        83xHnuF8Iu1b/fwRcfgdO7DBmBQCgD+9/KKXVXoc3gsJAgMBAAGjGDAWMBQGA1UdEQQNMAuCCWxvY2FsaG9zdDANBgkqhkiG9w0B
        AQsFAAOCAQEABDzxuniVPbxGaSn5lE8guClNk4hny0aTamxRBvWi3Lqm+VMmTzgA7b2eFc5NWhkQTOgN2t/Ch240KED+aFVL9jy9
        jG/YlD0h4oPXY41RjtDIrbWUm8jg0+OePEBx3K23nxMsAUk7PR9hOyrf3/HRbgVKbExLEQT8RwerACkKqx3MN7IP0/OlaOSzvDf/
        hRD3HLP+bF5GZ6lO0uyY4AW+qjdVyxWR5HG8oYVtRcs3x0gLgx4ap6cqCOyRl3SOGZ9dZnXNBTqs7plM9A0Z4UjmSuyDvEvMIf6i
        yffyFseEE7T+E/Cs/VbezMkOtBJxwK6XPue6PrxCzr4mrFaVLOgsPw==
        """
    )
    static let impostor = certificate(
        """
        MIICxzCCAa+gAwIBAgIJAJ6pBM/PVCGNMA0GCSqGSIb3DQEBCwUAMBYxFDASBgNVBAMMC2xvY2FsaG9zdC1jMB4XDTI2MTIxMjA1
        MTkyN1oXDTM2MTIwOTA1MTkyN1owFjEUMBIGA1UEAwwLbG9jYWxob3N0LWMwggEiMA0GCSqGSIb3DQEBAQUAA4IBDwAwggEKAoIB
        AQDAkixG0FK9QyP9cNEZPGmNIsP34rgLihdOrGc/0qux0JCm8498TJyOJktUMMUDrEmdWrAnjUzvO1giDz5fBZ0eYgQbIzzBJ0jc
        cObyXEwYhfbEFdEj7W8aFI5aVbx0JWAGIqYuvLAnzjRd1xzPWW93q1SxH3j+RPugQifQLTwVghTepNxljZdi22Khn8DgxJmybDck
        Nq/Wtx9KjbybnuEQYxWL8XF6z4ZgAasU0U68RUrS81Gu2PNXRrLQh3EKh+ThD0LUIh/+libfiB0pKb4Qz4qA+Rs2H5kzyxdJ5Iv1
        lQKgVKpVnSS7JmiOu+LBbxEUDuS/40kP3pxXRtSCPD8vAgMBAAGjGDAWMBQGA1UdEQQNMAuCCWxvY2FsaG9zdDANBgkqhkiG9w0B
        AQsFAAOCAQEALxPkt0W8Sw3jj+b7jR0r8epIhNz8ZUL9oCotL+c2LY+XuVY0sMRiNGfYW1aWFr0gr+Xd7kPNzBwkIDruZTBwLfxg
        poH4vQCAq/WPWuWWIHOOzTeXZfVwmF0eOf8ijEVSZA37Ug20yIaqqdptQB1orpcPo0+I+Ys5wFu/ts8tYUX1GZZqyT53nsEbdgUm
        zLWCvkT/HzUHNHK+6i6niwYo7MksN/68L6J4v/8smUm4Ks6P4Jk8+oSctwhknJyUTiTDIDtXQKCzbjtUqjCidpCabCmY8iPYdNrq
        +Q2HgNqbItQueTNjTI8+/phAgiFqvotUkvOHX3zoXq0guM+7eNLNcw==
        """
    )

    static let currentPin = PublicKeyPin("HmVlAM1HQ6iokDRD+IcATAsW5N2UCMw/TYyH0Fmw66U=")
    static let backupPin = PublicKeyPin("eSwow19b22OaQdQJNMQYLTbHe+Yk4rcNJjI9JHxhLrE=")

    static func certificate(_ base64: String) -> SecCertificate {
        guard
            let der = Data(base64Encoded: base64, options: .ignoreUnknownCharacters),
            let certificate = SecCertificateCreateWithData(nil, der as CFData)
        else { preconditionFailure("Fixture certificate is not valid") }
        return certificate
    }

    static func trust(for certificate: SecCertificate) -> SecTrust {
        var trust: SecTrust?
        SecTrustCreateWithCertificates(certificate, SecPolicyCreateBasicX509(), &trust)
        guard let trust else { preconditionFailure("Could not build a trust") }
        return trust
    }
}

@Suite struct PinEvaluatorTests {
    private let evaluator = PinEvaluator(
        pins: [Fixture.currentPin, Fixture.backupPin],
        requiresSystemTrust: false
    )

    @Test func fingerprintMatchesTheValueOpenSSLPrints() {
        #expect(PublicKeyPin(certificate: Fixture.current) == Fixture.currentPin)
        #expect(PublicKeyPin(certificate: Fixture.backup) == Fixture.backupPin)
    }

    @Test func acceptsTheCurrentKey() {
        #expect(evaluator.isTrusted(Fixture.trust(for: Fixture.current)))
    }

    @Test func acceptsTheBackupKey() {
        #expect(evaluator.isTrusted(Fixture.trust(for: Fixture.backup)))
    }

    @Test func rejectsAWrongCertificate() {
        #expect(!evaluator.isTrusted(Fixture.trust(for: Fixture.impostor)))
    }

    @Test func rejectsEverythingWhenNoPinIsConfigured() {
        let empty = PinEvaluator(pins: [], requiresSystemTrust: false)
        #expect(!empty.isTrusted(Fixture.trust(for: Fixture.current)))
    }

    @Test func aSelfSignedCertificateFailsTheSystemChecksEvenWithTheRightKey() {
        let strict = PinEvaluator(pins: [Fixture.currentPin, Fixture.backupPin])
        #expect(!strict.isTrusted(Fixture.trust(for: Fixture.current)))
    }
}
