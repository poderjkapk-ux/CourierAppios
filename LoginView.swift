import SwiftUI

struct LoginView: View {
    // Стан (State) для полів введення (як remember { mutableStateOf("") } в Compose)
    @State private var phone = ""
    @State private var password = ""
    @State private var isLoading = false
    @State private var errorMessage: String? = nil
    
    // Глобальне сховище для кукі (аналог SharedPreferences)
    @AppStorage("cookie") var savedCookie: String = ""
    
    var body: some View {
        // NavigationView дозволяє переходити на інші екрани (як NavHost)
        NavigationView {
            VStack(spacing: 20) {
                Spacer()
                
                Text("Вхід для кур'єрів")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                
                // Відображення помилки, якщо вона є
                if let errorMessage = errorMessage {
                    Text(errorMessage)
                        .foregroundColor(.red)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }
                
                VStack(spacing: 15) {
                    TextField("Номер телефону", text: $phone)
                        .keyboardType(.phonePad) // Відкриває цифрову клавіатуру
                        .padding()
                        .background(Color(.systemGray6))
                        .cornerRadius(10)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                    
                    SecureField("Пароль", text: $password)
                        .padding()
                        .background(Color(.systemGray6))
                        .cornerRadius(10)
                }
                .padding(.horizontal)
                
                // Кнопка входу
                Button(action: {
                    performLogin()
                }) {
                    if isLoading {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .white))
                            .frame(maxWidth: .infinity)
                    } else {
                        Text("Увійти")
                            .fontWeight(.semibold)
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding()
                .background(Color.blue)
                .foregroundColor(.white)
                .cornerRadius(10)
                .padding(.horizontal)
                .disabled(isLoading || phone.isEmpty || password.isEmpty) // Вимикаємо кнопку, якщо поля порожні
                
                Spacer()
                
                // Перехід на екран реєстрації (його ми створимо пізніше)
                NavigationLink(destination: Text("Екран реєстрації в розробці")) {
                    Text("Ще немає акаунта? Зареєструватися")
                        .foregroundColor(.blue)
                }
                .padding(.bottom)
            }
            .navigationBarHidden(true)
        }
    }
    
    // Функція авторизації
    private func performLogin() {
        isLoading = true
        errorMessage = nil
        
        Task {
            do {
                // Викликаємо функцію логіна з NetworkManager
                if let token = try await NetworkManager.shared.login(phone: phone, password: password) {
                    // Зберігаємо токен. Оскільки це @AppStorage, зміна цього значення
                    // автоматично перекине нас на екран замовлень (через CourierAppApp)
                    DispatchQueue.main.async {
                        self.savedCookie = token
                        self.isLoading = false
                    }
                } else {
                    DispatchQueue.main.async {
                        self.errorMessage = "Невірний телефон або пароль"
                        self.isLoading = false
                    }
                }
            } catch {
                DispatchQueue.main.async {
                    self.errorMessage = "Помилка мережі: \(error.localizedDescription)"
                    self.isLoading = false
                }
            }
        }
    }
}

// Попередній перегляд (Preview) - дозволяє бачити UI прямо в Xcode без запуску симулятора
struct LoginView_Previews: PreviewProvider {
    static var previews: some View {
        LoginView()
    }
}
