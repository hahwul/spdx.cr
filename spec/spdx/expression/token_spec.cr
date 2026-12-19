require "../../spec_helper"

describe Spdx::Expression::Tokenizer do
  it "keeps character offsets across multi-byte words and repeated tokenization" do
    tokenizer = Spdx::Expression::Tokenizer.new("é한+ OR MIT")
    2.times do
      tokens = tokenizer.tokenize
      tokens.map(&.value).should eq(["é한", "+", "OR", "MIT", ""])
      tokens.map(&.position).should eq([0, 2, 4, 7, 10])
    end
    Spdx::Expression::Tokenizer.new(String.new(Bytes[0xff])).tokenize.first.value.should eq("�")
  end

  it "tokenizes a simple license" do
    tokens = Spdx::Expression::Tokenizer.new("MIT").tokenize
    tokens.size.should eq(2) # MIT + EOF
    tokens[0].type.should eq(Spdx::Expression::TokenType::LicenseId)
    tokens[0].value.should eq("MIT")
  end

  it "tokenizes AND expression" do
    tokens = Spdx::Expression::Tokenizer.new("MIT AND Apache-2.0").tokenize
    tokens.size.should eq(4) # MIT AND Apache-2.0 EOF
    tokens[0].type.should eq(Spdx::Expression::TokenType::LicenseId)
    tokens[1].type.should eq(Spdx::Expression::TokenType::And)
    tokens[2].type.should eq(Spdx::Expression::TokenType::LicenseId)
  end

  it "tokenizes OR expression" do
    tokens = Spdx::Expression::Tokenizer.new("MIT OR GPL-2.0-only").tokenize
    tokens[1].type.should eq(Spdx::Expression::TokenType::Or)
  end

  it "tokenizes WITH expression" do
    tokens = Spdx::Expression::Tokenizer.new("GPL-2.0-only WITH Classpath-exception-2.0").tokenize
    tokens[1].type.should eq(Spdx::Expression::TokenType::With)
  end

  it "tokenizes or-later (+)" do
    tokens = Spdx::Expression::Tokenizer.new("GPL-2.0+").tokenize
    tokens[0].type.should eq(Spdx::Expression::TokenType::LicenseId)
    tokens[1].type.should eq(Spdx::Expression::TokenType::Plus)
  end

  it "tokenizes parentheses" do
    tokens = Spdx::Expression::Tokenizer.new("(MIT OR Apache-2.0)").tokenize
    tokens[0].type.should eq(Spdx::Expression::TokenType::LParen)
    tokens[4].type.should eq(Spdx::Expression::TokenType::RParen)
  end

  it "tokenizes LicenseRef" do
    tokens = Spdx::Expression::Tokenizer.new("LicenseRef-custom-1").tokenize
    tokens[0].type.should eq(Spdx::Expression::TokenType::LicenseRef)
    tokens[0].value.should eq("LicenseRef-custom-1")
  end

  it "tokenizes DocumentRef" do
    tokens = Spdx::Expression::Tokenizer.new("DocumentRef-ext1:LicenseRef-custom-1").tokenize
    tokens[0].type.should eq(Spdx::Expression::TokenType::DocumentRef)
    tokens[1].type.should eq(Spdx::Expression::TokenType::Colon)
    tokens[2].type.should eq(Spdx::Expression::TokenType::LicenseRef)
  end

  it "keeps mixed-case operators canonical and returns independent token arrays" do
    tokenizer = Spdx::Expression::Tokenizer.new("MIT+ aNd X oR Y WiTh Z")
    first = tokenizer.tokenize
    second = tokenizer.tokenize
    first.clear
    second.map(&.value).should eq(["MIT", "+", "AND", "X", "OR", "Y", "WITH", "Z", ""])
    second.map(&.position).should eq([0, 3, 5, 9, 11, 14, 16, 21, 22])
  end

  it "handles case-insensitive operators" do
    tokens = Spdx::Expression::Tokenizer.new("MIT and Apache-2.0").tokenize
    tokens[1].type.should eq(Spdx::Expression::TokenType::And)
  end

  it "matches whole operators and preserves Unicode casing at byte boundaries" do
    tokens = Spdx::Expression::Tokenizer.new("ORx AnD1 WiThZ wıth é aNd").tokenize
    tokens.map(&.value).should eq(["ORx", "AnD1", "WiThZ", "WITH", "é", "AND", ""])
    tokens.map(&.position).should eq([0, 4, 9, 15, 20, 22, 25])
    tokens[3].type.with?.should be_true
  end
end
