require "./spec_helper"

describe Spdx::Expression::Parser do
  it "agrees with the full parser on standalone names, operators and suffixes" do
    ["MIT", "NONE", "NOASSERTION", "GPL-2.0+", "X.0-abc", "with", "Or+", "and", "LicenseRef-a", "LicenseRef-", "DocumentRef-x:LicenseRef-a", "NONE+", "A++", "가", "+", "", "MIT OR ISC"].each do |s|
      begin
        expected = Spdx::Expression::Parser.new(s).parse
      rescue ex : Spdx::ParseError
        expect_raises(Spdx::ParseError, ex.message) { Spdx.parse(s) }
        next
      end
      result = Spdx.parse(s)
      result.class.should eq(expected.class)
      result.to_s.should eq(expected.to_s)
    end
    expect_raises(ArgumentError) { Spdx.parse("MIT", max_bytes: -1) }
    expect_raises(Spdx::ParseError) { Spdx.parse("MIT", max_bytes: 2) }
  end
end
