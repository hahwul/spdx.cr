module Spdx
  module CLI
    module Commands
      module Convert
        extend self

        def run(file : String, format : String, *, max_bytes : Int32? = nil)
          unless ::File.exists?(file)
            STDERR.puts "Error: File not found: #{file}"
            exit 1
          end

          doc = Commands.load_document(file, max_bytes: max_bytes)

          case format.downcase
          when "json"
            puts Format::Json::Generator.generate(doc)
          when "tv", "tag-value", "tagvalue"
            puts Format::TagValue::Generator.generate(doc)
          else
            STDERR.puts "Error: Unknown format '#{format}'. Use 'json' or 'tv'"
            exit 1
          end
        rescue ex : FormatError | DocumentError
          STDERR.puts "Error: #{ex.message}"
          exit 1
        end
      end
    end
  end
end
