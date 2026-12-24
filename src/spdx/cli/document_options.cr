module Spdx
  module CLI
    # Parse document arguments before opening a potentially large file.
    record DocumentOptions, file : String, format : String?, max_bytes : Int32? do
      def self.parse(args : Array(String), *, convert : Bool) : self
        file = nil
        format = nil
        limit = nil
        positional = false
        values = args.each
        loop do
          arg = values.next
          break if arg.is_a?(Iterator::Stop)
          if positional
            raise ArgumentError.new("Expected exactly one input file") if file
            file = arg
          elsif arg == "--"
            positional = true
          elsif arg == "--max-bytes" || arg.starts_with?("--max-bytes=")
            value = arg.lchop("--max-bytes=").to_i32?
            unless value && value >= 0 && limit.nil?
              raise ArgumentError.new("Supply --max-bytes=N once with a non-negative 32-bit integer")
            end
            limit = value
          elsif convert && (arg.in?("-f", "--format") || arg.starts_with?("--format="))
            raise ArgumentError.new("Specify --format only once") if format
            value = arg.starts_with?("--format=") ? arg.lchop("--format=") : values.next
            format = value.as?(String)
            unless format && format.downcase.in?("json", "tv", "tag-value", "tagvalue")
              raise ArgumentError.new("Expected --format json or tv")
            end
          elsif arg.starts_with?("-")
            raise ArgumentError.new("Unknown option #{arg.inspect}")
          else
            raise ArgumentError.new("Expected exactly one input file") if file
            file = arg
          end
        end
        raise ArgumentError.new("Expected exactly one input file") unless file && !file.empty?
        raise ArgumentError.new("--format is required (json or tv)") if convert && !format
        new(file, format, limit)
      end
    end
  end
end
