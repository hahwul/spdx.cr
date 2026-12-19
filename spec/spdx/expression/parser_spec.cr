require "../../spec_helper"

describe Spdx::Expression::Parser do
  it "parses a simple license" do
    node = Spdx::Expression::Parser.parse("MIT")
    node.should be_a(Spdx::Expression::LicenseNode)
    node.as(Spdx::Expression::LicenseNode).id.should eq("MIT")
  end

  it "parses or-later" do
    node = Spdx::Expression::Parser.parse("GPL-2.0+")
    node.should be_a(Spdx::Expression::LicenseNode)
    node.as(Spdx::Expression::LicenseNode).or_later?.should be_true
  end

  it "parses AND expression" do
    node = Spdx::Expression::Parser.parse("MIT AND Apache-2.0")
    node.should be_a(Spdx::Expression::CompoundNode)
    compound = node.as(Spdx::Expression::CompoundNode)
    compound.operator.should eq(Spdx::Expression::CompoundNode::Operator::AND)
    compound.left.to_s.should eq("MIT")
    compound.right.to_s.should eq("Apache-2.0")
  end

  it "parses OR expression" do
    node = Spdx::Expression::Parser.parse("MIT OR Apache-2.0")
    node.should be_a(Spdx::Expression::CompoundNode)
    compound = node.as(Spdx::Expression::CompoundNode)
    compound.operator.should eq(Spdx::Expression::CompoundNode::Operator::OR)
  end

  it "parses WITH expression" do
    node = Spdx::Expression::Parser.parse("GPL-2.0-only WITH Classpath-exception-2.0")
    node.should be_a(Spdx::Expression::WithExceptionNode)
    with_node = node.as(Spdx::Expression::WithExceptionNode)
    with_node.exception.should eq("Classpath-exception-2.0")
  end

  it "respects operator precedence: AND binds tighter than OR" do
    node = Spdx::Expression::Parser.parse("MIT OR Apache-2.0 AND GPL-2.0-only")
    node.should be_a(Spdx::Expression::CompoundNode)
    compound = node.as(Spdx::Expression::CompoundNode)
    compound.operator.should eq(Spdx::Expression::CompoundNode::Operator::OR)
    compound.left.to_s.should eq("MIT")
    compound.right.should be_a(Spdx::Expression::CompoundNode)
  end

  it "handles parentheses" do
    node = Spdx::Expression::Parser.parse("(MIT OR Apache-2.0) AND GPL-2.0-only")
    compound = node.as(Spdx::Expression::CompoundNode)
    compound.operator.should eq(Spdx::Expression::CompoundNode::Operator::AND)
    compound.left.should be_a(Spdx::Expression::CompoundNode)
    compound.right.to_s.should eq("GPL-2.0-only")
  end

  it "parses LicenseRef" do
    node = Spdx::Expression::Parser.parse("LicenseRef-custom-1")
    node.should be_a(Spdx::Expression::LicenseRefNode)
    node.as(Spdx::Expression::LicenseRefNode).license_ref.should eq("LicenseRef-custom-1")
  end

  it "parses DocumentRef:LicenseRef" do
    node = Spdx::Expression::Parser.parse("DocumentRef-ext1:LicenseRef-custom-1")
    node.should be_a(Spdx::Expression::LicenseRefNode)
    ref = node.as(Spdx::Expression::LicenseRefNode)
    ref.document_ref.should eq("DocumentRef-ext1")
    ref.license_ref.should eq("LicenseRef-custom-1")
  end

  it "parses complex nested expressions" do
    expr = "(MIT OR Apache-2.0) AND (GPL-2.0-only WITH Classpath-exception-2.0 OR BSD-3-Clause)"
    node = Spdx::Expression::Parser.parse(expr)
    node.should be_a(Spdx::Expression::CompoundNode)
  end

  it "raises on empty expression" do
    expect_raises(Spdx::ParseError) do
      Spdx::Expression::Parser.parse("")
    end
  end

  it "raises on invalid expression" do
    expect_raises(Spdx::ParseError) do
      Spdx::Expression::Parser.parse("AND")
    end
  end

  it "raises on unbalanced parentheses" do
    expect_raises(Spdx::ParseError) do
      Spdx::Expression::Parser.parse("(MIT AND Apache-2.0")
    end
  end

  it "raises on missing operand" do
    expect_raises(Spdx::ParseError) do
      Spdx::Expression::Parser.parse("MIT AND")
    end
  end

  it "raises on excessive parenthesis nesting instead of overflowing the stack" do
    # Without a depth cap this exhausts the call stack as parse_or →
    # parse_and → parse_with → parse_primary → parse_or recurses on each
    # nested '('.
    nesting = 10_000
    expr = ("(" * nesting) + "MIT" + (")" * nesting)
    expect_raises(Spdx::ParseError, /maximum depth/) do
      Spdx::Expression::Parser.parse(expr)
    end
  end

  it "stops at the depth limit before tokenizing a malformed suffix" do
    prefix = "(" * (Spdx::Expression::Parser::MAX_DEPTH + 2)
    expect_raises(Spdx::ParseError, /maximum depth/) do
      Spdx::Expression::Parser.parse(prefix + "MIT AND MIT +")
    end
  end

  it "still parses expressions just under the depth cap" do
    nesting = Spdx::Expression::Parser::MAX_DEPTH - 1
    expr = ("(" * nesting) + "MIT" + (")" * nesting)
    Spdx::Expression::Parser.parse(expr).should_not be_nil
  end

  it "parses '+' only when adjacent to the license id" do
    node = Spdx::Expression::Parser.parse("MIT+")
    node.as(Spdx::Expression::LicenseNode).or_later?.should be_true
  end

  it "rejects '+' separated from the license id by whitespace" do
    expect_raises(Spdx::ParseError, /must immediately follow/) do
      Spdx::Expression::Parser.parse("MIT +")
    end
  end

  it "rejects an operator glued to '+' (D.1 requires white space around operators)" do
    {"MIT+AND BSD-3-Clause", "MIT+OR BSD-3-Clause", "GPL-2.0+WITH Classpath-exception-2.0"}.each do |expr|
      expect_raises(Spdx::ParseError, /must be followed by white space/) do
        Spdx::Expression::Parser.parse(expr)
      end
    end
    Spdx::Expression::Parser.parse("(MIT+)").to_s.should eq("MIT+")
  end

  it "rejects a standalone '+'" do
    expect_raises(Spdx::ParseError) do
      Spdx::Expression::Parser.parse("+")
    end
  end

  it "rejects WITH applied to a parenthesized expression" do
    # The ABNF only allows `simple-expression "WITH" license-exception-id`;
    # a parenthesized group is a compound-expression.
    expect_raises(Spdx::ParseError, /may only follow a simple license expression/) do
      Spdx::Expression::Parser.parse("(MIT OR Apache-2.0) WITH Classpath-exception-2.0")
    end
  end

  it "rejects WITH applied to a redundantly parenthesized simple expression" do
    expect_raises(Spdx::ParseError, /may only follow a simple license expression/) do
      Spdx::Expression::Parser.parse("(GPL-2.0-only) WITH Classpath-exception-2.0")
    end
  end

  it "still allows WITH after a parenthesized group elsewhere in the expression" do
    node = Spdx::Expression::Parser.parse("(MIT OR Apache-2.0) AND GPL-2.0-only WITH Classpath-exception-2.0")
    node.as(Spdx::Expression::CompoundNode).right.should be_a(Spdx::Expression::WithExceptionNode)
  end

  it "parses NONE as a reserved value" do
    node = Spdx::Expression::Parser.parse("NONE")
    node.should be_a(Spdx::Expression::ReservedNode)
    node.as(Spdx::Expression::ReservedNode).none?.should be_true
    node.to_s.should eq("NONE")
  end

  it "parses NOASSERTION as a reserved value" do
    node = Spdx::Expression::Parser.parse("NOASSERTION")
    node.should be_a(Spdx::Expression::ReservedNode)
    node.as(Spdx::Expression::ReservedNode).noassertion?.should be_true
  end

  it "rejects NONE combined with other licenses" do
    expect_raises(Spdx::ParseError, /cannot be combined/) do
      Spdx::Expression::Parser.parse("MIT AND NONE")
    end
  end

  # SPDX 2.3 D.1: `"DocumentRef-"(idstring)":""LicenseRef-"(idstring)` is one
  # ABNF concatenation, so no white space may surround the ':'.
  it "rejects white space around the DocumentRef ':' separator" do
    ["DocumentRef-a :LicenseRef-b", "DocumentRef-a: LicenseRef-b", "DocumentRef-a : LicenseRef-b"].each do |expr|
      expect_raises(Spdx::ParseError, /immediately after/) { Spdx::Expression::Parser.parse(expr) }
    end
  end

  # Annex D: idstring = 1*(ALPHA / DIGIT / "-" / ".").
  it "rejects an empty or malformed LicenseRef/DocumentRef idstring" do
    {
      "LicenseRef-"                          => /Malformed LicenseRef: LicenseRef- /,
      "LicenseRef-bad_ref"                   => /Malformed LicenseRef/,
      "LicenseRef-\u00e9"                    => /Malformed LicenseRef/,
      "MIT OR LicenseRef-"                   => /Malformed LicenseRef/,
      "DocumentRef-:LicenseRef-a"            => /Malformed DocumentRef: DocumentRef- /,
      "DocumentRef-bad_ref:LicenseRef-a"     => /Malformed DocumentRef/,
      "DocumentRef-a:LicenseRef-"            => /Malformed LicenseRef/,
      "DocumentRef-a:LicenseRef-x_y AND MIT" => /Malformed LicenseRef/,
    }.each do |expr, message|
      expect_raises(Spdx::ParseError, message) { Spdx::Expression::Parser.parse(expr) }
      Spdx.valid_expression?(expr).should be_false
    end
    Spdx.valid_expression?("DocumentRef-a.1:LicenseRef-b-2.x").should be_true
  end

  it "raises ParseError on malformed UTF-8" do
    expect_raises(Spdx::ParseError, /UTF-8/) do
      Spdx::Expression::Parser.parse(String.new(Bytes[0x4c, 0x69, 0x63, 0x65, 0x6e, 0x73, 0x65, 0x52, 0x65, 0x66, 0x2d, 0xff]))
    end
  end

  it "tokenizes long non-ASCII input in linear time" do
    input = "\u00e9" + " AND MIT" * 10_000
    elapsed = Time.measure { Spdx::Expression::Parser.parse(input) }
    elapsed.should be < 2.seconds # quadratic String#[] took seconds here
  end

  it "caps the AND/OR chain length so walking the AST cannot overflow the stack" do
    max = Spdx::Expression::Parser::MAX_OPERATORS
    ok = Spdx::Expression::Parser.parse("MIT" + " AND MIT" * max)
    Spdx::Expression::Validator.validate(ok).valid?.should be_true
    expect_raises(Spdx::ParseError, /more than #{max}/) do
      Spdx::Expression::Parser.parse("MIT" + " AND MIT" * (max + 1))
    end
  end
end
