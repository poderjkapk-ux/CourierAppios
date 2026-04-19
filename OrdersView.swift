import SwiftUI

struct OrdersView: View {
    @AppStorage("cookie") var savedCookie: String = ""
    
    // Стан екрана
    @State private var orders: [OpenOrder] = []
    @State private var announcements: [Announcement] = []
    @State private var isLoading = false
    @State private var isOnline = false
    
    // Стан для персональної пропозиції (Direct Offer)
    @State private var directOffer: OpenOrder? = nil
    @State private var showDirectOffer = false
    
    // Менеджер геолокації для отримання координат
    @StateObject private var locationManager = LocationManager()
    
    // Підписка на події WebSocket
    let wsPublisher = NetworkManager.shared.wsEventPublisher
    
    var body: some View {
        NavigationView {
            ZStack {
                Color(.systemGroupedBackground).edgesIgnoringSafeArea(.all)
                
                VStack(spacing: 0) {
                    // Блок статусу кур'єра
                    statusHeader
                    
                    if !announcements.isEmpty {
                        announcementsList
                    }
                    
                    if isLoading && orders.isEmpty {
                        Spacer()
                        ProgressView("Оновлення списку...")
                        Spacer()
                    } else if orders.isEmpty {
                        emptyState
                    } else {
                        ordersList
                    }
                }
                
                // Спливаюче вікно персонального замовлення (Direct Offer)
                if showDirectOffer, let offer = directOffer {
                    DirectOfferOverlay(offer: offer, onAccept: {
                        acceptOrder(jobId: offer.id)
                        showDirectOffer = false
                    }, onDecline: {
                        declineOffer(jobId: offer.id)
                        showDirectOffer = false
                    })
                }
            }
            .navigationTitle("Доступні замовлення")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                initialLoad()
            }
            .onReceive(wsPublisher) { event in
                handleWSEvent(event)
            }
        }
    }
    
    // MARK: - UI Компоненти
    
    private var statusHeader: some View {
        VStack {
            Toggle(isOn: $isOnline) {
                HStack {
                    Circle()
                        .fill(isOnline ? .green : .gray)
                        .frame(width: 10, height: 10)
                    Text(isOnline ? "Ви на лінії" : "Ви офлайн")
                        .font(.headline)
                }
            }
            .padding()
            .background(Color.white)
            .cornerRadius(12)
            .shadow(color: .black.opacity(0.05), radius: 5, x: 0, y: 2)
            .onChange(of: isOnline) { _ in
                toggleWorkStatus()
            }
        }
        .padding()
    }
    
    private var announcementsList: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack {
                ForEach(announcements) { ann in
                    HStack {
                        Text(String(describing: ann.id)) // Текст оголошення
                            .font(.footnote)
                        Button(action: { dismissAnnouncement(ann.id) }) {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.gray)
                        }
                    }
                    .padding(8)
                    .background(Color.yellow.opacity(0.2))
                    .cornerRadius(8)
                }
            }
            .padding(.horizontal)
        }
        .padding(.bottom, 10)
    }
    
    private var ordersList: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                ForEach(orders) { order in
                    OrderCardView(order: order) {
                        acceptOrder(jobId: order.id)
                    }
                }
            }
            .padding()
        }
        .refreshable {
            await fetchData(silent: true)
        }
    }
    
    private var emptyState: some View {
        VStack(spacing: 15) {
            Spacer()
            Image(systemName: "box.truck")
                .font(.system(size: 60))
                .foregroundColor(.gray.opacity(0.5))
            Text("Зараз немає замовлень поблизу")
                .font(.headline)
                .foregroundColor(.gray)
            Button("Оновити") {
                Task { await fetchData() }
            }
            .buttonStyle(.bordered)
            Spacer()
        }
    }
    
    // MARK: - Логіка та запити
    
    private func initialLoad() {
        Task {
            await fetchProfileStatus()
            await fetchData()
        }
    }
    
    private func fetchData(silent: Bool = false) async {
        guard !savedCookie.isEmpty else { return }
        if !silent { DispatchQueue.main.async { self.isLoading = true } }
        
        do {
            // Використовуємо реальні координати, якщо вони є, або Одесу за замовчуванням
            let lat = locationManager.userLocation?.coordinate.latitude ?? 46.4825
            let lon = locationManager.userLocation?.coordinate.longitude ?? 30.7233
            
            let fetchedOrders = try await NetworkManager.shared.getOpenOrders(cookie: savedCookie, lat: lat, lon: lon)
            let fetchedAnnouncements = try await NetworkManager.shared.getAnnouncements(cookie: savedCookie)
            
            DispatchQueue.main.async {
                self.orders = fetchedOrders
                self.announcements = fetchedAnnouncements
                self.isLoading = false
            }
        } catch {
            DispatchQueue.main.async { self.isLoading = false }
            print("Помилка завантаження: \(error)")
        }
    }
    
    private func fetchProfileStatus() async {
        do {
            let profile = try await NetworkManager.shared.getProfile(cookie: savedCookie)
            DispatchQueue.main.async { self.isOnline = profile.isOnline }
        } catch {
            print("Помилка статусу: \(error)")
        }
    }
    
    private func toggleWorkStatus() {
        Task {
            do {
                let res = try await NetworkManager.shared.toggleStatus(cookie: savedCookie)
                DispatchQueue.main.async { self.isOnline = res.isOnline }
            } catch {
                DispatchQueue.main.async { self.isOnline.toggle() }
            }
        }
    }
    
    private func acceptOrder(jobId: Int) {
        Task {
            do {
                let success = try await NetworkManager.shared.acceptOrder(cookie: savedCookie, jobId: jobId)
                if success {
                    await fetchData(silent: true)
                    // Тут можна додати автоматичний перехід на ActiveOrderView
                }
            } catch {
                print("Помилка прийняття: \(error)")
            }
        }
    }
    
    private func declineOffer(jobId: Int) {
        Task {
            try? await NetworkManager.shared.declineDirectOrder(cookie: savedCookie, jobId: jobId)
        }
    }
    
    private func dismissAnnouncement(_ id: Int) {
        announcements.removeAll { $0.id == id }
        Task { try? await NetworkManager.shared.dismissAnnouncement(cookie: savedCookie, annId: id) }
    }
    
    private func handleWSEvent(_ event: WSEvent) {
        switch event {
        case .newOrder, .jobUpdate, .jobReady:
            Task { await fetchData(silent: true) }
        case .authError:
            savedCookie = "" // Логаут
        case .directOffer(let jsonString):
            // Парсимо персональне замовлення
            if let data = jsonString.data(using: .utf8),
               let order = try? JSONDecoder().decode(OpenOrder.self, from: data) {
                self.directOffer = order
                self.showDirectOffer = true
            }
        }
    }
}

// MARK: - Допоміжні View

struct DirectOfferOverlay: View {
    let offer: OpenOrder
    var onAccept: () -> Void
    var onDecline: () -> Void
    
    var body: some View {
        Color.black.opacity(0.4).edgesIgnoringSafeArea(.all)
        VStack(spacing: 20) {
            Text("Персональна пропозиція!")
                .font(.title2).bold()
            
            Text("Замовлення #\(offer.id)")
                .font(.headline)
            
            HStack(spacing: 20) {
                Button("Відхилити") { onDecline() }
                    .foregroundColor(.red)
                
                Button("Прийняти") { onAccept() }
                    .padding()
                    .background(Color.green)
                    .foregroundColor(.white)
                    .cornerRadius(10)
            }
        }
        .padding(30)
        .background(Color.white)
        .cornerRadius(20)
        .padding(40)
    }
}

// Попередній перегляд
struct OrdersView_Previews: PreviewProvider {
    static var previews: some View {
        OrdersView()
    }
}
