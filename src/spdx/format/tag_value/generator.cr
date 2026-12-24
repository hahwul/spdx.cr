module Spdx
  module Format
    module TagValue
      class Generator
        def self.generate(doc : SpdxDocument) : String
          new(doc).generate
        end

        @files_by_package : Hash(Int32?, Array(FileInfo))
        @implied_contains = [] of {String, RelationshipType, String}

        def initialize(@doc : SpdxDocument)
          @output = String::Builder.new

          # In tag-value a file belongs to the package it follows, and a file
          # in no package precedes every package (SPDX 2.3 §5.2.3). A file
          # goes under the first package whose `hasFiles` lists it; any other
          # `hasFiles` entry is written as a CONTAINS relationship.
          owner = {} of String => Int32
          @doc.packages.try &.each_with_index do |pkg, i|
            pkg.has_files.try &.each { |id| owner[id] ||= i }
          end
          files = @doc.files || [] of FileInfo
          @files_by_package = files.group_by { |f| owner[f.spdx_id]? }
          return if owner.empty?
          defined = Set(String).new
          files.each { |file| defined << file.spdx_id }
          @doc.packages.try &.each_with_index do |pkg, i|
            # Only references that need an explicit relationship can repeat
            # in the output. Files placed under this package need no set.
            emitted = nil
            pkg.has_files.try &.each do |id|
              next if defined.includes?(id) && owner[id] == i
              next unless (emitted ||= Set(String).new).add?(id)
              @implied_contains << {pkg.spdx_id, RelationshipType::CONTAINS, id}
            end
          end
        end

        def generate : String
          write_document_header
          write_creation_info
          write_external_doc_refs
          write_files(nil)
          write_packages
          write_snippets
          write_extracted_licenses
          write_relationships
          write_annotations
          @output.to_s
        end

        private def write_document_header
          tag("SPDXVersion", @doc.spdx_version)
          tag("DataLicense", @doc.data_license)
          tag("SPDXID", @doc.spdx_id)
          tag("DocumentName", @doc.name)
          tag("DocumentNamespace", @doc.document_namespace)
          if comment = @doc.comment
            tag_multiline("DocumentComment", comment)
          end
        end

        private def write_creation_info
          ci = @doc.creation_info
          ci.creators.each { |c| tag("Creator", c) }
          tag("Created", ci.created)
          if v = ci.license_list_version
            tag("LicenseListVersion", v)
          end
          if c = ci.comment
            tag_multiline("CreatorComment", c)
          end
          @output << "\n"
        end

        private def write_external_doc_refs
          if refs = @doc.external_document_refs
            refs.each do |ref|
              tag("ExternalDocumentRef", "#{ref.external_document_id} #{ref.spdx_document} #{ref.checksum.algorithm}: #{ref.checksum.value}")
            end
            @output << "\n" unless refs.empty?
          end
        end

        private def write_packages
          if pkgs = @doc.packages
            pkgs.each_with_index do |pkg, i|
              @output << "##### Package: #{pkg.name}\n\n"
              tag("PackageName", pkg.name)
              tag("SPDXID", pkg.spdx_id)
              if v = pkg.version_info
                tag("PackageVersion", v)
              end
              if f = pkg.package_file_name
                tag("PackageFileName", f)
              end
              if s = pkg.supplier
                tag("PackageSupplier", s)
              end
              if o = pkg.originator
                tag("PackageOriginator", o)
              end
              tag("PackageDownloadLocation", pkg.download_location)
              # `false` is a meaningful value here: an omitted FilesAnalyzed
              # defaults to `true` (SPDX 2.3 §7.8), so a truthiness check would
              # silently flip the package's meaning.
              unless (fa = pkg.files_analyzed).nil?
                tag("FilesAnalyzed", fa.to_s)
              end
              if vc = pkg.package_verification_code
                value = vc.value
                if excl = vc.excluded_files
                  value += " (excludes: #{excl.join(", ")})"
                end
                tag("PackageVerificationCode", value)
              end
              if checksums = pkg.checksums
                checksums.each do |cs|
                  tag("PackageChecksum", "#{cs.algorithm}: #{cs.value}")
                end
              end
              if hp = pkg.homepage
                tag("PackageHomePage", hp)
              end
              if si = pkg.source_info
                tag_multiline("PackageSourceInfo", si)
              end
              tag("PackageLicenseConcluded", pkg.license_concluded)
              if lif = pkg.license_info_from_files
                lif.each { |l| tag("PackageLicenseInfoFromFiles", l) }
              end
              tag("PackageLicenseDeclared", pkg.license_declared)
              if lc = pkg.license_comments
                tag_multiline("PackageLicenseComments", lc)
              end
              tag_multiline("PackageCopyrightText", pkg.copyright_text)
              if s = pkg.summary
                tag_multiline("PackageSummary", s)
              end
              if d = pkg.description
                tag_multiline("PackageDescription", d)
              end
              if c = pkg.comment
                tag_multiline("PackageComment", c)
              end
              if refs = pkg.external_refs
                refs.each do |ref|
                  tag("ExternalRef", "#{ref.reference_category} #{ref.reference_type} #{ref.reference_locator}")
                  if c = ref.comment
                    tag_multiline("ExternalRefComment", c)
                  end
                end
              end
              if at = pkg.attribution_texts
                at.each { |a| tag_multiline("PackageAttributionText", a) }
              end
              if pp = pkg.primary_package_purpose
                tag("PrimaryPackagePurpose", pp.to_s)
              end
              if rd = pkg.release_date
                tag("ReleaseDate", rd)
              end
              if bd = pkg.built_date
                tag("BuiltDate", bd)
              end
              if vd = pkg.valid_until_date
                tag("ValidUntilDate", vd)
              end
              @output << "\n"
              write_files(i)
            end
          end
        end

        private def write_files(package_index : Int32?)
          if files = @files_by_package[package_index]?
            files.each do |f|
              tag("FileName", f.file_name)
              tag("SPDXID", f.spdx_id)
              if types = f.file_types
                types.each { |t| tag("FileType", t.to_s) }
              end
              if checksums = f.checksums
                checksums.each do |cs|
                  tag("FileChecksum", "#{cs.algorithm}: #{cs.value}")
                end
              end
              tag("LicenseConcluded", f.license_concluded)
              if li = f.license_info_in_files
                li.each { |l| tag("LicenseInfoInFile", l) }
              end
              tag_multiline("FileCopyrightText", f.copyright_text)
              tag_multiline("LicenseComments", f.license_comments)
              if c = f.comment
                tag_multiline("FileComment", c)
              end
              if n = f.notice_text
                tag_multiline("FileNotice", n)
              end
              if contribs = f.file_contributors
                contribs.each { |contrib| tag("FileContributor", contrib) }
              end
              if at = f.attribution_texts
                at.each { |a| tag_multiline("FileAttributionText", a) }
              end
              @output << "\n"
            end
          end
        end

        private def write_snippets
          if snippets = @doc.snippets
            snippets.each do |s|
              tag("SnippetSPDXID", s.spdx_id)
              tag("SnippetFromFileSPDXID", s.snippet_from_file)
              s.ranges.each do |r|
                if offset_start = r.start_pointer.offset
                  if offset_end = r.end_pointer.offset
                    tag("SnippetByteRange", "#{offset_start}:#{offset_end}")
                  end
                end
                if line_start = r.start_pointer.line_number
                  if line_end = r.end_pointer.line_number
                    tag("SnippetLineRange", "#{line_start}:#{line_end}")
                  end
                end
              end
              tag("SnippetLicenseConcluded", s.license_concluded)
              if li = s.license_info_in_snippets
                li.each { |l| tag("LicenseInfoInSnippet", l) }
              end
              tag_multiline("SnippetCopyrightText", s.copyright_text)
              if n = s.name
                tag("SnippetName", n)
              end
              if c = s.comment
                tag_multiline("SnippetComment", c)
              end
              if lc = s.license_comments
                tag_multiline("SnippetLicenseComments", lc)
              end
              if at = s.attribution_texts
                at.each { |a| tag_multiline("SnippetAttributionText", a) }
              end
              @output << "\n"
            end
          end
        end

        private def write_extracted_licenses
          if licenses = @doc.extracted_licensing_infos
            licenses.each do |lic|
              tag("LicenseID", lic.license_id)
              tag_multiline("ExtractedText", lic.extracted_text)
              if n = lic.name
                tag_multiline("LicenseName", n)
              end
              if refs = lic.see_alsos
                refs.each { |r| tag("LicenseCrossReference", r) }
              end
              if c = lic.comment
                tag_multiline("LicenseComment", c)
              end
              @output << "\n"
            end
          end
        end

        private def write_relationships
          rels = @doc.relationships || [] of Relationship
          # Tag-value has no `documentDescribes`; SPDX 2.3 expresses it as
          # `Relationship: SPDXRef-DOCUMENT DESCRIBES <id>` (§11). Likewise
          # for `hasFiles` entries that file placement cannot express.
          implied = (@doc.document_describes || [] of String).map { |id| {@doc.spdx_id, RelationshipType::DESCRIBES, id} }
          implied.concat(@implied_contains)
          remove_stated_relationships(implied, rels)
          implied.each { |from, type, to| tag("Relationship", "#{from} #{type} #{to}") }
          rels.each do |rel|
            tag("Relationship", "#{rel.spdx_element_id} #{rel.relationship_type} #{rel.related_spdx_element}")
            if c = rel.comment
              tag_multiline("RelationshipComment", c)
            end
          end
          @output << "\n" unless rels.empty? && implied.empty?
        end

        private def remove_stated_relationships(implied, rels)
          return if implied.empty? || rels.empty?

          # Index the smaller side. Most documents have just a few implied
          # relationships, but a long hasFiles list can reverse that ratio.
          if rels.size < implied.size
            stated = Set({String, RelationshipType, String}).new
            rels.each { |rel| stated << {rel.spdx_element_id, rel.relationship_type, rel.related_spdx_element} }
            implied.reject! { |rel| stated.includes?(rel) }
          else
            missing = implied.to_set
            rels.each do |rel|
              missing.delete({rel.spdx_element_id, rel.relationship_type, rel.related_spdx_element})
              break if missing.empty?
            end
            implied.select! { |rel| missing.includes?(rel) }
          end
        end

        private def write_annotations
          write_annotations(@doc.annotations, @doc.spdx_id)
          @doc.packages.try &.each { |e| write_annotations(e.annotations, e.spdx_id) }
          @doc.files.try &.each { |e| write_annotations(e.annotations, e.spdx_id) }
          @doc.snippets.try &.each { |e| write_annotations(e.annotations, e.spdx_id) }
        end

        # SPDXREF is mandatory per annotation (SPDX 2.3 §12.4); JSON carries it
        # implicitly through nesting, so default to the owning element's id.
        private def write_annotations(anns : Array(Annotation)?, owner_id : String)
          anns.try &.each do |ann|
            tag("Annotator", ann.annotator)
            tag("AnnotationDate", ann.annotation_date)
            tag_multiline("AnnotationComment", ann.comment)
            tag("AnnotationType", ann.annotation_type.to_s)
            tag("SPDXREF", ann.spdx_element_id || owner_id)
            @output << "\n"
          end
        end

        # Absent optional fields (e.g. licenseConcluded, SPDX 2.3 §7.13) are omitted.
        private def tag(name : String, value : Nil)
        end

        private def tag_multiline(name : String, value : Nil)
        end

        private def tag(name : String, value : String)
          if value.includes?("\n")
            raise FormatError.new("#{name} is a single-line tag-value field but its value contains a line break")
          end
          write_tag(name, value, multiline: false)
        end

        # A bare value containing `<text>` would open a text block on read
        # (tools-java looks for it anywhere on the line), so it is wrapped too.
        private def tag_multiline(name : String, value : String)
          write_tag(name, value, multiline: value.includes?('\n'))
        end

        private def write_tag(name : String, value : String, *, multiline : Bool)
          if multiline || value.includes?("<text>")
            guard_text(name, value)
            @output << name << ": <text>" << value << "</text>\n"
          else
            @output << name << ": " << value << "\n"
          end
        end

        # Tag-value has no escape mechanism inside a `<text>` block, so a value
        # containing the closing delimiter would terminate the block early and
        # let the remainder be read back as arbitrary tags. Refuse to emit it
        # rather than produce a document that says something else.
        private def guard_text(name : String, value : String)
          if value.includes?("</text>")
            raise FormatError.new("#{name} value contains '</text>', which cannot be represented in tag-value format")
          end
        end
      end
    end
  end
end
