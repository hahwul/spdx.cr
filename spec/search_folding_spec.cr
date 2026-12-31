require "./spec_helper"

describe Spdx::LicenseList do
  it "matches case-folded ID and name substrings in embedded order" do
    list = Spdx::LicenseList
    ["", "mIt", "GPL-2", "Z", "ß", "é", "Common Development and Distribution License", "-"].each do |query|
      q = query.downcase
      list.search(query).should eq(list.licenses.select { |lic| lic.id.downcase.includes?(q) || lic.name.downcase.includes?(q) })
      list.search_exceptions(query).should eq(list.exceptions.select { |exc| exc.id.downcase.includes?(q) || exc.name.downcase.includes?(q) })
    end
  end
end
