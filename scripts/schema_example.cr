require "../src/spdx"

puts Spdx::Format::Json::Parser.parse_file("spec/fixtures/example.spdx.json").to_json
