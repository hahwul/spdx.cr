module Spdx
  module CLI
    module Commands
      module Validate
        extend self

        def run(file : String, *, max_bytes : Int32? = nil)
          unless ::File.exists?(file)
            STDERR.puts "Error: File not found: #{file}"
            exit 1
          end

          doc = Commands.load_document(file, max_bytes: max_bytes)
          errors = doc.validate

          if errors.empty?
            puts "#{file}: Valid SPDX document"
            puts "  Version:   #{doc.spdx_version}"
            puts "  Name:      #{doc.name}"
            puts "  Namespace: #{doc.document_namespace}"
            if pkgs = doc.packages
              puts "  Packages:  #{pkgs.size}"
            end
            if files = doc.files
              puts "  Files:     #{files.size}"
            end
            if rels = doc.relationships
              puts "  Relations: #{rels.size}"
            end
          else
            STDERR.puts "#{file}: Invalid SPDX document"
            STDERR.puts "Errors:"
            errors.each { |e| STDERR.puts "  - #{e}" }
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
