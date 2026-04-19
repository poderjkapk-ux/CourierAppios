import SwiftUI

struct MainTabView: View {
    // Создаем экземпляр менеджера локации (он будет жить, пока открыто это меню)
    @StateObject private var locationManager = LocationManager()
    
    // Достаем сохраненный токен (куки)
    @AppStorage("cookie") var savedCookie: String = ""
    
    var body: some View {
        TabView {
            // Вкладка 1: Список заказов
            OrdersView()
                .tabItem {
                    Label("Заказы", systemImage: "list.bullet.clipboard")
                }
            
            // Вкладка 2: История
            HistoryView()
                .tabItem {
                    Label("История", systemImage: "clock.arrow.circlepath")
                }
            
            // Вкладка 3: Профиль
            ProfileView()
                .tabItem {
                    Label("Профиль", systemImage: "person.crop.circle")
                }
        }
        .accentColor(.blue) // Цвет активной иконки в меню
        .onAppear {
            // Как только главное меню появилось на экране — запускаем сервисы
            startServices()
        }
    }
    
    private func startServices() {
        guard !savedCookie.isEmpty else { return }
        
        // 1. Подключаем WebSocket для получения заказов в реальном времени
        NetworkManager.shared.connectWebSocket(cookie: savedCookie)
        
        // 2. Запрашиваем разрешения и запускаем трекер (как в LocationTracker.kt)
        locationManager.requestPermissions()
        locationManager.startTracking()
        
        print("Сервисы курьера успешно запущены")
    }
}

// Временная заглушка для экрана Истории, чтобы проект компилировался
struct HistoryView: View {
    var body: some View {
        NavigationView {
            VStack(spacing: 15) {
                Image(systemName: "clock.badge.checkmark")
                    .font(.system(size: 50))
                    .foregroundColor(.gray)
                Text("История заказов будет здесь")
                    .foregroundColor(.secondary)
            }
            .navigationTitle("История")
        }
    }
}

struct MainTabView_Previews: PreviewProvider {
    static var previews: some View {
        MainTabView()
    }
}
