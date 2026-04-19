import SwiftUI

struct MainTabView: View {
    @StateObject private var locationManager = LocationManager()
    @AppStorage("cookie") var savedCookie: String = ""
    
    var body: some View {
        TabView {
            // Вкладка 1: Список замовлень
            OrdersView()
                .tabItem {
                    Image(systemName: "list.bullet.clipboard")
                    Text("Замовлення")
                }
            
            // Вкладка 2: Історія
            Text("Екран Історії") // Тимчасова заглушка
                .tabItem {
                    Image(systemName: "clock.arrow.circlepath")
                    Text("Історія")
                }
            
            // Вкладка 3: Профіль
            Text("Екран Профілю") // Тимчасова заглушка
                .tabItem {
                    Image(systemName: "person.crop.circle")
                    Text("Профіль")
                }
        }
        .onAppear {
            // При появі головного екрану підключаємо WebSocket
            if !savedCookie.isEmpty {
                NetworkManager.shared.connectWebSocket(cookie: savedCookie)
                // Запитуємо дозвіл на геолокацію та стартуємо її
                locationManager.requestPermissions()
                locationManager.startTracking()
            }
        }
    }
}
