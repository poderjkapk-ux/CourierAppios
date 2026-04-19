
import Foundation
import CoreLocation
import SwiftUI

// Наш аналог LocationTracker.kt и FusedLocationProviderClient
class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    
    private let manager = CLLocationManager()
    
    // Переменные, за изменением которых будет следить интерфейс
    @Published var userLocation: CLLocation?
    @Published var isTracking = false
    
    // Достаем токен авторизации (cookie)
    @AppStorage("cookie") var savedCookie: String = ""
    
    override init() {
        super.init()
        manager.delegate = self
        // Настраиваем высокую точность, как Priority.PRIORITY_HIGH_ACCURACY
        manager.desiredAccuracy = kCLLocationAccuracyBest
        // Разрешаем работу в фоновом режиме (когда приложение свернуто)
        manager.allowsBackgroundLocationUpdates = true
        manager.pausesLocationUpdatesAutomatically = false
        // Обновлять не чаще чем каждые 10 метров (аналог setMinUpdateIntervalMillis)
        manager.distanceFilter = 10
    }
    
    // Запрос разрешений у пользователя
    func requestPermissions() {
        // Запрашиваем "Всегда", так как курьер должен отслеживаться в фоне
        manager.requestAlwaysAuthorization()
    }
    
    // Старт службы геолокации
    func startTracking() {
        manager.startUpdatingLocation()
        isTracking = true
    }
    
    // Остановка службы геолокации
    func stopTracking() {
        manager.stopUpdatingLocation()
        isTracking = false
    }
    
    // Этот метод вызывается системой, когда приходят новые координаты от спутника
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        
        let lat = location.coordinate.latitude
        let lon = location.coordinate.longitude
        
        // --- ЗАЩИТА ОТ РЕБ (GPS SPOOFING) ---
        // Точно как в вашем коде: проверяем квадраты
        let isRealLocation = (lat > 45.0 && lat < 48.0) && (lon > 29.0 && lon < 32.0)
        
        if !isRealLocation {
            print("РЕБ DETECTED! Фейковая локация проигнорована: \(lat), \(lon)")
            return // Перерываем отправку, ждем следующего обновления
        }
        // -------------------------------------
        
        self.userLocation = location
        
        // Передаем данные для отправки на сервер
        sendLocationToServer(lat: lat, lon: lon)
    }
    
    // Обработка ошибок
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("Ошибка получения локации: \(error.localizedDescription)")
    }
    
    private func sendLocationToServer(lat: Double, lon: Double) {
        // Если курьер не авторизован - не отправляем
        guard !savedCookie.isEmpty else { return }
        
        print("Подготовка к отправке GPS: \(lat), \(lon)")
        
        // TODO: Здесь мы подключим NetworkManager для отправки через REST API и WebSocket
        // В iOS мы сделаем это чуть элегантнее, используя асинхронные задачи (async/await)
    }
}
