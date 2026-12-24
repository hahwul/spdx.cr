module Spdx
  module CLI
    module Commands
      # Reads an SPDX document file, JSON or tag-value. An unreadable path
      # (a directory, no permission) raises `DocumentError` instead of an
      # unhandled `IO::Error`.
      def self.load_document(file : String, *, max_bytes : Int32? = nil) : SpdxDocument
        Format.parse_file(file, max_bytes: max_bytes)
      rescue ex : IO::Error
        raise DocumentError.new("Cannot read #{file}: #{ex.message}", cause: ex)
      end
    end
  end
end
