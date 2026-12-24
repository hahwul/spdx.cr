module Spdx
  module Format
    # Read a JSON or tag-value document using its extension and first
    # non-whitespace character. The optional byte limit includes the BOM.
    def self.parse_file(path : String, *, max_bytes : Int32? = nil) : SpdxDocument
      content = Input.read(path, max_bytes).lchop("\uFEFF")
      if path.ends_with?(".json") || content.each_char.find { |c| !c.ascii_whitespace? } == '{'
        Json::Parser.parse(content)
      else
        TagValue::Parser.parse(content)
      end
    end

    # Shared input budget for the JSON and tag-value readers.
    private module Input
      def self.check!(input : String, max_bytes : Int32?) : Nil
        return unless max_bytes
        raise ArgumentError.new("max_bytes must be non-negative") if max_bytes < 0
        raise FormatError.new("SPDX document exceeds #{max_bytes} bytes") if input.bytesize > max_bytes
      end

      def self.read(path : String, max_bytes : Int32?) : String
        return File.read(path) unless max_bytes
        raise ArgumentError.new("max_bytes must be non-negative") if max_bytes < 0

        File.open(path) do |io|
          data = IO::Sized.new(io, max_bytes).gets_to_end
          if data.bytesize == max_bytes && io.read_byte
            raise FormatError.new("SPDX document exceeds #{max_bytes} bytes")
          end
          data
        end
      end
    end
  end
end
