//
//  ChatFeedCell.swift
//  CommunityUI
//

import SwiftUI
import CommunityCore

public struct ChatFeedCell: View {
    private let title: String
    private let lastContent: String?
    private let timestamp: String?

    public init(
        title: String,
        lastContent: String?,
        timestamp: String?
    ) {
        self.title = title
        self.lastContent = lastContent
        self.timestamp = timestamp
    }

    public var body: some View {
        HStack(alignment: .top, spacing: 12) {
//            avatarView

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(title)
                        .font(.headline)
                        .lineLimit(1)

//                    roomTypeBadge

                    Spacer(minLength: 4)

                    if let formattedTime = formattedTimestamp {
                        Text(formattedTime)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

//                Text(peerName)
//                    .font(.subheadline)
//                    .foregroundStyle(.secondary)
//                    .lineLimit(1)

                Text(previewText)
                    .font(.body)
                    .foregroundStyle(lastContent == nil ? .secondary : .primary)
                    .lineLimit(2)
                    .padding(.top, 1)
            }
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }

//    private var avatarView: some View {
//        let initial = peerName.trimmingCharacters(in: .whitespacesAndNewlines).first.map(String.init) ?? "?"
//        return ZStack {
//            Circle()
//                .fill(roomTypeColor.opacity(0.16))
//            Text(initial.uppercased())
//                .font(.headline.weight(.semibold))
//                .foregroundStyle(roomTypeColor)
//        }
//        .frame(width: 44, height: 44)
//        .accessibilityHidden(true)
//    }

//    private var roomTypeBadge: some View {
//        Text(roomType.capitalized)
//            .font(.caption2.weight(.medium))
//            .padding(.horizontal, 6)
//            .padding(.vertical, 2)
//            .background(roomTypeColor.opacity(0.12), in: Capsule())
//            .foregroundStyle(roomTypeColor)
//    }

//    private var roomTypeColor: Color {
//        switch roomType.lowercased() {
//        case "product":
//            return .blue
//        case "supplier":
//            return .orange
//        default:
//            return .accentColor
//        }
//    }

    private var previewText: String {
        guard let lastContent, !lastContent.isEmpty else {
            return "No messages yet"
        }
        return lastContent
    }

    private var formattedTimestamp: String? {
        guard let timestamp, !timestamp.isEmpty else { return nil }

        let fractionalFormatter = ISO8601DateFormatter()
        fractionalFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        let standardFormatter = ISO8601DateFormatter()
        standardFormatter.formatOptions = [.withInternetDateTime]

        guard let date = fractionalFormatter.date(from: timestamp) ?? standardFormatter.date(from: timestamp) else {
            return nil
        }

        let displayFormatter = DateFormatter()
        displayFormatter.doesRelativeDateFormatting = true
        displayFormatter.dateStyle = .short
        displayFormatter.timeStyle = Calendar.current.isDateInToday(date) ? .short : .none
        return displayFormatter.string(from: date)
    }
}
