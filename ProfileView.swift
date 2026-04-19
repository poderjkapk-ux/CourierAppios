import SwiftUI

struct ProfileView: View {
    @AppStorage("cookie") var savedCookie: String = ""
    
    @State private var profile: CourierProfile?
    @State private var motivators: [Motivator] = []
    @State private var isLoading = true
    
    var body: some View {
        NavigationView {
            ZStack {
                Color(.systemGroupedBackground).edgesIgnoringSafeArea(.all)
                
                if isLoading {
                    ProgressView("Завантаження профілю...")
                } else {
                    ScrollView {
                        VStack(spacing: 20) {
                            
                            // Блок інформації про кур'єра
                            VStack(spacing: 10) {
                                Image(systemName: "person.crop.circle.fill")
                                    .resizable()
                                    .frame(width: 80, height: 80)
                                    .foregroundColor(.blue)
                                    .padding(.top, 10)
                                
                                Text("Профіль Кур'єра")
                                    .font(.title2)
                                    .fontWeight(.bold)
                                
                                // Показуємо статус
                                HStack {
                                    Circle()
                                        .fill(profile?.isOnline == true ? .green : .gray)
                                        .frame(width: 10, height: 10)
                                    Text(profile?.isOnline == true ? "Ви на лінії" : "Офлайн")
                                        .font(.subheadline)
                                        .foregroundColor(.gray)
                                }
                                .padding(.bottom, 10)
                            }
                            .frame(maxWidth: .infinity)
                            .background(Color.white)
                            .cornerRadius(15)
                            .shadow(color: Color.black.opacity(0.05), radius: 5, x: 0, y: 2)
                            
                            // Блок мотиваторів (якщо вони є)
                            if !motivators.isEmpty {
                                VStack(alignment: .leading, spacing: 10) {
                                    Text("Ваші мотиватори")
                                        .font(.headline)
                                        .padding(.horizontal, 5)
                                    
                                    ForEach(motivators) { motivator in
                                        HStack {
                                            Image(systemName: "star.circle.fill")
                                                .foregroundColor(.yellow)
                                                .font(.title2)
                                            Text("Мотиватор #\(motivator.id)")
                                                .font(.body)
                                            Spacer()
                                        }
                                        .padding()
                                        .background(Color.white)
                                        .cornerRadius(10)
                                    }
                                }
                            }
                            
                            Spacer(minLength: 20)
                            
                            // Кнопка виходу (Logout)
                            Button(action: { logout() }) {
                                HStack {
                                    Image(systemName: "arrow.right.square.fill")
                                    Text("Вийти з акаунта")
                                }
                                .fontWeight(.bold)
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(Color.red.opacity(0.1))
                                .foregroundColor(.red)
                                .cornerRadius(12)
                            }
                        }
                        .padding()
                    }
                    // Додаємо можливість оновити свайпом вниз
                    .refreshable {
                        await loadData()
                    }
                }
            }
            .navigationTitle("Мій Профіль")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                Task { await loadData() }
            }
        }
    }
    
    // MARK: - Логіка
    
    private func loadData() async {
        guard !savedCookie.isEmpty else { return }
        isLoading = true
        
        do {
            // async let дозволяє запустити два запити до сервера одночасно
            async let fetchedProfile = NetworkManager.shared.getProfile(cookie: savedCookie)
            async let fetchedMotivators = NetworkManager.shared.getMotivators(cookie: savedCookie)
            
            let p = try await fetchedProfile
            let m = (try? await fetchedMotivators) ?? [] // Якщо мотиваторів немає - не страшно
            
            DispatchQueue.main.async {
                self.profile = p
                self.motivators = m
                self.isLoading = false
            }
        } catch {
            DispatchQueue.main.async { self.isLoading = false }
            print("Помилка завантаження профілю: \(error)")
        }
    }
    
    private func logout() {
        Task {
            // Як і у вашому Android коді: якщо ми онлайн, намагаємось змінити статус перед виходом
            if profile?.isOnline == true {
                try? await NetworkManager.shared.toggleStatus(cookie: savedCookie)
            }
            
            // Очищаємо дані (це автоматично поверне нас на LoginView через CourierAppApp)
            DispatchQueue.main.async {
                self.savedCookie = ""
                NetworkManager.shared.disconnectWebSocket()
            }
        }
    }
}
