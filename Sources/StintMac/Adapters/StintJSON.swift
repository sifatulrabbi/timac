import Foundation
import os

enum StintJSON {
  private static let dateStyle = Date.ISO8601FormatStyle(includingFractionalSeconds: true)

  static func encoder(prettyPrinted: Bool) -> JSONEncoder {
    let encoder = JSONEncoder()
    encoder.outputFormatting = prettyPrinted ? [.prettyPrinted, .sortedKeys] : [.sortedKeys]
    encoder.dateEncodingStrategy = .custom { date, encoder in
      var container = encoder.singleValueContainer()
      try container.encode(date.formatted(dateStyle))
    }
    return encoder
  }

  static func decoder() -> JSONDecoder {
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .custom { decoder in
      let text = try decoder.singleValueContainer().decode(String.self)
      return try dateStyle.parse(text)
    }
    return decoder
  }
}

let storageLog = Logger(subsystem: "dev.sifatul.stint", category: "storage")
