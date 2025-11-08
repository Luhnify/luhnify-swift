import Foundation

// MARK: - 1. PAYLOAD (Encodable - Para enviar a la API)

public struct ValidationPayload: Encodable {
    
    // Mapeo de camelCase a snake_case
    private enum CodingKeys: String, CodingKey {
        case countryCode = "country_code"
        case documentType = "document_type"
        case documentNumber = "document_number"
    }
    
    public let countryCode: String
    public let documentType: String
    public let documentNumber: String
    
    public init(countryCode: String, documentType: String, documentNumber: String) {
        self.countryCode = countryCode
        self.documentType = documentType
        self.documentNumber = documentNumber
    }
}

// MARK: - 2. RESULTADO (Decodable - Para recibir de la API)

public struct ValidationResult: Decodable {
    
    // Mapeo de snake_case a camelCase
    private enum CodingKeys: String, CodingKey {
        case isValid = "valid"
        case message
        case errors // Detalle de error (ej: "The document number is too short")
        case expectedFormat = "expected_format"
    }
    
    public let isValid: Bool
    public let message: String?
    
    // Estos campos solo están presentes si isValid es false o si hay un error HTTP
    public let errors: String?
    public let expectedFormat: String?
}