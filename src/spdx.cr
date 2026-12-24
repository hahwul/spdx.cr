require "./spdx/version"
require "./spdx/error"
require "./spdx/license/license"
require "./spdx/license/exception"
require "./spdx/license/list"
require "./spdx/expression/token"
require "./spdx/expression/node"
require "./spdx/expression/parser"
require "./spdx/expression/validator"
require "./spdx/expression/formatter"
require "./spdx/document/*"
require "./spdx/format/tag_value/*"
require "./spdx/format/json/*"
require "./spdx/format/json_alias"

module Spdx
  # Pass max_bytes to limit the original expression before tokenization.
  def self.parse(expression : String, *, max_bytes : Int32? = nil) : Expression::Node
    Expression::Parser.parse(expression, max_bytes: max_bytes)
  end

  # Pass max_bytes to limit the original expression before tokenization.
  def self.valid_expression?(expression : String, *, max_bytes : Int32? = nil) : Bool
    Expression::Parser.parse(expression, max_bytes: max_bytes)
    true
  rescue ParseError
    false
  end

  # Pass max_bytes to limit the original expression before tokenization.
  def self.validate_expression(expression : String, *, max_bytes : Int32? = nil) : Expression::ValidationResult
    ast = Expression::Parser.parse(expression, max_bytes: max_bytes)
    Expression::Validator.validate(ast)
  end

  def self.find_license(id : String) : License
    LicenseList.find_license(id)
  end

  def self.license?(id : String) : Bool
    LicenseList.license?(id)
  end

  def self.find_exception(id : String) : LicenseException
    LicenseList.find_exception(id)
  end

  def self.exception?(id : String) : Bool
    LicenseList.exception?(id)
  end

  # Version of the embedded SPDX License List snapshot.
  def self.license_list_version : String
    LicenseList.version
  end
end
