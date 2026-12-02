//
//  MatchDetailsViewModel.swift
//  community_app
//
//  Created by Heelin Mistry on 2026/05/14.
//
import Combine
import Foundation
import CommunityCore
import SwiftUI

@MainActor
public protocol ChatDetailsViewModelProtocol: StateDrivenViewModel where DataType == ChatHistory {
    var messages: [ChatMessage] { get }
    var inputText: String { get set }
    
    func getHistory()
    func sendMessage()
    func disconnect()
}

@MainActor
public final class ChatDetailsViewModel: ChatDetailsViewModelProtocol {
    
    @Published public private(set) var state: ViewState<ChatHistory> = .idle
    @Published public private(set) var messages: ChatHistory = []
    @Published public var inputText: String = ""
    
    private let room_id: String
    private let router: NavigationRouter
    private let useCases: any ChatDetailUseCasesProvider
    private var fetchTask: Task<Void, Never>?
    private var listenTask: Task<Void, Never>?
    
    private var cancellables = Set<AnyCancellable>()
    
    public init(
        useCases: any ChatDetailUseCasesProvider,
        router: NavigationRouter,
        room_id: String
    ) {
        self.useCases = useCases
        self.router = router
        self.room_id = room_id
    }
    
    private func connect() {
        fetchTask?.cancel()
        state = .loading
        
        fetchTask = Task {
            do {
                // Create the stream before connecting so no early frames are missed
                let stream = await useCases.chats.incomingMessagesStream()
                try await useCases.chats.connect(request: .init(room_id))
                if !Task.isCancelled {
                    self.state = .success(messages)
                    startListening(to: stream)
                }
            } catch {
                if !Task.isCancelled {
                    self.state = .error(error.localizedDescription)
                }
            }
        }
    }
    
    private func startListening(to stream: AsyncStream<ChatMessage>) {
        listenTask?.cancel()
        listenTask = Task { [weak self] in
            guard let self = self else { return }
            for await chatMsg in stream {
                if Task.isCancelled { break }
                print(chatMsg)
                self.messages.append(chatMsg)
            }
        }
    }
    
    public func getHistory() {
        if state == .loading {
            return
        }
        
        fetchTask?.cancel()
        state = .loading
        fetchTask = Task {
            do {
                let response: ChatHistory = try await useCases.chats.getHistory(request: .init(room_id))
                messages = response
                if !Task.isCancelled {
                    connect()
                }
            } catch {
                if !Task.isCancelled {
                    self.state = .error(error.localizedDescription)
                }
            }
        }
    }
    
    public func sendMessage() {
        let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        
        let contentToSend = trimmed
        inputText = ""
        
        Task {
            do {
                try await useCases.chats.send(content: contentToSend)
                
                // Note: If your backend broadcasts back to the sender, the message will 
                // arrive via listenForMessages(). Otherwise, append optimistically here.
            } catch {
                print("Failed to send message: \(error)")
            }
        }
    }
    
    public func disconnect() {
        fetchTask?.cancel()
        fetchTask = nil
        listenTask?.cancel()
        listenTask = nil
        
        Task {
            do {
                try await useCases.chats.disconnect()
            } catch {
                print("Failed to disconnect socket: \(error)")
            }
        }
    }
    
    static var isoDateFormatter: ISO8601DateFormatter {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withDashSeparatorInDate, .withColonSeparatorInTime]
        return formatter
    }
}
