import SwiftUI

struct ActiveOrderView: View {
    @AppStorage("cookie") var savedCookie: String = ""
    
    // Стан поточного замовлення
    @State private var activeJob: ActiveJobDetail?
    @State private var isLoading = true
    
    // Слухаємо оновлення через WebSocket (наприклад, якщо заклад натиснув "Готово")
    let wsPublisher = NetworkManager.shared.wsEventPublisher
    
    // Змінна для того, щоб можна було закрити цей екран програмно
    @Environment(\.presentationMode) var presentationMode
    
    var body: some View {
        VStack {
            if isLoading {
                ProgressView("Завантаження активного замовлення...")
            } else if let job = activeJob {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        
                        // Шапка замовлення
                        HStack {
                            Text("Замовлення #\(job.id)")
                                .font(.largeTitle)
                                .fontWeight(.bold)
                            Spacer()
                            Image(systemName: "clock.fill")
                                .foregroundColor(.orange)
                        }
                        
                        Divider()
                        
                        // TODO: Тут пізніше додамо карту або адресу клієнта і закладу
                        VStack(alignment: .leading, spacing: 10) {
                            Text("📍 Адреса закладу: вул. Дерибасівська, 1")
                                .font(.headline)
                            Text("🏠 Адреса клієнта: вул. Преображенська, 15")
                                .font(.headline)
                        }
                        .padding(.vertical, 10)
                        
                        Divider()
                        
                        // Кнопки дій (як у вашому Android додатку: arrivedAtPickup, updateJobStatus)
                        VStack(spacing: 15) {
                            Button(action: { markArrived(jobId: job.id) }) {
                                ActionButtonView(title: "Я в закладі", color: .blue, icon: "building.2.fill")
                            }
                            
                            Button(action: { updateStatus(jobId: job.id, status: "picked_up") }) {
                                ActionButtonView(title: "Забрав замовлення", color: .purple, icon: "bag.fill")
                            }
                            
                            Button(action: { updateStatus(jobId: job.id, status: "delivered") }) {
                                ActionButtonView(title: "Доставив клієнту", color: .green, icon: "checkmark.circle.fill")
                            }
                        }
                        .padding(.top, 10)
                    }
                    .padding()
                }
            } else {
                VStack(spacing: 15) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 60))
                        .foregroundColor(.green)
                    Text("Всі замовлення доставлені!")
                        .font(.title2)
                    Button("Повернутися до списку") {
                        presentationMode.wrappedValue.dismiss()
                    }
                    .padding()
                }
            }
        }
        .navigationTitle("Поточне замовлення")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            Task { await fetchActiveJob() }
        }
        .onReceive(wsPublisher) { event in
            // Якщо прийшло оновлення статусу по WebSocket – перезавантажуємо дані
            switch event {
            case .jobUpdate, .jobReady:
                Task { await fetchActiveJob() }
            default:
                break
            }
        }
    }
    
    // MARK: - Мережеві запити
    
    private func fetchActiveJob() async {
        guard !savedCookie.isEmpty else { return }
        isLoading = true
        
        do {
            // 1. Отримуємо список активних ID (як в Android)
            let response = try await NetworkManager.shared.getActiveJobs(cookie: savedCookie)
            
            if response.active, let firstJobId = response.jobs.first?.id {
                // 2. Отримуємо деталі конкретного замовлення
                let detailResponse = try await NetworkManager.shared.getActiveJob(cookie: savedCookie, jobId: firstJobId)
                
                DispatchQueue.main.async {
                    self.activeJob = detailResponse.job
                    self.isLoading = false
                }
            } else {
                DispatchQueue.main.async {
                    self.activeJob = nil
                    self.isLoading = false
                }
            }
        } catch {
            DispatchQueue.main.async { isLoading = false }
            print("Помилка завантаження активного замовлення: \(error)")
        }
    }
    
    private func markArrived(jobId: Int) {
        Task {
            do {
                try await NetworkManager.shared.arrivedAtPickup(cookie: savedCookie, jobId: jobId)
                await fetchActiveJob() // Оновлюємо UI після дії
            } catch {
                print("Помилка відправки статусу 'Прибув': \(error)")
            }
        }
    }
    
    private func updateStatus(jobId: Int, status: String) {
        Task {
            do {
                try await NetworkManager.shared.updateJobStatus(cookie: savedCookie, jobId: jobId, status: status)
                await fetchActiveJob() // Оновлюємо UI після дії
            } catch {
                print("Помилка оновлення статусу на \(status): \(error)")
            }
        }
    }
}

// Допоміжний візуальний компонент для гарних кнопок
struct ActionButtonView: View {
    let title: String
    let color: Color
    let icon: String
    
    var body: some View {
        HStack {
            Image(systemName: icon)
            Text(title)
        }
        .font(.headline)
        .frame(maxWidth: .infinity)
        .padding()
        .background(color)
        .foregroundColor(.white)
        .cornerRadius(12)
        .shadow(color: color.opacity(0.3), radius: 5, x: 0, y: 3)
    }
}
