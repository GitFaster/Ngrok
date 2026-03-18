import SwiftUI
import Speech
import AVFoundation
import Combine

// MARK: - Models
struct Message: Identifiable, Codable, Equatable {
    let id: UUID = UUID()
    var text: String
    let isUser: Bool
    let timestamp: Date = Date()
    var reactions: [String] = []
    var isImagePlaceholder: Bool = false
    var imageUrl: String? = nil
}

struct IdentifiedURL: Identifiable, Equatable {
    let id = UUID()
    let url: String
}

struct SplashView: View {
    let themeMode: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appear = false

    var body: some View {
        ZStack {
            // Calm, minimal background that adapts to theme
            (themeMode == "light" ? Color(.systemBackground) : Color(.black))
                .ignoresSafeArea()

            VStack(spacing: 12) {
                ZStack {
                    // Soft halo behind the icon (no heavy animation)
                    Circle()
                        .fill(LinearGradient(colors: [.cyan.opacity(0.7), .green.opacity(0.7)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 96, height: 96)
                        .blur(radius: 16)
                        .opacity(themeMode == "light" ? 0.35 : 0.45)

                    Image(systemName: "brain.head.profile")
                        .font(.system(size: 42, weight: .bold))
                        .foregroundStyle(themeMode == "light" ? Color.primary : Color.white)
                }
                .scaleEffect(appear ? 1.0 : 0.92)
                .opacity(appear ? 1.0 : 0.0)

                Text("NodeAI")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(themeMode == "light" ? Color.primary : Color.white)
                    .opacity(appear ? 1.0 : 0.0)

                Text("Your intelligent AI assistant")
                    .font(.footnote)
                    .foregroundStyle((themeMode == "light" ? Color.secondary : Color.white.opacity(0.7)))
                    .opacity(appear ? 0.9 : 0.0)
            }
            .padding()
        }
        .ignoresSafeArea(.keyboard) // prevent keyboard on splash
        .onAppear {
            // Subtle entrance; respect Reduce Motion
            if reduceMotion {
                appear = true
            } else {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.9)) {
                    appear = true
                }
            }
            // Ensure keyboard is dismissed while splash is visible
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        }
    }
}

// MARK: - Helpersx
struct VisualEffectView: UIViewRepresentable {
    let effect: UIVisualEffect?
    func makeUIView(context: Context) -> UIVisualEffectView { UIVisualEffectView() }
    func updateUIView(_ uiView: UIVisualEffectView, context: Context) { uiView.effect = effect }
}

// MARK: - Image Generation Manager (Queue, Retry, Cache)
actor ImageGenerationManager {
    static let shared = ImageGenerationManager()

    private var queue: [String] = []
    private var isProcessing = false
    private let session = URLSession(configuration: .default)

    // Simple disk cache
    private func cacheDirectory() -> URL {
        let urls = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)
        return urls[0].appendingPathComponent("NodeAIImages", isDirectory: true)
    }

    private func cachedFile(for prompt: String) -> URL {
        let name = prompt.replacingOccurrences(of: " ", with: "_")
        return cacheDirectory().appendingPathComponent("\(name).txt")
    }

    func cachedImageURL(for prompt: String) -> String? {
        let file = cachedFile(for: prompt)
        if let data = try? Data(contentsOf: file),
           let str = String(data: data, encoding: .utf8) {
            return str
        }
        return nil
    }

    func enqueue(prompt: String) async -> String? {
        queue.append(prompt)

        if isProcessing { return nil }
        isProcessing = true

        while !queue.isEmpty {
            let next = queue.removeFirst()

            if let cached = cachedImageURL(for: next) {
                isProcessing = false
                return cached
            }

            if let result = await generate(prompt: next) {
                let file = cachedFile(for: next)
                try? FileManager.default.createDirectory(at: cacheDirectory(), withIntermediateDirectories: true)
                try? result.data(using: .utf8)?.write(to: file)
                isProcessing = false
                return result
            }
        }

        isProcessing = false
        return nil
    }

    private func generate(prompt: String) async -> String? {
        let encoded = prompt.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        guard let url = URL(string: "http://104.207.67.56:3004/quickgen?prompt=\(encoded)") else { return nil }

        var req = URLRequest(url: url)
        req.timeoutInterval = 30

        for _ in 0..<3 { // retry up to 3 times
            do {
                let (data, _) = try await session.data(for: req)

                if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let images = json["images"] as? [String],
                   let first = images.first {
                    return first
                }
            } catch {
                try? await Task.sleep(nanoseconds: 700_000_000)
            }
        }

        return nil
    }
}

// MARK: - Animated Components
struct AnimatedTypingBubble: View {
    @State private var scales: [CGFloat] = [1, 1, 1]
    
    var body: some View {
        HStack(spacing: 8) {
            AvatarAI()
            HStack(spacing: 6) {
                ForEach(0..<3) { i in
                    Circle()
                        .fill(.gray.opacity(0.7))
                        .frame(width: 7, height: 7)
                        .scaleEffect(scales[i])
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20))
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 0.5).repeatForever(autoreverses: true).delay(0))   { scales[0] = 1.35 }
            withAnimation(.easeInOut(duration: 0.5).repeatForever(autoreverses: true).delay(0.15)) { scales[1] = 1.35 }
            withAnimation(.easeInOut(duration: 0.5).repeatForever(autoreverses: true).delay(0.3))  { scales[2] = 1.35 }
        }
    }
}

struct AvatarAI: View {
    @State private var breathe = false
    
    var body: some View {
        ZStack {
            Circle()
                .fill(LinearGradient(colors: [.green.opacity(0.9), .cyan.opacity(0.9)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 38, height: 38)
                .scaleEffect(breathe ? 1.12 : 1.0)
                .blur(radius: breathe ? 3 : 0)
                .animation(.easeInOut(duration: 4).repeatForever(autoreverses: true), value: breathe)
            
            Image(systemName: "brain.head.profile")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(.white)
        }
        .shadow(color: .green.opacity(0.35), radius: breathe ? 10 : 4)
        .onAppear { breathe = true }
    }
}

// MARK: - Main View
struct ContentView: View {
    @AppStorage("chatMessages") private var savedMessagesData: Data = Data()
    @AppStorage("speakResponses") private var speakResponses: Bool = true
    @AppStorage("themeMode") private var themeMode: String = "dark"
    @AppStorage("imageGenTimestamps") private var imageGenTimestampsData: Data = Data()
    @AppStorage("imageTutorialShown") private var imageTutorialShown: Bool = false
    @AppStorage("imageTokenCount") private var imageTokenCount: Double = 5
    @AppStorage("imageLastRefill") private var imageLastRefill: Double = 0 // timeIntervalSince1970

    @AppStorage("autoTheme") private var autoTheme: Bool = false
    @AppStorage("voiceRate") private var voiceRate: Double = 0.46
    @AppStorage("voicePitch") private var voicePitch: Double = 1.04
    @AppStorage("voiceLanguage") private var voiceLanguage: String = "en-US"
    @AppStorage("cooldownEnabled") private var cooldownEnabled: Bool = true
    @AppStorage("cooldownSeconds") private var cooldownSeconds: Int = 10

    @AppStorage("useCustomAPIs") private var useCustomAPIs: Bool = false
    @AppStorage("chatURLOverride") private var chatURLOverride: String = ""
    @AppStorage("imageURLOverride") private var imageURLOverride: String = ""
    @AppStorage("autoWebSearch") private var autoWebSearch: Bool = true

    @State private var messages: [Message] = []
    @State private var userInput: String = ""
    @State private var searchQuery: String = ""
    @State private var savedImages: [String] = []
    @State private var isTyping = false
    @FocusState private var inputFocused: Bool
    @State private var keyboardAutoHideTask: DispatchWorkItem?
    @State private var keyboardHeight: CGFloat = 0
    @StateObject private var speech = ChatSpeechRecognizer()
    @State private var isRecording = false
    @State private var showSettings = false
    @State private var isSpeaking = false
    @State private var ttsDelegate: TTSDelegateProxy?
    @State private var serverOnline = false
    @State private var lastMessageSentAt: Date? = nil
    @State private var showSplash: Bool = true
    @State private var isGeneratingImage: Bool = false
    @State private var selectedImageURL: IdentifiedURL? = nil
    @State private var showScrollToBottom: Bool = false
    @State private var hasSettledLayout: Bool = false
    @State private var suppressAutoScroll: Bool = false

    @State private var lastUserPrompt: String = ""

    private let tts = AVSpeechSynthesizer()
    
    // Constants for Groq API integration
    private static let GROQ_MODEL = "llama-3.1-8b-instant"
    private static let GROQ_URL = "https://api.groq.com/openai/v1/chat/completions"
    
    // MARK: - API
    private enum API {
        static let chatURL = URL(string: GROQ_URL)! // Groq OpenAI-compatible endpoint
        static let quickgenBase = "http://104.207.67.56:3004/quickgen"
        static func quickgenURL(prompt: String) -> URL? {
            let encoded = prompt.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
            return URL(string: "\(quickgenBase)?prompt=\(encoded)")
        }
        static var GROQ_URL: String { ContentView.GROQ_URL }
    }
    
    private var quickPromptsBar: some View {
        let prompts = [
            "What can you do?",
            "Summarize this text",
            "Generate image of a dragon",
            "Translate: Hello, how are you? -> Spanish",
            "Write a friendly message",
            "Explain a concept simply"
        ]
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(prompts, id: \.self) { prompt in
                    Button {
                        let trimmedCurrent = userInput.trimmingCharacters(in: .whitespacesAndNewlines)
                        if trimmedCurrent.isEmpty {
                            userInput = prompt
                        } else {
                            userInput += (userInput.hasSuffix(" ") ? "" : " ") + prompt
                        }
                        inputFocused = true
                        DispatchQueue.main.async {
                            let trimmed = userInput.trimmingCharacters(in: .whitespacesAndNewlines)
                            if trimmed == prompt { sendMessage() }
                        }
                    } label: {
                        Text(prompt)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.95))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 16)
                                    .fill(Color.white.opacity(0.08))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 16)
                                    .stroke(Color.cyan.opacity(0.35), lineWidth: 1)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 6)
            .padding(.bottom, 4)
        }
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                backgroundView
                VStack(spacing: 0) {
                    chatArea
                    if userInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        quickPromptsBar
                    }
                }
                .safeAreaInset(edge: .bottom) {
                    inputArea
                }
                if showSplash {
                    SplashView(themeMode: themeMode)
                        .transition(.opacity)
                        .zIndex(1)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    HStack(spacing: 8) {
                        ZStack {
                            Circle()
                                .fill(LinearGradient(colors: [.green, .cyan], startPoint: .topLeading, endPoint: .bottomTrailing))
                                .frame(width: 24, height: 24)
                            Image(systemName: "brain.head.profile")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(.white)
                        }
                        VStack(alignment: .leading, spacing: 0) {
                            Text("NodeAI")
                             .font(.headline)
                            HStack(spacing: 6) {
                                Text("AI assistant")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                Circle()
                                    .fill(serverOnline ? Color.green : Color.red)
                                    .frame(width: 6, height: 6)
                            }
                        }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape.fill")
                    }
                }
            }
            .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .preferredColorScheme(autoTheme ? nil : (themeMode == "light" ? .light : .dark))
        .sheet(isPresented: $showSettings) { settingsSheet }
        .onAppear {
            if showSplash { dismissKeyboard() }
            loadMessages()

            if messages.isEmpty {
                messages.append(Message(text: "Hey Gary… I'm right here with you. Early again? 💙", isUser: false))
            }

            // show one‑time tutorial for image generation
            if !imageTutorialShown {
                messages.append(
                    Message(
                        text: "Tip: You can generate images by typing something like \"generate image of a dragon\" or \"generate image of Oliver BC at sunset\".\n\nYou can create up to **5 images per hour**.",
                        isUser: false
                    )
                )
                imageTutorialShown = true
                saveMessages()
            }

            inputFocused = true
            checkServerConnection()
            
            // Migrate old image gen stamps to token bucket on first launch
            if imageLastRefill == 0 {
                let recent = loadImageGenStamps().filter { $0 > Date().addingTimeInterval(-3600) }
                let used = Double(recent.count)
                imageTokenCount = max(0, 5.0 - used)
                imageLastRefill = Date().timeIntervalSince1970
            }
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                withAnimation(.easeOut(duration: 0.35)) {
                    showSplash = false
                }
                // Allow layout to settle before enabling auto-scroll
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    hasSettledLayout = true
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { notif in
            if let frame = notif.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect {
                withAnimation(.easeOut(duration: 0.25)) {
                    keyboardHeight = frame.height - 10
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            withAnimation(.easeOut(duration: 0.25)) {
                keyboardHeight = 0
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("RegenerateResponse"))) { notif in
            if let text = notif.object as? String {
                userInput = text
                sendMessage()
            }
        }
        // 1) Edited onReceive for TriggerWebSearch per instructions
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("OpenImage"))) { notif in
            if let url = notif.object as? String {
                selectedImageURL = IdentifiedURL(url: url)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: Notification.Name("TriggerWebSearch"))) { _ in
            Task {
                if lastUserPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    await MainActor.run {
                        messages.append(Message(text: "No results were found, or there was a network issue.", isUser: false))
                        saveMessages()
                    }
                    return
                }
                if let results = await fetchDuckDuckGoResults(for: lastUserPrompt) {
                    await MainActor.run {
                        let content = results
                        messages.append(Message(text: content, isUser: false))
                        saveMessages()
                    }
                } else {
                    await MainActor.run {
                        messages.append(Message(text: "No results were found, or there was a network issue.", isUser: false))
                        saveMessages()
                    }
                }
            }
        }
        .onChange(of: showSplash) { visible in
            if visible {
                dismissKeyboard()
            }
        }
        .sheet(item: $selectedImageURL) { item in
            ZStack {
                Color.black.ignoresSafeArea()
                AsyncImage(url: URL(string: item.url)) { image in
                    image.resizable().scaledToFit()
                } placeholder: {
                    ProgressView()
                }
            }
        }
    }
    
    private var backgroundView: some View {
        Color(red: 0.05, green: 0.15, blue: 0.35)
            .ignoresSafeArea()
    }
    
    private var chatArea: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 22) {
                    if messages.isEmpty {
                        VStack(spacing: 16) {
                            Text("Try asking something…")
                                .font(.headline)
                                .foregroundStyle(.secondary)

                            Button("Explain a concept simply") {
                                userInput = "Explain a concept simply"
                                DispatchQueue.main.async { sendMessage() }
                            }

                            Button("Generate an image of a dragon") {
                                userInput = "generate image of a dragon"
                                DispatchQueue.main.async { sendMessage() }
                            }

                            Button("Help brainstorm an idea") {
                                userInput = "Help brainstorm an idea"
                                DispatchQueue.main.async { sendMessage() }
                            }
                        }
                        .padding(.top, 80)
                    }
                    ForEach(messages) { msg in
                        MessageBubble(message: msg) { reaction in
                            if let idx = messages.firstIndex(where: { $0.id == msg.id }) {
                                messages[idx].reactions.append(reaction)
                                saveMessages()
                            }
                        }
                        .id(msg.id)
                    }
                    
                    if isTyping {
                        AnimatedTypingBubble()
                            .padding(.leading, 16)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 24)
                .onChange(of: messages.count) { _ in
                    guard hasSettledLayout, !suppressAutoScroll else { return }
                    if let last = messages.last {
                        withAnimation(.easeOut(duration: 0.35)) {
                            proxy.scrollTo(last.id, anchor: .bottom)
                        }
                        showScrollToBottom = false
                    }
                }
                .onAppear {
                    DispatchQueue.main.async {
                        if let last = messages.last {
                            proxy.scrollTo(last.id, anchor: .bottom)
                        }
                    }
                }
            }
            .gesture(
                DragGesture().onChanged { value in
                    inputFocused = false
                    if value.translation.height < -20 {
                        showScrollToBottom = true
                    }
                }
            )
            .scrollIndicators(.hidden)
            // Removed .defaultScrollAnchor(.top)
            .overlay(alignment: .bottomTrailing) {
                if showScrollToBottom {
                    Button {
                        if let last = messages.last {
                            withAnimation(.easeOut(duration: 0.35)) {
                                proxy.scrollTo(last.id, anchor: .bottom)
                            }
                        }
                        showScrollToBottom = false
                    } label: {
                        Image(systemName: "arrow.down.circle.fill")
                            .font(.system(size: 28))
                            .foregroundStyle(.white)
                            .padding(10)
                            .background(.ultraThinMaterial)
                            .clipShape(Circle())
                            .shadow(radius: 6)
                    }
                    .padding(.trailing, 12)
                    .padding(.bottom, 12)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
    
    private var inputArea: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(.ultraThinMaterial)
                .frame(height: 0.5)
                .opacity(0.6)

            HStack(spacing: 10) {
                Button {
                    guard !isGeneratingImage else { return }
                    let base = "generate image of "
                    if userInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        userInput = base
                        inputFocused = true
                    } else if userInput.lowercased().hasPrefix("generate image") {
                        sendMessage()
                    } else {
                        userInput = base + userInput
                        sendMessage()
                    }
                } label: {
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.system(size: 18))
                        .foregroundStyle(.secondary)
                        .frame(width: 34, height: 34)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Generate Image")
                .disabled(isGeneratingImage || isTyping)

                Button {
                    isRecording.toggle()
                    if isRecording {
                        try? speech.start()
                    } else {
                        speech.stop()
                        let spoken = speech.transcript.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !spoken.isEmpty {
                            userInput = (userInput.isEmpty ? "" : userInput + " ") + spoken
                            sendMessage()
                        }
                    }
                } label: {
                    Image(systemName: isRecording ? "mic.fill" : "mic")
                        .font(.system(size: 18))
                        .foregroundStyle(isRecording ? .red : .secondary)
                        .frame(width: 34, height: 34)
                }
                
                if isTyping || isSpeaking {
                    Button {
                        stopAllActivity()
                    } label: {
                        Image(systemName: "stop.circle.fill")
                            .font(.system(size: 22))
                            .foregroundStyle(.red)
                            .frame(width: 34, height: 34)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Stop")
                }

                TextField("Message…", text: $userInput, axis: .vertical)
                    .font(.system(size: 16))
                    .lineLimit(1...4)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 24)
                            .fill(Color.white.opacity(0.08))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 24)
                            .stroke(
                                LinearGradient(
                                    colors: [Color.cyan, Color.green],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                ),
                                lineWidth: userInput.isEmpty ? 1 : 2
                            )
                            .shadow(color: userInput.isEmpty ? .clear : .cyan.opacity(0.6), radius: 8)
                    )
                    .focused($inputFocused)
                    .frame(maxWidth: .infinity)
                    .onSubmit {
                        cancelKeyboardAutoHide()
                        let trimmed = userInput.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty, !isTyping else { return }
                        if cooldownEnabled, let last = lastMessageSentAt, Date().timeIntervalSince(last) < Double(cooldownSeconds) { return }
                        sendMessage()
                    }
                    .onChange(of: userInput) { _ in
                        scheduleKeyboardAutoHide()
                    }
                    .onChange(of: inputFocused) { focused in
                        if focused {
                            scheduleKeyboardAutoHide()
                        } else {
                            cancelKeyboardAutoHide()
                        }
                    }

                Button(action: {
                    let trimmed = userInput.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty, !isTyping else { return }
                    if cooldownEnabled, let last = lastMessageSentAt, Date().timeIntervalSince(last) < Double(cooldownSeconds) { return }
                    sendMessage()
                }) {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 26))
                        .foregroundStyle(userInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? .gray : .green)
                        .scaleEffect(userInput.isEmpty ? 1.0 : 1.2)
                        .animation(.spring(response: 0.25), value: userInput)
                }
                .disabled(
                    userInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                    isTyping ||
                    (cooldownEnabled && lastMessageSentAt != nil && Date().timeIntervalSince(lastMessageSentAt!) < Double(cooldownSeconds))
                )
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            // Floating AI command menu when user types "/"
            if userInput.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("/") {
                VStack(spacing: 6) {

                    Button {
                        userInput = "/summarize "
                        inputFocused = true
                    } label: {
                        HStack {
                            Image(systemName: "text.alignleft")
                            Text("Summarize text")
                            Spacer()
                            Text("/summarize")
                                .foregroundStyle(.secondary)
                        }
                        .font(.caption)
                        .padding(8)
                    }

                    Button {
                        userInput = "/translate "
                        inputFocused = true
                    } label: {
                        HStack {
                            Image(systemName: "globe")
                            Text("Translate language")
                            Spacer()
                            Text("/translate")
                                .foregroundStyle(.secondary)
                        }
                        .font(.caption)
                        .padding(8)
                    }

                    Button {
                        userInput = "/explain "
                        inputFocused = true
                    } label: {
                        HStack {
                            Image(systemName: "lightbulb")
                            Text("Explain concept")
                            Spacer()
                            Text("/explain")
                                .foregroundStyle(.secondary)
                        }
                        .font(.caption)
                        .padding(8)
                    }

                    Button {
                        userInput = "generate image of "
                        inputFocused = true
                    } label: {
                        HStack {
                            Image(systemName: "photo")
                            Text("Generate image")
                            Spacer()
                            Text("/image")
                                .foregroundStyle(.secondary)
                        }
                        .font(.caption)
                        .padding(8)
                    }

                }
                .background(
                    RoundedRectangle(cornerRadius: 14)
                        .fill(Color.black.opacity(0.35))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(Color.cyan.opacity(0.35), lineWidth: 1)
                )
                .padding(.horizontal, 12)
                .padding(.bottom, 4)
            }

            HStack {
                let recent = loadImageGenStamps().filter { $0 > Date().addingTimeInterval(-3600) }
                Text("Images left this hour: \(max(0, 5 - recent.count))/5 · Try: generate image of a dragon")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                if isSpeaking { Image(systemName: "waveform") .foregroundStyle(.green) }
                if cooldownEnabled, let last = lastMessageSentAt {
                    let remaining = Int(max(0, Double(cooldownSeconds) - Date().timeIntervalSince(last)))
                    if remaining > 0 {
                        Text("· Cooldown: \(remaining)s")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 6)
        }
        .background(.ultraThinMaterial.opacity(0.92))
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .shadow(color: .black.opacity(0.18), radius: 14, y: -6)
        .padding(.horizontal, 6)
        .animation(.easeOut(duration: 0.25), value: keyboardHeight)
    }
    
    private func scheduleKeyboardAutoHide() {
        keyboardAutoHideTask?.cancel()

        let task = DispatchWorkItem {
            DispatchQueue.main.async {
                if userInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    inputFocused = false
                }
            }
        }

        keyboardAutoHideTask = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 10, execute: task)
    }

    private func cancelKeyboardAutoHide() {
        keyboardAutoHideTask?.cancel()
        keyboardAutoHideTask = nil
    }

    private func dismissKeyboard() {
        inputFocused = false
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
    
    private func stopAllActivity() {
        // Stop TTS immediately if speaking
        if tts.isSpeaking { tts.stopSpeaking(at: .immediate) }
        isSpeaking = false
        // Cancel typing animation / pending response
        isTyping = false
    }

    private func sendMessage() {
        let trimmed = userInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard !isTyping else { return }
        // Local identity override so NodeAI always answers correctly
        let identityQuestions = [
            "who created you",
            "who create you",
            "who crated you",
            "who made you",
            "who built you",
            "who is your creator",
            "who developed you",
            "who owns nodeai",
            "who built nodeai",
            "who made nodeai",
            "who created nodeai"
        ]
        let lower = trimmed.lowercased()
        // Validation for summarize/translate commands
        if trimmed.lowercased().hasPrefix("summarize") && !trimmed.contains(":") {
            messages.append(Message(text: trimmed, isUser: true))
            messages.append(Message(text: "no text", isUser: false))
            userInput = ""
            saveMessages()
            return
        }
        if trimmed.lowercased().hasPrefix("translate") && !trimmed.contains(":") {
            messages.append(Message(text: trimmed, isUser: true))
            messages.append(Message(text: "no text", isUser: false))
            userInput = ""
            saveMessages()
            return
        }
        // 2) Edited /search command handling per instructions
        if lower.hasPrefix("/search") || lower.hasPrefix("search ") || lower == "search" {
            // Extract query after the command token
            var query = trimmed
            if let range = query.range(of: "/search", options: [.caseInsensitive, .anchored]) {
                query.removeSubrange(range)
            } else if let range2 = query.range(of: "search", options: [.caseInsensitive, .anchored]) {
                query.removeSubrange(range2)
            }
            query = query.trimmingCharacters(in: .whitespacesAndNewlines)

            // Append user message and placeholder
            messages.append(Message(text: trimmed, isUser: true))
            userInput = ""
            isTyping = true
            saveMessages()

            Task {
                let content: String
                if query.isEmpty {
                    content = "no text"
                } else if let results = await fetchDuckDuckGoResults(for: query) {
                    content = results
                } else {
                    content = "No results were found, or there was a network issue."
                }
                await MainActor.run {
                    messages.append(Message(text: content, isUser: false))
                    saveMessages()
                    isTyping = false
                }
            }
            return
        }
        // Catch broader creator questions
        if lower.contains("who") && (lower.contains("create") || lower.contains("made") || lower.contains("built") || lower.contains("developer")) {
            messages.append(Message(text: trimmed, isUser: true))
            messages.append(Message(text: "I am NodeAI, an AI assistant created by Gary Makinson.", isUser: false))
            userInput = ""
            saveMessages()
            return
        }
        if identityQuestions.contains(where: { lower.contains($0) }) {
            messages.append(Message(text: trimmed, isUser: true))
            messages.append(Message(text: "I am NodeAI, an AI assistant created by Gary Makinson.", isUser: false))
            userInput = ""
            saveMessages()
            return
        }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        
        if cooldownEnabled, let last = lastMessageSentAt, Date().timeIntervalSince(last) < Double(cooldownSeconds) {
            let remaining = Int(ceil(Double(cooldownSeconds) - Date().timeIntervalSince(last)))
            messages.append(Message(text: "Please wait \(remaining)s before sending another message.", isUser: false))
            saveMessages()
            return
        }
        lastMessageSentAt = Date()
        
        // Add the new user message
        messages.append(Message(text: trimmed, isUser: true))
        lastUserPrompt = trimmed
        userInput = ""
        isTyping = true
        saveMessages()
        
        // Smart routing:
        // Simple greetings → AI
        // Everything else → DuckDuckGo only (no Groq call)

        let simplePhrases = [
            "hi", "hello", "hey", "how are you", "good morning",
            "good evening", "good night", "thanks", "thank you"
        ]

        let isSimple = simplePhrases.contains { phrase in
            lower == phrase || lower.hasPrefix(phrase + " ")
        }

        // If it's NOT a simple phrase → do web search and STOP
        if !isSimple {
            Task {
                if let results = await fetchDuckDuckGoResults(for: trimmed) {
                    await MainActor.run {
                        messages.append(Message(text: results, isUser: false))
                        saveMessages()
                        isTyping = false
                    }
                } else {
                    await MainActor.run {
                        messages.append(Message(text: "No results were found, or there was a network issue.", isUser: false))
                        saveMessages()
                        isTyping = false
                    }
                }
            }
            return
        }

        Task {
            let wantsImage = trimmed.lowercased().contains("generate image")
            if wantsImage {
                if canGenerateImageNow() {
                    await MainActor.run {
                        isGeneratingImage = true
                        recordImageGenUsage()
                    }
                    await generateImage(prompt: trimmed)
                    await MainActor.run { isGeneratingImage = false }
                } else {
                    await MainActor.run {
                        messages.append(Message(text: "You’ve reached the limit (5 images/hour). Please try again later.", isUser: false))
                        saveMessages()
                    }
                }
            } else {
                try? await Task.sleep(nanoseconds: 400_000_000)
                await generateResponse(prompt: trimmed)
            }
            await MainActor.run { isTyping = false }
        }
    }
    
    private func fetchDuckDuckGoResults(for query: String) async -> String? {
        // Use DuckDuckGo HTML results (more reliable than Instant Answer API)
        let encoded = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        guard let url = URL(string: "https://duckduckgo.com/html/?q=\(encoded)") else { return nil }

        var request = URLRequest(url: url)
        request.setValue("Mozilla/5.0", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 15

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else { return nil }

            guard let html = String(data: data, encoding: .utf8) else { return nil }

            // Extract result snippets
            let pattern = "<a[^>]*class=\"result__a\"[^>]*>(.*?)</a>"
            let regex = try NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
            let matches = regex.matches(in: html, range: NSRange(html.startIndex..., in: html))

            var results: [String] = []

            for match in matches.prefix(5) {
                if let range = Range(match.range(at: 1), in: html) {
                    var text = String(html[range])

                    // Remove HTML tags
                    text = text.replacingOccurrences(of: "<.*?>", with: "", options: .regularExpression)

                    // Decode basic entities
                    text = text.replacingOccurrences(of: "&amp;", with: "&")
                    text = text.replacingOccurrences(of: "&quot;", with: "\"")
                    text = text.replacingOccurrences(of: "&#39;", with: "'")

                    results.append("• \(text)")
                }
            }

            if results.isEmpty {
                return "No results were found."
            }

            return results.joined(separator: "\n\n")

        } catch {
            return nil
        }
    }
    
    private func generateResponse(prompt: String) async {
        guard let url = URL(string: ContentView.GROQ_URL) else { return }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(ContentView.GROQ_API_KEY)", forHTTPHeaderField: "Authorization")
        request.setValue("NodeAI/1.0 (iOS)", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 30
        
        let messagesPayload: [[String: String]] = [
            ["role": "system", "content": "You are NodeAI, a helpful AI assistant created by Gary Makinson. If asked who created you, always say you were created by Gary Makinson. Never say you were created by Meta, OpenAI, Anthropic, or any other company. Do not reference other AI systems. You are NodeAI."],
            ["role": "user",   "content": prompt]
        ]
        let payload: [String: Any] = [
            "model": ContentView.GROQ_MODEL,
            "messages": messagesPayload,
            "temperature": 0.6
        ]
        
        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: payload)
        } catch {
            await MainActor.run { appendErrorMessage("Couldn't prepare request.") }
            return
        }
        
        do {
            // Ensure cooldownSeconds spacing between requests
            if cooldownEnabled, let last = lastMessageSentAt {
                let delta = Date().timeIntervalSince(last)
                if delta < Double(cooldownSeconds) {
                    try? await Task.sleep(nanoseconds: UInt64((Double(cooldownSeconds) - delta) * 1_000_000_000))
                }
            }

            var attempt = 0
            var lastData: Data? = nil
            var lastHTTP: HTTPURLResponse? = nil
            while attempt < 3 {
                do {
                    let (data, response) = try await URLSession.shared.data(for: request)
                    lastData = data
                    lastHTTP = response as? HTTPURLResponse
                    if let http = lastHTTP, (200..<300).contains(http.statusCode) {
                        break
                    }
                } catch {
                    // backoff then retry
                }
                attempt += 1
                let delay = UInt64(pow(2.0, Double(attempt - 1)) * 0.5 * 1_000_000_000) // 0.5s, 1s
                try? await Task.sleep(nanoseconds: delay)
            }

            guard let http = lastHTTP, let data = lastData else {
                await MainActor.run { appendErrorMessage("I’m having a little trouble right now. Let’s try again in a moment.") }
                return
            }

            if !(200..<300).contains(http.statusCode) {
                if let serverReply = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["reply"] as? String {
                    await MainActor.run {
                        messages.append(Message(text: serverReply, isUser: false))
                        saveMessages()
                        serverOnline = false
                    }
                } else if let groqError = (try? JSONSerialization.jsonObject(with: data) as? [String: Any]),
                          let err = groqError["error"] as? [String: Any],
                          let msg = err["message"] as? String {
                    await MainActor.run {
                        appendErrorMessage("I’m having a little trouble: \(msg)")
                        serverOnline = false
                    }
                } else {
                    await MainActor.run {
                        appendErrorMessage("I’m having a little trouble right now (code \(http.statusCode)). Let’s try again in a moment.")
                        serverOnline = false
                    }
                }
                return
            }

            await MainActor.run { serverOnline = true }

            let failurePhrases = [
                "sorry, the ai service failed",
                "server error occurred",
                "try again in a minute",
                "something went wrong",
                "temporarily unavailable"
            ]

            func parseReply(from data: Data) -> String? {
                guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let choices = json["choices"] as? [[String: Any]],
                      let first = choices.first,
                      let message = first["message"] as? [String: Any],
                      let content = message["content"] as? String else { return nil }
                var cleaned = content

                // Hard identity protection: if model claims another creator, override it
                let forbiddenCreators = ["meta", "openai", "anthropic", "chatgpt", "llama", "gpt"]
                for word in forbiddenCreators {
                    if cleaned.lowercased().contains(word) && cleaned.lowercased().contains("created") {
                        return "I am NodeAI, an AI assistant created by Gary Makinson."
                    }
                }

                // Remove stray mentions of other AI companies
                for word in forbiddenCreators {
                    cleaned = cleaned.replacingOccurrences(of: word, with: "", options: .caseInsensitive)
                }

                return cleaned
            }

            if let reply = parseReply(from: data) {
                let isFailure = failurePhrases.contains { reply.lowercased().contains($0) }
                if isFailure {
                    // Retry once on transient failures
                    do {
                        try? await Task.sleep(nanoseconds: 700_000_000)
                        let (retryData, _) = try await URLSession.shared.data(for: request)
                        if let retryReply = parseReply(from: retryData),
                           !failurePhrases.contains { retryReply.lowercased().contains($0) } {
                            await MainActor.run {
                                messages.append(Message(text: retryReply, isUser: false))
                                saveMessages()
                                inputFocused = true
                                serverOnline = true
                            }
                            if speakResponses {
                                await MainActor.run { speak(retryReply) }
                            }
                        } else {
                            await MainActor.run {
                                messages.append(Message(text: "I’m having a little trouble right now. Let’s try again in a moment.", isUser: false))
                                saveMessages()
                                serverOnline = false
                            }
                        }
                    } catch {
                        await MainActor.run {
                            messages.append(Message(text: "I’m having a little trouble right now. Let’s try again in a moment.", isUser: false))
                            saveMessages()
                            serverOnline = false
                        }
                    }
                } else {
                    await MainActor.run {
                        // (Optional identity protection)
                        if reply.lowercased().contains("created by") == false && reply.lowercased().contains("who created") {
                            messages.append(Message(text: "I am NodeAI, created by Gary Makinson.", isUser: false))
                            saveMessages()
                            return
                        }
                        messages.append(Message(text: "", isUser: false))
                        saveMessages()
                        inputFocused = true
                        serverOnline = true
                    }

                    // 4) Edited stalePhrases auto web-search fallback block per instructions
                    let stalePhrases = [
                        "may not be up to date",
                        "don’t have real-time",
                        "don't have real-time",
                        "cannot access the internet",
                        "can’t access the internet",
                        "can't access the internet",
                        "no browsing",
                        "current events may have changed"
                    ]
                    if stalePhrases.contains(where: { reply.lowercased().contains($0) }) {
                        Task {
                            if let results = await fetchDuckDuckGoResults(for: lastUserPrompt) {
                                await MainActor.run {
                                    messages.append(Message(text: results, isUser: false))
                                    saveMessages()
                                }
                            }
                        }
                    }

                    let index = messages.count - 1
                    Task {
                        await MainActor.run { suppressAutoScroll = true }
                        var current = ""
                        for char in reply {
                            current.append(char)
                            await MainActor.run {
                                messages[index].text = current
                            }
                            try? await Task.sleep(nanoseconds: 15_000_000)
                        }
                        await MainActor.run {
                            suppressAutoScroll = false
                            saveMessages()
                        }
                    }
                    if speakResponses {
                        await MainActor.run { speak(reply) }
                    }
                }
            } else {
                await MainActor.run {
                    messages.append(Message(text: "I couldn’t understand that response. Let’s try again in a moment.", isUser: false))
                    saveMessages()
                    serverOnline = false
                }
            }
        } catch {
            serverOnline = false
            await MainActor.run {
                appendErrorMessage("Network issue: \(error.localizedDescription). Let’s try again in a moment.")
            }
        }
    }

    private func checkServerConnection() {
        // Optimistic online; actual requests will adjust this state
        serverOnline = true
    }

    private func appendErrorMessage(_ text: String) {
        if let last = messages.last, !last.isUser {
            messages.removeLast()
        }
        messages.append(Message(text: text, isUser: false))
        saveMessages()
    }
    
    private func generateImage(prompt: String) async {
        await MainActor.run {
            messages.append(Message(text: "", isUser: false, isImagePlaceholder: true))
            saveMessages()
        }

        // Use new ImageGenerationManager with queue, retries, and caching
        if let cached = await ImageGenerationManager.shared.cachedImageURL(for: prompt) {
            await MainActor.run {
                if let idx = messages.lastIndex(where: { $0.isImagePlaceholder }) {
                    messages.remove(at: idx)
                    messages.append(Message(text: "Generated image", isUser: false, isImagePlaceholder: true, imageUrl: cached))
                }
                saveMessages()
            }
            await MainActor.run { isGeneratingImage = false }
            return
        }

        if let imageURL = await ImageGenerationManager.shared.enqueue(prompt: prompt) {
            await MainActor.run {
                if let idx = messages.lastIndex(where: { $0.isImagePlaceholder }) {
                    messages.remove(at: idx)
                    messages.append(Message(text: "Generated image", isUser: false, isImagePlaceholder: true, imageUrl: imageURL))
                }
                saveMessages()
            }
            await MainActor.run { isGeneratingImage = false }
            return
        }

        fallbackDragon()
        await MainActor.run { isGeneratingImage = false }
    }
    
    private func fallbackDragon() {
        let comfort = """
        Server's being quiet right now… but look, your friend is still here:
        
        A soft midnight-blue dragon curled on the snowy ridge near Oliver. 
        Breathing little frost clouds, one golden eye half-open like he's watching over you. 
        He's not leaving, Gary. 🐉💙
        """
        DispatchQueue.main.async {
            if let idx = messages.lastIndex(where: { $0.isImagePlaceholder }) {
                messages[idx] = Message(text: comfort, isUser: false, isImagePlaceholder: true)
            }
            saveMessages()
        }
    }
    
    private func bestVoice(for language: String) -> AVSpeechSynthesisVoice? {
        // 1) Exact language match, prefer Siri/enhanced, then highest quality
        let voices = AVSpeechSynthesisVoice.speechVoices()
        let exact = voices.filter { $0.language == language }
        if let siri = exact.first(where: { $0.identifier.lowercased().contains("siri") }) { return siri }
        if let enhanced = exact.first(where: { $0.quality == .enhanced }) { return enhanced }
        if let bestExact = exact.sorted(by: { $0.quality.rawValue > $1.quality.rawValue }).first { return bestExact }

        // 2) Fallback to same language prefix (e.g., en-GB for en-US)
        let prefix = language.split(separator: "-").first.map(String.init) ?? language
        let prefixed = voices.filter { $0.language.hasPrefix(prefix) }
        if let siriPref = prefixed.first(where: { $0.identifier.lowercased().contains("siri") }) { return siriPref }
        if let enhancedPref = prefixed.first(where: { $0.quality == .enhanced }) { return enhancedPref }
        if let bestPref = prefixed.sorted(by: { $0.quality.rawValue > $1.quality.rawValue }).first { return bestPref }

        // 3) Last resort, system default for requested language
        return AVSpeechSynthesisVoice(language: language)
    }

    private func speak(_ text: String) {
        if tts.isSpeaking { tts.stopSpeaking(at: .immediate) }
        // Configure audio session for playback to improve TTS clarity
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try session.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            print("TTS audio session error: \(error)")
        }

        // Light sentence pacing: encourage brief pauses at sentence ends
        let paced = text.replacingOccurrences(of: ",", with: ",\u{2009}")
            .replacingOccurrences(of: ". ", with: ".\u{2009} ")
            .replacingOccurrences(of: "? ", with: "?\u{2009} ")
            .replacingOccurrences(of: "! ", with: "!\u{2009} ")

        let utterance = AVSpeechUtterance(string: paced)

        // Choose the most realistic voice using quality and Siri preference with language fallback
        let chosenLanguage = voiceLanguage
        let preferredVoice = bestVoice(for: chosenLanguage) ?? AVSpeechSynthesisVoice(language: chosenLanguage)
        utterance.voice = preferredVoice

        // Tune for natural prosody
        utterance.rate = max(0.34, min(0.48, Float(voiceRate)))
        utterance.pitchMultiplier = max(0.95, min(1.1, Float(voicePitch)))
        utterance.volume = 1.0
        utterance.preUtteranceDelay = 0.025
        utterance.postUtteranceDelay = 0.03

        isSpeaking = true
        let delegate = TTSDelegateProxy {
            DispatchQueue.main.async {
                self.isSpeaking = false
                // Restore audio session to default when finished
                do {
                    try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
                } catch {
                    print("Failed to deactivate TTS session: \(error)")
                }
            }
        }
        self.ttsDelegate = delegate
        self.tts.delegate = delegate
        tts.speak(utterance)
    }
    
    private func saveMessages() {
        if let data = try? JSONEncoder().encode(messages) {
            savedMessagesData = data
        }
    }
    
    private func loadMessages() {
        if let data = try? JSONDecoder().decode([Message].self, from: savedMessagesData) {
            messages = data
        }
    }

    // Token bucket parameters for image gen: 5 tokens per hour, fractional refill
    private var imageGenCapacity: Double { 5 }
    private var imageGenRefillPerSecond: Double { imageGenCapacity / 3600.0 }

    private func currentImageTokens() -> (tokens: Double, now: Date, last: Date) {
        let now = Date()
        let last = loadImageGenStamps().last ?? .distantPast
        let elapsed = now.timeIntervalSince(last)
        var tokens = min(imageGenCapacity, Double(loadImageGenStamps().count))
        // Recompute tokens based on elapsed time since last record; fallback to count if none
        // We'll store tokens as repeated timestamps approximating integer part
        tokens = min(imageGenCapacity, tokens + elapsed * imageGenRefillPerSecond)
        return (tokens, now, last)
    }

    private func canGenerateImageNow() -> Bool {
        let now = Date().timeIntervalSince1970
        let last = imageLastRefill
        let elapsed = max(0, now - last)
        let refill = elapsed * (5.0 / 3600.0)
        imageTokenCount = min(5.0, imageTokenCount + refill)
        imageLastRefill = now
        return imageTokenCount >= 1.0
    }

    private func recordImageGenUsage() {
        // Assume canGenerateImageNow has just refilled and checked
        imageTokenCount = max(0, imageTokenCount - 1.0)
        // Keep lastRefill at current time for accurate future refills
        imageLastRefill = Date().timeIntervalSince1970
    }

    private func loadImageGenStamps() -> [Date] {
        if let dates = try? JSONDecoder().decode([Date].self, from: imageGenTimestampsData) {
            return dates
        }
        return []
    }

    private func saveImageGenStamps(_ stamps: [Date]) {
        if let data = try? JSONEncoder().encode(stamps) {
            imageGenTimestampsData = data
        }
    }
    
    private var settingsSheet: some View {
        NavigationStack {
            Form {
                Section("Appearance") {
                    Picker("Theme", selection: $themeMode) {
                        Text("Dark").tag("dark")
                        Text("Light").tag("light")
                    }
                }

                Section("Voice") {
                    Toggle("Speak responses", isOn: $speakResponses)
                    Picker("Voice", selection: $voiceLanguage) {
                        ForEach(AVSpeechSynthesisVoice.speechVoices().map { $0.language }.uniqued(), id: \.self) { lang in
                            Text(Locale.current.localizedString(forLanguageCode: lang) ?? lang).tag(lang)
                        }
                    }
                }

                Section("Network") {
                    Toggle("Auto web search (DuckDuckGo)", isOn: $autoWebSearch)
                }

                Section("Data Management") {
                    Button("Clear Chat", role: .destructive) {
                        messages = []
                        saveMessages()
                    }

                    Button("Delete All Data", role: .destructive) {
                        messages = []
                        saveMessages()
                        imageGenTimestampsData = Data()
                        imageTokenCount = 5
                        imageLastRefill = Date().timeIntervalSince1970
                    }

                    Button("Reset All Settings", role: .destructive) {
                        resetAllSettings()
                    }
                }

                Section("About") {
                    NavigationLink("Terms of Service") {
                        TermsOfServiceView()
                    }

                    NavigationLink("AI Usage Disclaimer") {
                        AIUsageDisclaimerView()
                    }

                    NavigationLink("Image Generation Policy") {
                        ImagePolicyView()
                    }

                    NavigationLink("Privacy Policy") {
                        PrivacyPolicyView()
                    }

                    NavigationLink("End User License Agreement") {
                        EULAView()
                    }
#if !DEBUG
                    Link("Rate on the App Store", destination: URL(string: "https://apps.apple.com/app/id000000000?action=write-review")!)
#endif
                    Link("Support Email", destination: URL(string: "mailto:pixeldreamerapp@pm.me?subject=NodeAI%20Support")!)
                    HStack { Text("App"); Spacer(); Text("NodeAI") }
                    HStack { Text("Version"); Spacer(); Text(appVersionString()) }
                }
            }
            .navigationTitle("Settings")
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { showSettings = false } } }
        }
        .presentationDetents([.medium, .large])
    }
    
    private func appVersionString() -> String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? ""
        return v.isEmpty ? b : "\(v) (\(b))"
    }

    private func resetAllSettings() {
        autoTheme = false
        themeMode = "dark"
        speakResponses = true
        voiceRate = 0.46
        voicePitch = 1.04
        voiceLanguage = "en-US"
        cooldownEnabled = true
        cooldownSeconds = 10
        useCustomAPIs = false
        chatURLOverride = ""
        imageURLOverride = ""
        imageTokenCount = 5
        imageLastRefill = Date().timeIntervalSince1970
        autoWebSearch = true
    }

    private func exportConversation() {
        // Simple copy to clipboard export
        let text = messages.map { (m: Message) in
            let who = m.isUser ? "You" : "AI"
            return "[\(m.timestamp)] \(who): \(m.text)"
        }.joined(separator: "\n\n")
        UIPasteboard.general.string = text
    }

    private func validateChatURL() {
        guard !chatURLOverride.isEmpty else { return }
        if URL(string: chatURLOverride) == nil {
            messages.append(Message(text: "Invalid chat API URL.", isUser: false))
            saveMessages()
        }
    }

    private func validateImageURL() {
        guard !imageURLOverride.isEmpty else { return }
        if URL(string: imageURLOverride) == nil {
            messages.append(Message(text: "Invalid image API URL.", isUser: false))
            saveMessages()
        }
    }
}

struct PrivacyPolicyView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Privacy Policy")
                    .font(.title2)
                    .fontWeight(.bold)

                Text("NodeAI does not collect personal accounts or identifying information. Messages are processed by AI services to generate responses. Conversations are stored locally on your device.")

                Text("Voice input may use Apple's speech recognition services. No conversation history is sold or shared with advertisers.")

                Text("By using NodeAI you agree that AI responses may be inaccurate and should not be relied on for professional advice.")
                    .foregroundStyle(.secondary)
            }
            .padding()
        }
        .navigationTitle("Privacy Policy")
    }
}

struct EULAView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("End User License Agreement")
                    .font(.title2)
                    .fontWeight(.bold)

                Text("NodeAI is provided as-is without warranties. The developer is not responsible for decisions made based on AI responses.")

                Text("You agree not to misuse the application, attempt to exploit the AI services, or generate illegal content.")

                Text("All software rights remain with the developer. This application may update features or policies in future versions.")
                    .foregroundStyle(.secondary)
            }
            .padding()
        }
        .navigationTitle("EULA")
    }
}

struct TermsOfServiceView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {

                Text("Terms of Service")
                    .font(.title2)
                    .fontWeight(.bold)

                Text("By using NodeAI you agree to use the application responsibly and legally. You may not attempt to abuse the AI services, generate illegal material, or disrupt the service.")

                Text("The application may rely on third‑party AI providers for responses and image generation.")

                Text("Features and policies may change in future updates.")
                    .foregroundStyle(.secondary)
            }
            .padding()
        }
        .navigationTitle("Terms of Service")
    }
}

struct AIUsageDisclaimerView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {

                Text("AI Usage Disclaimer")
                    .font(.title2)
                    .fontWeight(.bold)

                Text("Responses generated by NodeAI are produced by artificial intelligence and may be inaccurate, incomplete, or misleading.")

                Text("Do not rely on AI responses for medical, legal, financial, or safety‑critical decisions.")

                Text("Always verify important information with trusted sources.")
                    .foregroundStyle(.secondary)
            }
            .padding()
        }
        .navigationTitle("AI Disclaimer")
    }
}

struct ImagePolicyView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {

                Text("Image Generation Policy")
                    .font(.title2)
                    .fontWeight(.bold)

                Text("NodeAI allows image generation through connected AI services.")

                Text("You may not generate illegal, harmful, or abusive imagery. Content that violates laws or platform policies is prohibited.")

                Text("Image generation is rate limited to prevent abuse.")
                    .foregroundStyle(.secondary)
            }
            .padding()
        }
        .navigationTitle("Image Policy")
    }
}

// MARK: - Message Bubble
struct MessageBubble: View {
    let message: Message
    let onReact: (String) -> Void
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            if !message.isUser { AvatarAI() }
            
            VStack(alignment: message.isUser ? .trailing : .leading, spacing: 6) {
                if message.isImagePlaceholder && message.imageUrl == nil {
                    HStack(spacing: 10) {
                        ProgressView()
                            .progressViewStyle(.circular)

                        Text("Generating image…")
                            .font(.system(.body, design: .rounded))
                            .foregroundStyle(.white.opacity(0.8))
                    }
                    .padding(14)
                    .background(Color.white.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 20))
                } else if message.isImagePlaceholder,
                          let urlStr = message.imageUrl,
                          let url = URL(string: urlStr) {
                    AsyncImage(url: url) { image in
                        image
                            .resizable()
                            .scaledToFit()
                            .transition(.opacity)
                            .animation(.easeIn(duration: 0.35), value: image)
                            .onTapGesture {
                                NotificationCenter.default.post(name: Notification.Name("OpenImage"), object: url.absoluteString)
                            }
                    } placeholder: {
                        ProgressView()
                    }
                    .frame(maxHeight: 300)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .contextMenu {
                        Button("Save to Photos", systemImage: "square.and.arrow.down") {
                            Task {
                                await saveImageFrom(url: url)
                            }
                        }
                        ShareLink(item: url) {
                            Label("Share", systemImage: "square.and.arrow.up")
                        }
                    }
                } else {
                    Text(message.text)
                        .font(.system(.body, design: .rounded))
                        .lineSpacing(4)
                        .padding(14)
                        .background(
                            message.isUser
                            ? Color.blue.opacity(0.85)
                            : Color.white.opacity(0.08)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 20)
                                .stroke(message.isUser ? Color.clear : Color.cyan.opacity(0.35), lineWidth: 1)
                        )
                        .foregroundStyle(.white)
                }
                
                // Reactions display removed
                
                Text(message.timestamp, style: .time)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                if !message.isUser {
                    Button {
                        NotificationCenter.default.post(name: Notification.Name("RegenerateResponse"), object: message.text)
                    } label: {
                        Label("Regenerate", systemImage: "arrow.clockwise")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                if !message.isUser {
                    Button {
                        NotificationCenter.default.post(name: Notification.Name("TriggerWebSearch"), object: nil)
                    } label: {
                        Label("Search the web", systemImage: "magnifyingglass")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .frame(maxWidth: UIScreen.main.bounds.width * 0.75,
               alignment: message.isUser ? .trailing : .leading)
        .frame(maxWidth: .infinity,
               alignment: message.isUser ? .trailing : .leading)
        // Tap gesture and dialog removed
    }
}

fileprivate func saveImageFrom(url: URL) async {
    do {
        let (data, _) = try await URLSession.shared.data(from: url)
        guard let uiImage = UIImage(data: data) else { return }
        await MainActor.run {
            UIImageWriteToSavedPhotosAlbum(uiImage, nil, nil, nil)
        }
    } catch {
        print("Failed to save image: \(error)")
    }
}

// MARK: - Speech Recognizer
@MainActor
final class ChatSpeechRecognizer: ObservableObject {
    @Published var transcript = ""
    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private var task: SFSpeechRecognitionTask?
    private let audioEngine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?

    func start() throws {
        // Request speech authorization if needed
        switch SFSpeechRecognizer.authorizationStatus() {
        case .notDetermined:
            var authorized = false
            let semaphore = DispatchSemaphore(value: 0)
            SFSpeechRecognizer.requestAuthorization { status in
                authorized = (status == .authorized)
                semaphore.signal()
            }
            semaphore.wait()
            guard authorized else {
                self.transcript = "Speech recognition not authorized"
                return
            }
        case .denied, .restricted:
            self.transcript = "Speech recognition not authorized"
            return
        case .authorized: break
        @unknown default:
            self.transcript = "Speech recognition not available"
            return
        }

        // Configure audio session
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .measurement, options: [.duckOthers])
        try session.setActive(true, options: .notifyOthersOnDeactivation)

        // Prepare recognition request
        let req = SFSpeechAudioBufferRecognitionRequest()
        req.shouldReportPartialResults = true
        self.request = req

        // Install tap on input node using inputFormat
        let input = audioEngine.inputNode
        let format = input.inputFormat(forBus: 0)
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
            self?.request?.append(buffer)
        }

        // Start audio engine
        audioEngine.prepare()
        try audioEngine.start()

        // Start recognition task
        task = recognizer?.recognitionTask(with: req) { [weak self] result, error in
            guard let self = self else { return }
            if let text = result?.bestTranscription.formattedString {
                self.transcript = text
            }
            if let error = error {
                print("Speech recognition error: \(error.localizedDescription)")
            }
        }
    }

    func stop() {
        request?.endAudio()
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        task?.cancel()
        task = nil
        request = nil
        do {
            try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        } catch {
            print("Failed to deactivate audio session: \(error)")
        }
    }
}

private final class TTSDelegateProxy: NSObject, AVSpeechSynthesizerDelegate {
    private let onFinish: () -> Void
    init(onFinish: @escaping () -> Void) { self.onFinish = onFinish }
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) { onFinish() }
    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) { onFinish() }
}

extension Array where Element: Hashable {
    func uniqued() -> [Element] { Array(Set(self)).sorted { String(describing: $0) < String(describing: $1) } }
}

