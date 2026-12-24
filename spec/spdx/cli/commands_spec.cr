require "../../spec_helper"
require "../../../src/spdx/cli/commands/load_document"
require "../../../src/spdx/cli/commands/license"

describe Spdx::CLI::Commands do
  it "raises DocumentError for a path it cannot read, not IO::Error" do
    error = expect_raises(Spdx::DocumentError, /Cannot read/) do
      Spdx::CLI::Commands.load_document(Dir.tempdir)
    end
    error.cause.should be_a(IO::Error)
  end

  it "detects JSON that begins with white space" do
    path = File.tempname("spdx", ".spdx")
    File.write(path, "\n  " + File.read("spec/fixtures/example.spdx.json"))
    begin
      Spdx::CLI::Commands.load_document(path).name.should eq(Spdx::Format::Json::Parser.parse_file("spec/fixtures/example.spdx.json").name)
    ensure
      File.delete(path)
    end
  end

  it "applies --osi and --fsf together" do
    both = Spdx::CLI::Commands::License.filter(osi_only: true, fsf_only: true)
    both.should_not be_empty
    both.all? { |l| l.osi_approved? && l.fsf_libre? && !l.deprecated? }.should be_true
    both.size.should be < Spdx::CLI::Commands::License.filter(osi_only: true).size
  end
end

describe "SPDX CLI input with a UTF-8 BOM" do
  it "detects JSON in a file without a JSON extension" do
    path = File.tempname("spdx", ".spdx")
    original = File.read("spec/fixtures/example.spdx.json")
    File.write(path, "\uFEFF" + original)
    begin
      Spdx::CLI::Commands.load_document(path).name.should eq(Spdx::Format::Json::Parser.parse(original).name)
    ensure
      File.delete(path)
    end
  end
end

describe "SPDX library input with a UTF-8 BOM" do
  it "parses UTF-8 BOMs through both format parsers" do
    original = File.read("spec/fixtures/example.spdx.json")
    document = Spdx::Format::Json::Parser.parse("\uFEFF" + original)
    tag_value = Spdx::Format::TagValue::Generator.generate(document)
    reparsed = Spdx::Format::TagValue::Parser.parse("\uFEFF" + tag_value)
    reparsed.name.should eq(document.name)
    reparsed.spdx_version.should eq(document.spdx_version)
  end
end

describe "Automatic SPDX format detection" do
  it "counts the BOM before detection and supports exact byte limits" do
    raw = "\uFEFF" + File.read("spec/fixtures/example.spdx.json")
    file = File.tempfile("spdx") { |io| io << raw }
    begin
      doc = Spdx::Format.parse_file(file.path, max_bytes: raw.bytesize)
      doc.name.should eq(Spdx::CLI::Commands.load_document(file.path).name)
      expect_raises(Spdx::FormatError, /exceeds/) do
        Spdx::CLI::Commands.load_document(file.path, max_bytes: raw.bytesize - 1)
      end
      File.write(file.path, Spdx::Format::TagValue::Generator.generate(doc))
      Spdx::Format.parse_file(file.path, max_bytes: File.size(file.path).to_i).name.should eq(doc.name)
    ensure
      file.delete
    end
  end
end
