//
//  ChatRepository.swift
//  community_app
//
//  Created by Heelin Mistry on 2026/04/30.
//

import Foundation
import CommunityCore

public actor ChatRepository: ChatRepositoryProtocol {
    
    private let networkClient: CommunityNetworkClient
    private var webSocketTask: URLSessionWebSocketTask?
    private var messageContinuation: AsyncStream<ChatMessage>.Continuation?
    private var activeStreamID: UUID?
    
    public init(networkClient: CommunityNetworkClient) {
        self.networkClient = networkClient
    }
    
    deinit {
        messageContinuation?.finish()
    }
    
    public func makeIncomingMessagesStream() -> AsyncStream<ChatMessage> {
        messageContinuation?.finish()
        let streamID = UUID()
        activeStreamID = streamID
        
        return AsyncStream<ChatMessage> { continuation in
            self.messageContinuation = continuation
            
            continuation.onTermination = { @Sendable [weak self] _ in
                Task { [weak self] in
                    await self?.clearContinuationIfNeeded(id: streamID)
                }
            }
        }
    }

    private func clearContinuationIfNeeded(id: UUID) {
        if activeStreamID == id {
            activeStreamID = nil
            messageContinuation = nil
        }
    }
    
    public func getChats() async throws -> Chats {
        try await networkClient.fetch(from: CommunityEndpoint.chats)
    }
    
    public func getHistory(request: ChatDetailRequest) async throws -> ChatHistory {
        try await networkClient.fetch(from: CommunityEndpoint.chatHistory(request))
    }
    
    public func connectWebSocket(request: ChatDetailRequest) async throws {
        let oldTask = webSocketTask
        webSocketTask = nil
        oldTask?.cancel(with: .normalClosure, reason: nil)
        
        let newTask = try await networkClient.connectWebSocket(for: CommunityEndpoint.chatDetail(request))
        self.webSocketTask = newTask
        listenForMessages(for: newTask)
    }
    
    public func disconnectWebSocket() async throws {
        let task = webSocketTask
        webSocketTask = nil
        messageContinuation?.finish()
        messageContinuation = nil
        task?.cancel(with: .normalClosure, reason: nil)
    }
    
    public func sendMessage(content: String) async throws {
        let payload: [String: String] = ["content": content]
        let data = try JSONSerialization.data(withJSONObject: payload)
        let jsonString = String(data: data, encoding: .utf8) ?? ""
        try await webSocketTask?.send(.string(jsonString))
    }
    
    private func listenForMessages(for task: URLSessionWebSocketTask) {
        task.receive { [weak self] result in
            Task { [weak self] in
                guard let self else { return }
                await self.handleReceiveResult(result, from: task)
            }
        }
    }
    
    private func handleReceiveResult(
        _ result: Result<URLSessionWebSocketTask.Message, Error>,
        from task: URLSessionWebSocketTask
    ) {
        // Ignore callbacks from replaced or disconnected sockets
        guard task === webSocketTask else { return }
        
        switch result {
        case .success(let message):
            switch message {
            case .string(let text):
                if let data = text.data(using: .utf8),
                   let chatMsg = try? JSONDecoder().decode(ChatMessage.self, from: data) {
                    messageContinuation?.yield(chatMsg)
                }
            case .data(let data):
                if let chatMsg = try? JSONDecoder().decode(ChatMessage.self, from: data) {
                    messageContinuation?.yield(chatMsg)
                }
            @unknown default:
                break
            }
            listenForMessages(for: task)
            
        case .failure(let error):
            print("WebSocket receive error: \(error.localizedDescription)")
        }
    }
}
