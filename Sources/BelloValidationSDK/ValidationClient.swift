import Foundation

public final class ValidationClient {
    
    private let apiKey: String
    private let baseURL: URL
    private let urlSession: URLSession // Inyectable para testing

    public init(apiKey: String, baseURL: String = "https://api.bello.com/", urlSession: URLSession = .shared) {
        self.apiKey = apiKey
        // Garantizar que la URL base es válida, si no, fallar la inicialización
        guard let url = URL(string: baseURL) else {
            fatalError("Invalid base URL provided.")
        }
        self.baseURL = url
        self.urlSession = urlSession
    }
    
    // MARK: - Petición Principal
    
    public func validateDocument(payload: ValidationPayload) async throws -> ValidationResult {
        
        let url = baseURL.appendingPathComponent("v1/validate-document")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        
        // 1. Configurar headers
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        
        // 2. Codificar Payload a JSON
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase // Para compatibilidad con JSON
        request.httpBody = try encoder.encode(payload)
        
        // 3. Realizar la petición asíncrona
        let (data, response) = try await urlSession.data(for: request)
        
        // 4. Manejar errores de red/URLSession
        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.unknownError
        }
        
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase // Para compatibilidad con JSON
        
        switch httpResponse.statusCode {
        case 200:
            // Éxito: Decodificar el resultado
            return try decoder.decode(ValidationResult.self, from: data)
            
        case 422:
            // Fallo de Validación: Decodificar el cuerpo para extraer detalles
            let errorResult = try decoder.decode(ValidationResult.self, from: data)
            throw BelloValidationError.documentValidationFailed(
                message: errorResult.message ?? "Validation failed.", 
                details: errorResult.errors ?? "No specific details."
            )
            
        case 403:
            // Límite de Uso: Decodificar el cuerpo para obtener el mensaje
            let errorResult = try decoder.decode(ValidationResult.self, from: data)
            throw BelloValidationError.usageLimitExceeded(
                message: errorResult.message ?? "Usage limit exceeded."
            )
            
        default:
            // Otros errores HTTP (4xx o 5xx)
            let errorResult = try decoder.decode(ValidationResult.self, from: data)
            throw APIError.httpError(
                statusCode: httpResponse.statusCode, 
                message: errorResult.message ?? "HTTP Error."
            )
        }
    }
}