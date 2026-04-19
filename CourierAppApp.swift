import SwiftUI
import FirebaseCore
import FirebaseMessaging

// Аналог инициализации Firebase и базовых системных настроек
class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil) -> Bool {
        
        // Инициализация Firebase (аналог того, что происходит под капотом в Android)
        FirebaseApp.configure()
        
        return true
    }
}

@main
struct CourierAppApp: App {
    // Подключаем AppDelegate к нашему SwiftUI приложению
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    
    // Аналог SharedPreferences.getBoolean("isFirstLaunch", true)
    @AppStorage("isFirstLaunch") var isFirstLaunch: Bool = true
    
    // Аналог SharedPreferences.getString("cookie", null)
    @AppStorage("cookie") var savedCookie: String = ""

    var body: some Scene {
        WindowGroup {
            // Маршрутизация стартового экрана (аналог startDestination в MainActivity)
            if isFirstLaunch {
                OnboardingView(isFirstLaunch: $isFirstLaunch)
            } else if !savedCookie.isEmpty {
                // Если есть кука/токен, пускаем к заказам
                MainTabView()
            } else {
                // Иначе отправляем на логин
                LoginView()
            }
        }
    }
}
