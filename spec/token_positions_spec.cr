require "./spec_helper"

describe Spdx::Expression::Tokenizer do
  it "keeps character positions after ASCII prefixes, Unicode and suffixes" do
    lexer = Spdx::Expression::Tokenizer.new("abcé字+ OR MIT")
    tokens = lexer.tokenize
    tokens.map(&.value).should eq(["abcé字", "+", "OR", "MIT", ""])
    tokens.map(&.position).should eq([0, 5, 7, 10, 13])
    lexer.tokenize.should eq(tokens)
  end
end
