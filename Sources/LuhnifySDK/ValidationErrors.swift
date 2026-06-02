import Foundation

// MARK: - 1. Tipos de Error Específicos de la API

public enum BelloValidationError: Error {
    /// Error 422: Fallo específico en el formato del documento.
    case documentValidationFailed(message: String, details: String)
    
    /// Error 403: Límite de uso diario o mensual excedido.
    case usageLimitExceeded(message: String)
}

// MARK: - 2. Error General de la API o de Red

public enum APIError: Error {
    /// Errores de red o de URLSession (ej: desconexión, timeout).
    case networkError(Error)
    
    /// Error al codificar o decodificar JSON.
    case decodingError(Error)
    
    /// Errores HTTP no específicos (ej: 400 Bad Request, 500 Internal Server Error).
    case httpError(statusCode: Int, message: String)
    
    /// Cualquier otro error interno desconocido.
    case unknownError
}