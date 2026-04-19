import Foundation
import Combine

// MARK: - Модели данных (Аналоги Data Classes в Kotlin)
// Примечание: Добавьте сюда остальные поля, которые возвращает ваш сервер для каждой модели

struct EmptyRequest: Codable {}

struct CourierProfile: Codable {
    let isOnline: Bool
    // Добавьте другие поля профиля (имя, телефон, баланс и т.д.)
}

struct OpenOrder: Codable, Identifiable {
    let id: Int
    // Добавьте цену, адреса, дистанцию и т.д.
}

struct ActiveJobsResponse: Codable {
    let active: Bool
    let jobs: [ActiveJobSummary]
}

struct ActiveJobSummary: Codable, Identifiable {
    let id: Int
}

struct ActiveJobDetailResponse: Codable {
    let active: Bool
    let job: ActiveJobDetail?
}

struct ActiveJobDetail: Codable, Identifiable {
    let id: Int
    // Дополнительные поля активного заказа
}

struct HistoryOrder: Codable, Identifiable {
    let id: Int
}

struct Announcement: Codable, Identifiable {
    let id: Int
}

struct Motivator: Codable, Identifiable {
    let id: Int
}

struct StatusResponse: Codable {
    let isOnline: Bool
}

// Перечисление событий WebSocket для передачи в интерфейс
enum WSEvent {
    case authError
    case newOrder
    case jobUpdate
    case jobReady
    case directOffer(String) // Передаем сырой JSON для парсинга в UI
}

// MARK: - Network Manager

class NetworkManager: ObservableObject {
    static let shared = NetworkManager()
    
    // ВАЖНО: Замените на ваши реальные URL
    private let baseURL = "https://restify.site/api"
    private let wsURL = "wss://restify.site/ws"
    
    private var webSocketTask: URLSessionWebSocketTask?
    
    // Publisher для рассылки событий WebSocket по всему приложению (аналог Flow.collect)
    let wsEventPublisher = PassthroughSubject<WSEvent, Never>()
    
    // Базовый метод для создания запросов
    private func createRequest(path: String, method: String = "GET", cookie: String? = nil, body: Data? = nil) -> URLRequest {
        guard let url = URL(string: "\(baseURL)\(path)") else {
            fatalError("Invalid URL: \(baseURL)\(path)")
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        if let cookie = cookie {
            request.setValue("courier_token=\(cookie)", forHTTPHeaderField: "Cookie")
        }
        
        if let body = body {
            request.httpBody = body
        }
        
        return request
    }
    
    // MARK: - REST API: Авторизация и профиль
    
    func login(phone: String, password: String) async throws -> String? {
        let body = try? JSONSerialization.data(withJSONObject: ["phone": phone, "password": password])
        let request = createRequest(path: "/login", method: "POST", body: body)
        
        let (_, response) = try await URLSession.shared.data(for: request)
        
        if let httpResponse = response as? HTTPURLResponse,
           (200...299).contains(httpResponse.statusCode) || httpResponse.statusCode == 302 || httpResponse.statusCode == 303 {
            
            if let headers = httpResponse.allHeaderFields as? [String: String],
               let setCookie = headers["Set-Cookie"], setCookie.contains("courier_token") {
                let parts = setCookie.split(separator: ";")
                if let tokenPart = parts.first {
                    return String(tokenPart).replacingOccurrences(of: "courier_token=", with: "")
                }
            }
        }
        return nil
    }
    
    func getProfile(cookie: String) async throws -> CourierProfile {
        let request = createRequest(path: "/profile", cookie: cookie)
        let (data, _) = try await URLSession.shared.data(for: request)
        return try JSONDecoder().decode(CourierProfile.self, from: data)
    }
    
    func toggleStatus(cookie: String) async throws -> StatusResponse {
        let request = createRequest(path: "/status/toggle", method: "POST", cookie: cookie)
        let (data, _) = try await URLSession.shared.data(for: request)
        return try JSONDecoder().decode(StatusResponse.self, from: data)
    }
    
    func sendFcmToken(cookie: String, token: String) async throws {
        let body = try? JSONSerialization.data(withJSONObject: ["token": token])
        let request = createRequest(path: "/fcm-token", method: "POST", cookie: cookie, body: body)
        let _ = try await URLSession.shared.data(for: request)
    }
    
    // MARK: - REST API: Заказы
    
    func getOpenOrders(cookie: String, lat: Double, lon: Double) async throws -> [OpenOrder] {
        let request = createRequest(path: "/orders/open?lat=\(lat)&lon=\(lon)", cookie: cookie)
        let (data, _) = try await URLSession.shared.data(for: request)
        return try JSONDecoder().decode([OpenOrder].self, from: data)
    }
    
    func getDirectOffers(cookie: String) async throws -> [OpenOrder] {
        let request = createRequest(path: "/orders/direct", cookie: cookie)
        let (data, _) = try await URLSession.shared.data(for: request)
        return try JSONDecoder().decode([OpenOrder].self, from: data)
    }
    
    func acceptOrder(cookie: String, jobId: Int) async throws -> Bool {
        let request = createRequest(path: "/orders/accept/\(jobId)", method: "POST", cookie: cookie)
        let (_, response) = try await URLSession.shared.data(for: request)
        if let httpRes = response as? HTTPURLResponse {
            return (200...299).contains(httpRes.statusCode)
        }
        return false
    }
    
    func declineDirectOrder(cookie: String, jobId: Int) async throws {
        let request = createRequest(path: "/orders/direct/decline/\(jobId)", method: "POST", cookie: cookie)
        let _ = try await URLSession.shared.data(for: request)
    }
    
    // MARK: - REST API: Активные задачи
    
    func getActiveJobs(cookie: String) async throws -> ActiveJobsResponse {
        let request = createRequest(path: "/jobs/active", cookie: cookie)
        let (data, _) = try await URLSession.shared.data(for: request)
        return try JSONDecoder().decode(ActiveJobsResponse.self, from: data)
    }
    
    func getActiveJob(cookie: String, jobId: Int) async throws -> ActiveJobDetailResponse {
        let request = createRequest(path: "/jobs/active/\(jobId)", cookie: cookie)
        let (data, _) = try await URLSession.shared.data(for: request)
        return try JSONDecoder().decode(ActiveJobDetailResponse.self, from: data)
    }
    
    func arrivedAtPickup(cookie: String, jobId: Int) async throws {
        let request = createRequest(path: "/jobs/\(jobId)/arrived", method: "POST", cookie: cookie)
        let _ = try await URLSession.shared.data(for: request)
    }
    
    func updateJobStatus(cookie: String, jobId: Int, status: String) async throws {
        let body = try? JSONSerialization.data(withJSONObject: ["status": status])
        let request = createRequest(path: "/jobs/\(jobId)/status", method: "POST", cookie: cookie, body: body)
        let _ = try await URLSession.shared.data(for: request)
    }
    
    // MARK: - REST API: История и прочее
    
    func getHistory(cookie: String) async throws -> [HistoryOrder] {
        let request = createRequest(path: "/history", cookie: cookie)
        let (data, _) = try await URLSession.shared.data(for: request)
        return try JSONDecoder().decode([HistoryOrder].self, from: data)
    }
    
    func getAnnouncements(cookie: String) async throws -> [Announcement] {
        let request = createRequest(path: "/announcements", cookie: cookie)
        let (data, _) = try await URLSession.shared.data(for: request)
        return try JSONDecoder().decode([Announcement].self, from: data)
    }
    
    func dismissAnnouncement(cookie: String, annId: Int) async throws {
        let request = createRequest(path: "/announcements/\(annId)/dismiss", method: "POST", cookie: cookie)
        let _ = try await URLSession.shared.data(for: request)
    }
    
    func getMotivators(cookie: String) async throws -> [Motivator] {
        let request = createRequest(path: "/motivators", cookie: cookie)
        let (data, _) = try await URLSession.shared.data(for: request)
        return try JSONDecoder().decode([Motivator].self, from: data)
    }
    
    // MARK: - REST API: Локация
    
    func sendLocation(cookie: String, lat: Double, lon: Double) async throws {
        let body = try? JSONSerialization.data(withJSONObject: ["lat": lat, "lon": lon])
        let request = createRequest(path: "/location", method: "POST", cookie: cookie, body: body)
        let _ = try await URLSession.shared.data(for: request)
    }
    
    // MARK: - WebSocket
    
    func connectWebSocket(cookie: String) {
        guard let url = URL(string: wsURL) else { return }
        
        var request = URLRequest(url: url)
        request.setValue("courier_token=\(cookie)", forHTTPHeaderField: "Cookie")
        
        webSocketTask = URLSession.shared.webSocketTask(with: request)
        webSocketTask?.resume()
        
        print("WebSocket: Подключение установлено")
        receiveWebSocketMessage()
    }
    
    func disconnectWebSocket() {
        webSocketTask?.cancel(with: .goingAway, reason: nil)
        webSocketTask = nil
        print("WebSocket: Отключено")
    }
    
    private func receiveWebSocketMessage() {
        webSocketTask?.receive { [weak self] result in
            guard let self = self else { return }
            
            switch result {
            case .success(let message):
                switch message {
                case .string(let text):
                    self.handleIncomingMessage(text)
                case .data(_):
                    break
                @unknown default:
                    break
                }
                self.receiveWebSocketMessage() // Слушаем следующее сообщение
                
            case .failure(let error):
                print("WebSocket ошибка: \(error.localizedDescription)")
                // Здесь можно добавить логику автоматического переподключения (reconnect)
            }
        }
    }
    
    private func handleIncomingMessage(_ text: String) {
        // Парсим JSON, чтобы узнать тип события (як в MainActivity: JSONObject(messageJson).getString("type"))
        guard let data = text.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let type = json["type"] as? String else {
            return
        }
        
        // Отправляем события в главный поток, чтобы UI мог обновиться
        DispatchQueue.main.async {
            switch type {
            case "auth_error":
                self.wsEventPublisher.send(.authError)
            case "new_order":
                self.wsEventPublisher.send(.newOrder)
            case "job_update":
                self.wsEventPublisher.send(.jobUpdate)
            case "job_ready":
                self.wsEventPublisher.send(.jobReady)
            case "direct_offer":
                self.wsEventPublisher.send(.directOffer(text)) // Передаем весь JSON для парсинга заказа
            default:
                break
            }
        }
    }
    
    func sendLocationWS(lat: Double, lon: Double) {
        let jsonString = """
        {"type":"location_update","lat":\(lat),"lon":\(lon)}
        """
        let message = URLSessionWebSocketTask.Message.string(jsonString)
        webSocketTask?.send(message) { error in
            if let error = error {
                print("WebSocket ошибка отправки геолокации: \(error)")
            }
        }
    }
}
