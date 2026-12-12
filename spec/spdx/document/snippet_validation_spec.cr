require "../../spec_helper"

private def snippet_document
  Spdx::Format::Json::Parser.parse_file("spec/fixtures/example.spdx.json")
end

describe "SPDX 2.3 snippet validation" do
  it "requires a local file ID, not a package, sentinel or missing element" do
    doc = snippet_document
    snippet = doc.snippets.not_nil!.first
    {doc.packages.not_nil!.first.spdx_id, "NONE", "NOASSERTION", "SPDXRef-Missing"}.each do |id|
      snippet.snippet_from_file = id
      doc.validate.any?(&.starts_with?("snippets[0].snippetFromFile")).should be_true
    end
  end

  it "accepts a declared external file and rejects missing or incomplete references" do
    doc = snippet_document
    snippet = doc.snippets.not_nil!.first
    snippet.snippet_from_file = "DocumentRef-ext:SPDXRef-File"
    doc.valid?.should be_false
    doc.external_document_refs = [
      Spdx::ExternalDocumentRef.new("DocumentRef-ext", "https://example.org/ext",
        Spdx::Checksum.new(Spdx::ChecksumAlgorithm::SHA1, "0" * 40)),
    ]
    doc.validate.should be_empty
    snippet.snippet_from_file = "DocumentRef-ext:"
    doc.valid?.should be_false
  end

  it "checks explicit references on both pointers while allowing legacy omissions" do
    doc = snippet_document
    range = doc.snippets.not_nil!.first.ranges.first
    doc.valid?.should be_true
    range.start_pointer.reference = "SPDXRef-other"
    range.end_pointer.reference = ""
    errors = doc.validate
    %w[startPointer endPointer].each do |name|
      errors.any?(&.starts_with?("snippets[0].ranges[0].#{name}.reference")).should be_true
    end
  end

  it "requires one inclusive byte range and at most one line range" do
    doc = snippet_document
    snippet = doc.snippets.not_nil!.first
    bytes, lines = snippet.ranges
    bytes.start_pointer.offset = bytes.end_pointer.offset = 1
    lines.start_pointer.line_number = lines.end_pointer.line_number = 1
    doc.validate.should be_empty
    snippet.ranges = [bytes]
    doc.validate.should be_empty
    [[lines], [bytes, bytes], [bytes, lines, lines]].each do |ranges|
      snippet.ranges = ranges
      doc.valid?.should be_false
    end
  end

  it "rejects incomplete, nonpositive and reversed ranges without reordering them" do
    doc = snippet_document
    bytes, lines = doc.snippets.not_nil!.first.ranges
    {nil, -1, 0, 501}.each do |start|
      bytes.start_pointer.offset = start
      doc.valid?.should be_false
    end
    bytes.start_pointer.offset = 100
    {nil, -1, 0, 4}.each do |finish|
      lines.end_pointer.line_number = finish
      doc.valid?.should be_false
    end
    lines.end_pointer.line_number = 25
    lines.start_pointer.offset = 1
    doc.valid?.should be_false
  end
end
