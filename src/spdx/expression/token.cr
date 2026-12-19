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
      @tokens : Array(Token)

      def initialize(input : String)
        @reader = Char::Reader.new(input)
        @tokens = [] of Token
      end

      def tokenize : Array(Token)
        @tokens.clear
        @reader.pos = 0
        @pos = 0

        while @reader.has_next?
          skip_whitespace
          break unless @reader.has_next?

          char = @reader.current_char
          case char
          when '('
            @tokens << Token.new(TokenType::LParen, "(", @pos)
            advance
          when ')'
            @tokens << Token.new(TokenType::RParen, ")", @pos)
            advance
          when '+'
            # A '+' is only valid as a suffix immediately adjacent to a
            # license id (e.g. `MIT+`); that case is consumed inside
            # `read_word`. Reaching '+' here means it was preceded by
            # whitespace or stands alone, which the SPDX grammar forbids
            # (the ABNF concatenates `license-id "+"` with no separator).
            raise ParseError.new("'+' must immediately follow a license identifier (no whitespace) at position #{@pos}")
          when ':'
            @tokens << Token.new(TokenType::Colon, ":", @pos)
            advance
          else
            read_word
          end
        end

        @tokens << Token.new(TokenType::EOF, "", @pos)
        @tokens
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

      private def read_word
        start = @pos
        byte_start = @reader.pos
        invalid = false
        while @reader.has_next?
          invalid = true if @reader.error
          c = @reader.current_char
          break if c.ascii_whitespace? || c == '(' || c == ')' || c == '+' || c == ':'
          advance
        end

        word = @reader.string.byte_slice(byte_start, @reader.pos - byte_start)
        # Direct Tokenizer calls historically replace invalid bytes via each_char.
        word = word.scrub if invalid

        case word.upcase
        when "AND"
          @tokens << Token.new(TokenType::And, "AND", start)
        when "OR"
          @tokens << Token.new(TokenType::Or, "OR", start)
        when "WITH"
          @tokens << Token.new(TokenType::With, "WITH", start)
        else
          if word.starts_with?("DocumentRef-")
            @tokens << Token.new(TokenType::DocumentRef, word, start)
          elsif word.starts_with?("LicenseRef-")
            @tokens << Token.new(TokenType::LicenseRef, word, start)
          else
            @tokens << Token.new(TokenType::LicenseId, word, start)
          end

          # A trailing '+' is only meaningful when it is directly attached
          # to the identifier just read (the SPDX `license-id "+"` form).
          # Emit the Plus token here so non-adjacent '+' (handled in the
          # main loop) is rejected.
          if @reader.has_next? && @reader.current_char == '+'
            @tokens << Token.new(TokenType::Plus, "+", @pos)
            advance
            # SPDX 2.3 D.1: AND/OR need white space or parentheses on both
            # sides and WITH needs white space, so `MIT+AND x` is invalid.
            if @reader.has_next? && !(@reader.current_char.ascii_whitespace? || @reader.current_char == ')')
              raise ParseError.new("'+' must be followed by white space, ')' or the end of the expression at position #{@pos}")
            end
          end
        end
      end
    end
  end
end
