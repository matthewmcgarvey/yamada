module Yamada
  # Parses Accept headers and matches them against supported media types.
  class Accept
    private struct MediaRange
      getter type : String
      getter subtype : String
      getter quality : Float64

      def initialize(@type : String, @subtype : String, @quality : Float64)
      end

      def specificity : Int32
        return 0 if @type == "*"
        @subtype == "*" ? 1 : 2
      end

      def matches?(type : String, subtype : String) : Bool
        (@type == "*" || @type == type) &&
          (@subtype == "*" || @subtype == subtype)
      end
    end

    @present : Bool
    @ranges : Array(MediaRange)

    def initialize(headers : HTTP::Headers)
      values = headers.get?("Accept")
      @present = !values.nil?
      @ranges = [] of MediaRange
      if values
        values.each do |header|
          header.split(',').each do |item|
            if media_range = parse_range(item)
              @ranges << media_range
            end
          end
        end
      end
    end

    def accepts?(media_type : String) : Bool
      return true unless @present
      quality_for(media_type) > 0.0
    end

    def negotiate(supported : Array(String)) : String?
      return supported.first? unless @present

      selected : String? = nil
      selected_quality = 0.0
      supported.each do |media_type|
        quality = quality_for(media_type)
        next unless quality > selected_quality

        selected = media_type
        selected_quality = quality
      end
      selected
    end

    private def quality_for(media_type : String) : Float64
      type, separator, subtype = media_type.split(';', 2).first.strip.downcase.partition('/')
      return 0.0 if separator.empty? || type.empty? || subtype.empty?

      best_specificity = -1
      best_quality = 0.0
      @ranges.each do |range|
        next unless range.matches?(type, subtype)

        if range.specificity > best_specificity
          best_specificity = range.specificity
          best_quality = range.quality
        elsif range.specificity == best_specificity
          best_quality = range.quality if range.quality > best_quality
        end
      end
      best_quality
    end

    private def parse_range(item : String) : MediaRange?
      parts = item.split(';')
      media_type = parts.shift?.try(&.strip.downcase)
      return unless media_type

      type, separator, subtype = media_type.partition('/')
      return if separator.empty? || type.empty? || subtype.empty?
      return if type == "*" && subtype != "*"

      quality = 1.0
      parts.each do |part|
        key, separator, value = part.partition('=')
        next unless separator == "=" && key.strip.downcase == "q"

        parsed_quality = value.strip.to_f64?
        return unless parsed_quality && parsed_quality.in?(0.0..1.0)
        quality = parsed_quality
      end

      MediaRange.new(type, subtype, quality)
    end
  end
end
