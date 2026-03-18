import SwiftUI
import Speech
import AVFoundation
import Combine

/// A class that provides speech recognition capabilities using Apple's Speech framework.
/// 
/// Use this class within SwiftUI views by initializing it as a `@StateObject` to observe transcript updates.
/// 
/// Example usage:
/// ```swift
/// @StateObject private var speechRecognizer = SpeechRecognizer()
/// 
/// // Start recognition
/// try? speechRecognizer.start()
/// 
/// // Access transcript via speechRecognizer.transcript
/// ```
public class SpeechRecognizer: ObservableObject {
    public let objectWillChange = ObservableObjectPublisher()
    
    /// The recognized speech transcript, updated as the user speaks.
    @Published public var transcript: String = ""
    
    private let speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private let audioEngine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    
    /// Initializes a new instance of SpeechRecognizer.
    /// Requests speech recognition authorization if needed.
    public init() {
        switch SFSpeechRecognizer.authorizationStatus() {
        case .notDetermined:
            SFSpeechRecognizer.requestAuthorization { _ in }
        default:
            break
        }
    }
    
    /// Starts the speech recognition process.
    /// - Throws: An NSError if speech recognition authorization is denied.
    public func start() throws {
        guard SFSpeechRecognizer.authorizationStatus() == .authorized else {
            throw NSError(domain: "SpeechRecognizer", code: 1, userInfo: [NSLocalizedDescriptionKey: "Speech recognition authorization denied."])
        }
        
        if audioEngine.isRunning {
            stop()
        }
        
        let request = SFSpeechAudioBufferRecognitionRequest()
        self.request = request
        request.shouldReportPartialResults = true
        
        let audioSession = AVAudioSession.sharedInstance()
        try audioSession.setCategory(.record, mode: .measurement, options: .duckOthers)
        try audioSession.setActive(true, options: .notifyOthersOnDeactivation)
        
        let inputNode = audioEngine.inputNode
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: inputNode.outputFormat(forBus: 0)) { [weak self] buffer, _ in
            self?.request?.append(buffer)
        }
        
        audioEngine.prepare()
        try audioEngine.start()
        
        guard let speechRecognizer = speechRecognizer else { throw NSError(domain: "SpeechRecognizer", code: 2, userInfo: [NSLocalizedDescriptionKey: "Speech recognizer not available for current locale."]) }
        recognitionTask = speechRecognizer.recognitionTask(with: request) { [weak self] result, error in
            if let result = result {
                DispatchQueue.main.async {
                    self?.transcript = result.bestTranscription.formattedString
                }
                if result.isFinal {
                    self?.stop()
                }
            } else if error != nil {
                self?.stop()
            }
        }
    }
    
    /// Stops the speech recognition process and cleans up resources.
    public func stop() {
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        recognitionTask?.cancel()
        recognitionTask = nil
        request = nil
        
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}

