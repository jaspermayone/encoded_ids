# frozen_string_literal: true

module EncodedIds
  # Integer <-> string encoding over any alphabet (base = alphabet length).
  module Base62
    module_function

    def encode(number, alphabet)
      return alphabet[0] if number.zero?

      number.digits(alphabet.length).reverse!.map! { |digit| alphabet[digit] }.join
    end

    # Returns nil when +string+ has a character that is not in +alphabet+.
    def decode(string, alphabet)
      table = lookup(alphabet)
      base = alphabet.length
      number = 0
      string.each_char do |char|
        index = table[char]
        return nil if index.nil?

        number = number * base + index
      end
      number
    end

    # Character -> index table, built once per alphabet.
    def lookup(alphabet)
      @lookups ||= {}
      @lookups[alphabet] ||= alphabet.each_char.with_index.to_h.freeze
    end
  end
end
