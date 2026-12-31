module Spdx
  module Expression
    enum TokenType
      LicenseId
      LicenseRef
      DocumentRef
      And
      Or
      With
      Plus
      LParen
      RParen
      Colon
      EOF
    end

    struct Token
      getter type : TokenType
      getter value : String
      getter position : Int32

      def initialize(@type : TokenType, @value : String, @position : Int32)
      end
    end

    class Tokenizer
      # Slice by byte offset while tracking character positions for errors.
      @reader : Char::Reader
      @pos : Int32 = 0
      @pending_plus = false

      def initialize(input : String)
        @reader = Char::Reader.new(input)
      end

      def tokenize : Array(Token)
        @reader.pos = 0
        @pos = 0
        @pending_plus = false
        tokens = [] of Token
        loop do
          token = next_token
          tokens << token
          break if token.type.eof?
        end
        tokens
      end

      # :nodoc:
      # The parser only needs one token of lookahead. Keep the suffix
      # separate so the public token stream still includes Plus tokens.
      def next_token : Token
        if @pending_plus
          @pending_plus = false
          return Token.new(TokenType::Plus, "+", @pos - 1)
        end

        skip_whitespace
        return Token.new(TokenType::EOF, "", @pos) unless @reader.has_next?

        start = @pos
        case @reader.current_char
        when '('
          advance
          Token.new(TokenType::LParen, "(", start)
        when ')'
          advance
          Token.new(TokenType::RParen, ")", start)
        when '+'
          # An adjacent suffix would already have been consumed in read_word.
          raise ParseError.new("'+' must immediately follow a license identifier (no whitespace) at position #{@pos}")
        when ':'
          advance
          Token.new(TokenType::Colon, ":", start)
        else
          read_word
        end
      end

      private def advance
        @reader.next_char
        @pos += 1
      end

      private def skip_whitespace
        while @reader.has_next? && @reader.current_char.ascii_whitespace?
          advance
        end
      end

      private def keyword?(bytes : Bytes, keyword : String) : Bool
        return false unless bytes.size == keyword.bytesize
        bytes.each_with_index do |byte, i|
          return false unless byte.chr.upcase(:ascii).ord == keyword.byte_at(i)
        end
        true
      end

      private def delimiter?(c : Char) : Bool
        c.ascii_whitespace? || c == '(' || c == ')' || c == '+' || c == ':'
      end

      private def read_word : Token
        start = @pos
        byte_start = @reader.pos
        # SPDX identifiers are ASCII. Advance over the common prefix in
        # bytes, then resume character decoding for Unicode and diagnostics.
        input = @reader.string.to_slice
        offset = byte_start
        while offset < input.size
          byte = input[offset]
          break if byte >= 0x80 || delimiter?(byte.chr)
          offset += 1
        end
        @reader.pos = offset
        @pos += offset - byte_start

        invalid = false
        while @reader.has_next?
          invalid = true if @reader.error
          break if delimiter?(@reader.current_char)
          advance
        end

        # Match ASCII operators directly in the input before slicing identifiers.
        bytes = input[byte_start, @reader.pos - byte_start]
        keyword = bytes
        if invalid || bytes.size != @pos - start
          # Preserve Unicode casing and replacement of malformed input for
          # callers using the tokenizer directly.
          word = @reader.string.byte_slice(byte_start, bytes.size)
          word = word.scrub if invalid
          keyword = word.upcase.to_slice
        end
        return Token.new(TokenType::Or, "OR", start) if keyword?(keyword, "OR")
        return Token.new(TokenType::And, "AND", start) if keyword?(keyword, "AND")
        return Token.new(TokenType::With, "WITH", start) if keyword?(keyword, "WITH")

        word ||= @reader.string.byte_slice(byte_start, bytes.size)
        type = if word.starts_with?("DocumentRef-")
                 TokenType::DocumentRef
               elsif word.starts_with?("LicenseRef-")
                 TokenType::LicenseRef
               else
                 TokenType::LicenseId
               end

        # A trailing '+' is only meaningful when it is directly attached
        # to the identifier just read (the SPDX `license-id "+"` form).
        # Emit the Plus token here so non-adjacent '+' (handled in the
        # main loop) is rejected.
        if @reader.has_next? && @reader.current_char == '+'
          @pending_plus = true
          advance
          # SPDX 2.3 D.1: AND/OR need white space or parentheses on both
          # sides and WITH needs white space, so `MIT+AND x` is invalid.
          if @reader.has_next? && !(@reader.current_char.ascii_whitespace? || @reader.current_char == ')')
            raise ParseError.new("'+' must be followed by white space, ')' or the end of the expression at position #{@pos}")
          end
        end
        Token.new(type, word, start)
      end
    end
  end
end
