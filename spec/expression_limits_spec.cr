require "./spec_helper"

describe "SPDX expression limits" do
  it "uses the raw byte count consistently for parsing and validation" do
    Spdx.parse("MIT", max_bytes: 3).to_s.should eq("MIT")
    Spdx.valid_expression?("MIT ", max_bytes: 3).should be_false
    expect_raises(Spdx::ParseError, /exceeds/) { Spdx.validate_expression("MIT", max_bytes: 2) }
    expect_raises(ArgumentError) { Spdx::Expression::Parser.new("MIT", max_bytes: -1) }
  end
end
