require "../../../spec_helper"

private def minimal_document
  Spdx::SpdxDocument.new(
    spdx_version: "SPDX-2.3",
    data_license: "CC0-1.0",
    spdx_id: "SPDXRef-DOCUMENT",
    name: "Example",
    document_namespace: "https://example.org/example",
    creation_info: Spdx::CreationInfo.new(
      created: "2024-01-01T00:00:00Z",
      creators: ["Tool: example"]
    )
  )
end

private def package_with(copyright : String = "Copyright 2024 ExampleOrg")
  Spdx::Package.new(
    spdx_id: "SPDXRef-Package",
    name: "Example Package",
    download_location: "NOASSERTION",
    license_concluded: "MIT",
    license_declared: "MIT",
    copyright_text: copyright
  )
end

describe Spdx::Format::TagValue::Generator do
  it "emits FilesAnalyzed when it is false" do
    doc = minimal_document
    doc.packages = [package_with.tap(&.files_analyzed=(false))]

    output = Spdx::Format::TagValue::Generator.generate(doc)
    output.should contain("FilesAnalyzed: false")

    # An omitted FilesAnalyzed defaults to true (SPDX 2.3 §7.8), so dropping
    # the `false` would silently flip the package's meaning.
    reparsed = Spdx::Format::TagValue::Parser.parse(output)
    reparsed.packages.not_nil![0].files_analyzed.should be_false
  end

  it "wraps a multi-line copyright text in a <text> block" do
    doc = minimal_document
    doc.packages = [
      package_with("Copyright 2024 A\nCopyright 2025 B").tap(&.files_analyzed=(false)),
    ]

    output = Spdx::Format::TagValue::Generator.generate(doc)
    output.should contain("PackageCopyrightText: <text>Copyright 2024 A\nCopyright 2025 B</text>")

    reparsed = Spdx::Format::TagValue::Parser.parse(output)
    reparsed.packages.not_nil![0].copyright_text.should eq("Copyright 2024 A\nCopyright 2025 B")
  end

  it "wraps a multi-line file copyright text in a <text> block" do
    doc = minimal_document
    file = Spdx::FileInfo.new(
      spdx_id: "SPDXRef-File1",
      file_name: "./main.cr",
      license_concluded: "MIT",
      copyright_text: "Copyright 2024 A\nCopyright 2025 B"
    )
    doc.files = [file]

    reparsed = Spdx::Format::TagValue::Parser.parse(
      Spdx::Format::TagValue::Generator.generate(doc)
    )
    reparsed.files.not_nil![0].copyright_text.should eq("Copyright 2024 A\nCopyright 2025 B")
  end

  it "wraps a multi-line snippet copyright text in a <text> block" do
    doc = minimal_document
    doc.snippets = [
      Spdx::Snippet.new(
        spdx_id: "SPDXRef-Snippet1",
        snippet_from_file: "SPDXRef-File1",
        ranges: [] of Spdx::SnippetRange,
        license_concluded: "MIT",
        copyright_text: "Copyright 2024 A\nCopyright 2025 B"
      ),
    ]

    reparsed = Spdx::Format::TagValue::Parser.parse(
      Spdx::Format::TagValue::Generator.generate(doc)
    )
    reparsed.snippets.not_nil![0].copyright_text.should eq("Copyright 2024 A\nCopyright 2025 B")
  end

  it "writes the checksum of an ExternalDocumentRef in the canonical spaced form" do
    doc = minimal_document
    doc.external_document_refs = [
      Spdx::ExternalDocumentRef.new(
        external_document_id: "DocumentRef-ext1",
        spdx_document: "https://example.org/ext1",
        checksum: Spdx::Checksum.new(Spdx::ChecksumAlgorithm::SHA1, "da39a3ee5e6b4b0d3255bfef95601890afd80709")
      ),
    ]

    output = Spdx::Format::TagValue::Generator.generate(doc)
    output.should contain(
      "ExternalDocumentRef: DocumentRef-ext1 https://example.org/ext1 SHA1: da39a3ee5e6b4b0d3255bfef95601890afd80709"
    )
  end

  it "refuses to emit a text value that closes its own <text> block" do
    doc = minimal_document
    doc.comment = "hello\n</text>\nDocumentName: Injected"

    expect_raises(Spdx::FormatError, /cannot be represented in tag-value format/) do
      Spdx::Format::TagValue::Generator.generate(doc)
    end
  end

  it "refuses to emit a line break in a single-line field" do
    doc = minimal_document
    doc.packages = [
      package_with.tap(&.name=("Evil\nSPDXID: SPDXRef-Injected")).tap(&.files_analyzed=(false)),
    ]

    expect_raises(Spdx::FormatError, /single-line tag-value field/) do
      Spdx::Format::TagValue::Generator.generate(doc)
    end
  end

  it "keeps unmatched implied relationships before the explicit relationships" do
    doc = minimal_document
    doc.document_describes = %w[SPDXRef-A SPDXRef-B SPDXRef-C]
    doc.relationships = [
      Spdx::Relationship.new("SPDXRef-A", Spdx::RelationshipType::DEPENDS_ON, "SPDXRef-B"),
      Spdx::Relationship.new(doc.spdx_id, Spdx::RelationshipType::DESCRIBES, "SPDXRef-B"),
    ]
    output = Spdx::Format::TagValue::Generator.generate(doc)
    output.lines.select(&.starts_with?("Relationship:")).should eq([
      "Relationship: SPDXRef-DOCUMENT DESCRIBES SPDXRef-A",
      "Relationship: SPDXRef-DOCUMENT DESCRIBES SPDXRef-C",
      "Relationship: SPDXRef-A DEPENDS_ON SPDXRef-B",
      "Relationship: SPDXRef-DOCUMENT DESCRIBES SPDXRef-B",
    ])

    doc.document_describes = %w[SPDXRef-B SPDXRef-C]
    smaller = Spdx::Format::TagValue::Generator.generate(doc)
    smaller.scan("DESCRIBES SPDXRef-B").size.should eq(1)
    smaller.should contain("DESCRIBES SPDXRef-C")
  end

  it "writes documentDescribes as DESCRIBES relationships (tag-value has no such tag)" do
    doc = minimal_document
    doc.packages = [package_with]
    doc.document_describes = ["SPDXRef-Package"]

    output = Spdx::Format::TagValue::Generator.generate(doc)
    output.should_not contain("DocumentDescribes")
    output.scan("Relationship: SPDXRef-DOCUMENT DESCRIBES SPDXRef-Package").size.should eq(1)
    Spdx::Format::TagValue::Parser.parse(output).validate.should be_empty

    # no duplicate when the relationship is already present
    doc.relationships = [Spdx::Relationship.new("SPDXRef-DOCUMENT", Spdx::RelationshipType::DESCRIBES, "SPDXRef-Package")]
    Spdx::Format::TagValue::Generator.generate(doc).scan("DESCRIBES").size.should eq(1)
  end

  it "writes each package's hasFiles right after it and other files before all packages" do
    doc = minimal_document
    sha1 = [Spdx::Checksum.new(Spdx::ChecksumAlgorithm::SHA1, "da39a3ee5e6b4b0d3255bfef95601890afd80709")]
    doc.files = %w[SPDXRef-A SPDXRef-Loose SPDXRef-B].map do |id|
      Spdx::FileInfo.new(spdx_id: id, file_name: "./#{id}").tap(&.checksums=(sha1))
    end
    p1 = package_with.tap(&.has_files=(["SPDXRef-A", "SPDXRef-B"]))
    p2 = Spdx::Package.new(spdx_id: "SPDXRef-P2", name: "p2", download_location: "NOASSERTION")
    p2.has_files = ["SPDXRef-A", "DocumentRef-x:SPDXRef-Ext"]
    doc.packages = [p1, p2]
    doc.document_describes = ["SPDXRef-Package"]

    output = Spdx::Format::TagValue::Generator.generate(doc)
    order = output.scan(/^(?:PackageName|FileName): ([^\n]+)/m).map(&.[1])
    order.should eq(["./SPDXRef-Loose", "Example Package", "./SPDXRef-A", "./SPDXRef-B", "p2"])
    output.should contain("Relationship: SPDXRef-P2 CONTAINS SPDXRef-A")
    output.should contain("Relationship: SPDXRef-P2 CONTAINS DocumentRef-x:SPDXRef-Ext")

    reparsed = Spdx::Format::TagValue::Parser.parse(output)
    reparsed.packages.not_nil!.map(&.has_files).should eq([["SPDXRef-A", "SPDXRef-B"], nil])
  end

  it "deduplicates external file references separately for each package" do
    doc = minimal_document
    packages = %w[SPDXRef-A SPDXRef-B].map do |id|
      pkg = Spdx::Package.new(spdx_id: id, name: id, download_location: "NOASSERTION")
      pkg.has_files = ["DocumentRef-x:SPDXRef-F", "DocumentRef-x:SPDXRef-F"]
      pkg
    end
    doc.packages = packages
    output = Spdx::Format::TagValue::Generator.generate(doc)
    packages.each do |pkg|
      output.scan("Relationship: #{pkg.spdx_id} CONTAINS DocumentRef-x:SPDXRef-F").size.should eq(1)
    end
  end

  it "omits absent licenseConcluded, licenseDeclared and copyrightText" do
    doc = minimal_document
    doc.packages = [Spdx::Package.new(spdx_id: "SPDXRef-Package", name: "p", download_location: "NOASSERTION")]
    output = Spdx::Format::TagValue::Generator.generate(doc)
    output.should_not contain("PackageLicenseConcluded")
    output.should_not contain("PackageCopyrightText")
  end

  it "round-trips text whose first line is empty" do
    doc = minimal_document
    doc.comment = "\nsecond line"
    reparsed = Spdx::Format::TagValue::Parser.parse(Spdx::Format::TagValue::Generator.generate(doc))
    reparsed.comment.should eq("\nsecond line")
  end

  it "wraps a single-line value containing <text> so it cannot open a text block" do
    doc = minimal_document
    doc.comment = "<text> is the delimiter"
    doc.packages = [package_with.tap(&.name=("<text>pkg"))]
    output = Spdx::Format::TagValue::Generator.generate(doc)
    output.should contain("DocumentComment: <text><text> is the delimiter</text>")
    reparsed = Spdx::Format::TagValue::Parser.parse(output)
    reparsed.comment.should eq("<text> is the delimiter")
    reparsed.packages.not_nil![0].name.should eq("<text>pkg")
    reparsed.packages.not_nil![0].download_location.should eq(doc.packages.not_nil![0].download_location)
  end
end
