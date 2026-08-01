import Foundation

public final class ValidationClient {
    
    private let apiKey: String
    private let baseURL: URL
    private let urlSession: URLSession

    public init(apiKey: String, baseURL: String = "https://luhnify.com/", urlSession: URLSession = .shared) {
        self.apiKey = apiKey
        guard let url = URL(string: baseURL) else {
            fatalError("Invalid base URL provided.")
        }
        self.baseURL = url
        self.urlSession = urlSession
    }
    
    public func validateDocument(payload: ValidationPayload) async throws -> ValidationResult {
        
        let url = baseURL.appendingPathComponent("api/v1/validate")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("\(apiKey)", forHTTPHeaderField: "X-API-KEY")
        
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        request.httpBody = try encoder.encode(payload)
        
        let (data, response) = try await urlSession.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.unknownError
        }
        
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        
        switch httpResponse.statusCode {
        case 200:
            return try decoder.decode(ValidationResult.self, from: data)
            
        case 422:
            let errorResult = try decoder.decode(ValidationResult.self, from: data)
            throw BelloValidationError.documentValidationFailed(
                message: errorResult.message ?? "Validation failed.", 
                details: errorResult.errors ?? "No specific details."
            )
            
        case 403:
            let errorResult = try decoder.decode(ValidationResult.self, from: data)
            throw BelloValidationError.usageLimitExceeded(
                message: errorResult.message ?? "Usage limit exceeded."
            )
            
        default:
            let errorResult = try decoder.decode(ValidationResult.self, from: data)
            throw APIError.httpError(
                statusCode: httpResponse.statusCode, 
                message: errorResult.message ?? "HTTP Error."
            )
        }
    }
}
