//
//  ChatUseCasesMock.swift
//  community_app
//
//  Created by Heelin Mistry on 2026/04/30.
//

import Foundation
import CommunityCore
@testable import CommunityUI

final class ChatUseCasesMock: ChatUseCaseProtocol, @unchecked Sendable {

    // MARK: - Incoming Messages Stream
    public var incomingMessages: AsyncStream<ChatMessage>
    public var messageContinuation: AsyncStream<ChatMessage>.Continuation
    
    public init() {
        var continuation: AsyncStream<ChatMessage>.Continuation!
        self.incomingMessages = AsyncStream { cont in
            continuation = cont
        }
        self.messageContinuation = continuation
    }
    
    // MARK: - Chats Result
    var chatResult: Result<Chats, Error>?
    func userRelatedChats() async throws -> Chats {
        if let result = chatResult {
            switch result {
            case .success(let response): return response
            case .failure(let error): throw error
            }
        }
        fatalError("Result not set in ChatUseCaseProtocol")
    }
    
    // MARK: - ChatHistory Result
    var chatHistoryResult: Result<ChatHistory, Error>?
    func getHistory(request: ChatDetailRequest) async throws -> ChatHistory {
        if let result = chatHistoryResult {
            switch result {
            case .success(let response): return response
            case .failure(let error): throw error
            }
        }
        fatalError("Result not set in ChatUseCaseProtocol")
    }
    
    // MARK: - Connect
    var connectResult: Result<Void, Error>? = .success(())
    var connectCallCount = 0
    var lastConnectRequest: ChatDetailRequest?
    
    func connect(request: ChatDetailRequest) async throws {
        connectCallCount += 1
        lastConnectRequest = request
        
        if let result = connectResult {
            switch result {
            case .success: return
            case .failure(let error): throw error
            }
        }
    }
    
    // MARK: - Send
    var sendResult: Result<Void, Error>? = .success(())
    var sendCallCount = 0
    var sentContents: [String] = []
    
    func send(content: String) async throws {
        sendCallCount += 1
        sentContents.append(content)
        
        if let result = sendResult {
            switch result {
            case .success: return
            case .failure(let error): throw error
            }
        }
    }
    
    // MARK: - Disconnect
    var disconnectResult: Result<Void, Error>? = .success(())
    var disconnectCallCount = 0
    
    func disconnect() async throws {
        disconnectCallCount += 1
        messageContinuation.finish()
        
        if let result = disconnectResult {
            switch result {
            case .success: return
            case .failure(let error): throw error
            }
        }
    }
    
    // MARK: - Incoming Messages Stream Factory
    var incomingMessagesStreamCallCount = 0
    
    func incomingMessagesStream() async -> AsyncStream<ChatMessage> {
        incomingMessagesStreamCallCount += 1
        messageContinuation.finish()
        
        var continuation: AsyncStream<ChatMessage>.Continuation!
        let stream = AsyncStream<ChatMessage> { cont in
            continuation = cont
        }
        self.messageContinuation = continuation
        self.incomingMessages = stream
        return stream
    }
}
