require "../../spec_helper"
require "../../../src/spdx/cli/document_options"

describe Spdx::CLI::DocumentOptions do
  it "keeps the input path distinct from flags and their values" do
    args = ["-f", "tv", "--max-bytes=0", "--", "-input"]
    options = Spdx::CLI::DocumentOptions.parse(args, convert: true)
    options.file.should eq("-input")
    options.format.should eq("tv")
    options.max_bytes.should eq(0)
    args.size.should eq(5)
    Spdx::CLI::DocumentOptions.parse(["file", "--format=JSON"], convert: true).file.should eq("file")
  end

  it "rejects ambiguous, incomplete and unknown arguments" do
    { %w[a b], %w[a --unknown], %w[a --max-bytes=2 --max-bytes=4], %w[a --max-bytes=-1] }.each do |args|
      expect_raises(ArgumentError) { Spdx::CLI::DocumentOptions.parse(args, convert: false) }
    end
    { %w[a -f], %w[a -f html], %w[a -f tv --format=json], %w[a --format --max-bytes=3], %w[a b -f tv] }.each do |args|
      expect_raises(ArgumentError) { Spdx::CLI::DocumentOptions.parse(args, convert: true) }
    end
  end
end
