import XCTest
import Foundation // Asegúrate de que Foundation está importado
@testable import BelloValidationSDK

// MARK: - 0. Actor Global de Concurrencia

// Define un Actor global para serializar el acceso al Mock
@globalActor
actor MockInterceptor {
    static let shared = MockInterceptor()
    
    // La propiedad mutable está protegida por el actor
    var requestHandler: (@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))?

    func setHandler(_ handler: @Sendable @escaping (URLRequest) throws -> (HTTPURLResponse, Data)) {
        self.requestHandler = handler
    }

    func clearHandler() {
        self.requestHandler = nil
    }
    
    // ✅ CORRECCIÓN CLAVE: El método NO es 'async' para que pueda ser llamado de forma síncrona
    func startLoadingWork(
        request: URLRequest,
        client: URLProtocolClient,
        urlProtocol: URLProtocol
    ) {
        // Accedemos directamente al estado porque el actor garantiza el aislamiento
        guard let handler = self.requestHandler else {
            fatalError("Handler is unavailable. Did you forget to set requestHandler?")
        }
        
        do {
            let (response, data) = try handler(request)
            
            // Las llamadas al cliente se realizan de forma segura
            client.urlProtocol(urlProtocol, didReceive: response, cacheStoragePolicy: .notAllowed)
            client.urlProtocol(urlProtocol, didLoad: data)
            client.urlProtocolDidFinishLoading(urlProtocol)
        } catch {
            client.urlProtocol(urlProtocol, didFailWithError: error)
        }
    }
}

// MARK: - 1. MockURLProtocol (Clase para interceptar peticiones)

// Marcamos como @unchecked Sendable para evitar quejas de captura de self en DispatchQueue
final class MockURLProtocol: URLProtocol, @unchecked Sendable {
    
    override class func canInit(with request: URLRequest) -> Bool {
        return true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        return request
    }

    override func startLoading() {
        // Capturamos las propiedades necesarias
        let request = self.request
        guard let client = self.client else { return }
        let protocolInstance = self

        // ✅ SOLUCIÓN FINAL: Usamos DispatchQueue para eliminar el error de 'Task {'
        // Usamos DispatchQueue.async para mover el trabajo fuera del hilo principal
        DispatchQueue.global(qos: .userInitiated).async {
            
            // Llama al Actor de forma síncrona/bloqueante para ejecutar la lógica en el aislamiento del Actor
            // El método 'perform' (o el llamado directo a un Actor no-async) requiere que el método del Actor NO sea 'async'
            MockInterceptor.shared.startLoadingWork(
                request: request,
                client: client,
                urlProtocol: protocolInstance
            )
        }
    }

    override func stopLoading() {
        // Requerido por URLProtocol
    }
}

// MARK: - 2. ValidationClientTests (Clase Principal de Pruebas)

final class ValidationClientTests: XCTestCase {
    
    private var sut: ValidationClient!
    private var mockSession: URLSession!
    private let mockPayload = ValidationPayload(countryCode: "es", documentType: "dni", documentNumber: "12345678Z")
    private let mockAPIKey = "mock_key_123"
    private let mockBaseURL = "https://mock.api.com/"

    override func setUp() {
        super.setUp()
        
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]
        mockSession = URLSession(configuration: config)
        
        sut = ValidationClient(apiKey: mockAPIKey, baseURL: mockBaseURL, urlSession: mockSession)
    }

    // El tearDown debe ser async para interactuar con el Actor
    override func tearDown() async throws {
        await MockInterceptor.shared.clearHandler()
        sut = nil
        mockSession = nil
        try await super.tearDown()
    }

    // MARK: - Tests de Éxito (HTTP 200)

    func test_validateDocument_success() async throws {
        let successJSON = """
        {
            "valid": true,
            "message": "Document format is valid."
        }
        """
        
        await MockInterceptor.shared.setHandler { request in
            XCTAssertEqual(request.url?.absoluteString, "https://mock.api.com/v1/validate-document")
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (response, successJSON.data(using: .utf8)!)
        }
        
        let result = try await sut.validateDocument(payload: mockPayload)
        
        XCTAssertTrue(result.isValid)
        XCTAssertEqual(result.message, "Document format is valid.")
    }

    // MARK: - Tests de Errores de la API (BelloValidationError)

    func test_validateDocument_422ValidationFailed() async {
        let errorJSON = """
        {
            "valid": false, 
            "message": "Validation failed due to format error.",
            "errors": "The document number is too short.", 
            "expected_format": "NNNNNNNNL"
        }
        """
        await MockInterceptor.shared.setHandler { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 422, httpVersion: nil, headerFields: nil)!
            return (response, errorJSON.data(using: .utf8)!)
        }
        
        do {
            _ = try await sut.validateDocument(payload: mockPayload)
            XCTFail("Se esperaba que lanzara BelloValidationError.documentValidationFailed")
        } catch let error as BelloValidationError {
            switch error {
            case .documentValidationFailed(let message, let details):
                XCTAssertEqual(message, "Validation failed due to format error.")
                XCTAssertEqual(details, "The document number is too short.")
            default:
                XCTFail("Se lanzó el error incorrecto.")
            }
        } catch {
            XCTFail("Se esperaba que se lanzara un BelloValidationError, se lanzó: \(error)")
        }
    }

    func test_validateDocument_403UsageLimitExceeded() async {
        let errorJSON = """
        {
            "valid": false,
            "message": "Daily usage limit exceeded."
        }
        """
        await MockInterceptor.shared.setHandler { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 403, httpVersion: nil, headerFields: nil)!
            return (response, errorJSON.data(using: .utf8)!)
        }
        
        do {
            _ = try await sut.validateDocument(payload: mockPayload)
            XCTFail("Se esperaba que lanzara BelloValidationError.usageLimitExceeded")
        } catch let error as BelloValidationError {
            switch error {
            case .usageLimitExceeded(let message):
                XCTAssertEqual(message, "Daily usage limit exceeded.")
            default:
                XCTFail("Se lanzó el error incorrecto.")
            }
        } catch {
            XCTFail("Se esperaba que se lanzara un BelloValidationError, se lanzó: \(error)")
        }
    }

    // MARK: - Tests de Errores Genéricos (APIError)

    func test_validateDocument_400BadRequest() async {
        let errorJSON = """
        {
            "valid": false,
            "message": "Invalid input format."
        }
        """
        await MockInterceptor.shared.setHandler { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 400, httpVersion: nil, headerFields: nil)!
            return (response, errorJSON.data(using: .utf8)!)
        }
        
        do {
            _ = try await sut.validateDocument(payload: mockPayload)
            XCTFail("Se esperaba que lanzara APIError.httpError")
        } catch let error as APIError {
            switch error {
            case .httpError(let statusCode, let message):
                XCTAssertEqual(statusCode, 400)
                XCTAssertEqual(message, "Invalid input format.")
            default:
                XCTFail("Se lanzó el error incorrecto.")
            }
        } catch {
            XCTFail("Se esperaba que se lanzara un APIError, se lanzó: \(error)")
        }
    }
}
