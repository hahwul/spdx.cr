require "../input"
require "json"

module Spdx
  module Format
    module Json
      class Parser
        # Set max_bytes to reject oversized input before decoding.
        def self.parse(input : String, *, max_bytes : Int32? = nil) : SpdxDocument
          Input.check!(input, max_bytes)
          # JSON is UTF-8 (RFC 8259 §8.1); Crystal's JSON parser passes bad
          # bytes through, and `validate`'s regexes then raise ArgumentError.
          raise FormatError.new("Invalid SPDX JSON: input is not valid UTF-8") unless input.valid_encoding?
          SpdxDocument.from_json(input.lchop("\uFEFF"))
        rescue ex : ::JSON::ParseException
          raise FormatError.new("Invalid SPDX JSON: #{ex.message}")
        end

        # Reads at most one byte beyond max_bytes when a limit is supplied.
        def self.parse_file(path : String, *, max_bytes : Int32? = nil) : SpdxDocument
          parse(Input.read(path, max_bytes))
        end
      end
    end
  end
end
