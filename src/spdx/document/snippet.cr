require "json"

module Spdx
  class Snippet
    include JSON::Serializable

    @[JSON::Field(key: "SPDXID")]
    property spdx_id : String

    @[JSON::Field(key: "snippetFromFile")]
    property snippet_from_file : String

    @[JSON::Field(key: "ranges", ignore_serialize: true)]
    property ranges : Array(SnippetRange)

    @[JSON::Field(key: "licenseConcluded", emit_null: false)]
    property license_concluded : String?

    @[JSON::Field(key: "copyrightText", emit_null: false)]
    property copyright_text : String?

    @[JSON::Field(key: "licenseInfoInSnippets", emit_null: false)]
    property license_info_in_snippets : Array(String)?

    @[JSON::Field(key: "name", emit_null: false)]
    property name : String?

    @[JSON::Field(key: "comment", emit_null: false)]
    property comment : String?

    @[JSON::Field(key: "licenseComments", emit_null: false)]
    property license_comments : String?

    @[JSON::Field(key: "attributionTexts", emit_null: false)]
    property attribution_texts : Array(String)?

    @[JSON::Field(key: "annotations", emit_null: false)]
    property annotations : Array(Annotation)?

    def initialize(@spdx_id : String, @snippet_from_file : String,
                   @ranges : Array(SnippetRange), @license_concluded : String? = nil,
                   @copyright_text : String? = nil)
    end

    # SPDX 2.3 requires a file reference on both pointers. Older JSON
    # producers often provide only snippetFromFile. Resolve this at write
    # time so shared pointers and later edits retain their original values.
    protected def on_to_json(json : JSON::Builder)
      json.field "ranges" do
        json.array do
          ranges.each do |range|
            json.object do
              json.field "startPointer", referenced(range.start_pointer)
              json.field "endPointer", referenced(range.end_pointer)
            end
          end
        end
      end
    end

    private def referenced(pointer : RangePointer) : RangePointer
      return pointer if pointer.reference
      pointer.dup.tap { |copy| copy.reference = snippet_from_file }
    end
  end

  class SnippetRange
    include JSON::Serializable

    @[JSON::Field(key: "startPointer")]
    property start_pointer : RangePointer

    @[JSON::Field(key: "endPointer")]
    property end_pointer : RangePointer

    def initialize(@start_pointer : RangePointer, @end_pointer : RangePointer)
    end
  end

  class RangePointer
    include JSON::Serializable

    @[JSON::Field(key: "reference", emit_null: false)]
    property reference : String?

    @[JSON::Field(key: "offset", emit_null: false)]
    property offset : Int32?

    @[JSON::Field(key: "lineNumber", emit_null: false)]
    property line_number : Int32?

    def initialize(@reference : String? = nil, @offset : Int32? = nil,
                   @line_number : Int32? = nil)
    end
  end
end
