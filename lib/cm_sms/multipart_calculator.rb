# frozen_string_literal: true

require 'gsm_encoder'

module CmSms
  class MultipartCalculator
    # Multipart messages have header bytes. The first number is the max length of a
    # single-part message. The second number is the max length of each part in a multipart
    # message (including the first part.)
    # Refer to: https://messente.com/documentation/tools/sms-length-calculator
    PART_LENGTHS_GSM = [160, 153].freeze
    PART_LENGTHS_UCS2 = [70, 67].freeze

    def initialize(body, gsm = nil)
      @body = body
      @gsm = gsm.nil? ? GSMEncoder.can_encode?(body) : gsm
    end

    def num_parts
      if body_length <= part_lengths[0]
        1
      else
        [(body_length.to_f / part_lengths[1]).ceil, 1].max
      end
    end

    private

    attr_reader :body

    def gsm?
      @gsm
    end

    def part_lengths
      @part_lengths ||= gsm? ? PART_LENGTHS_GSM : PART_LENGTHS_UCS2
    end

    def body_length
      @body_length ||= gsm? ? body_length_gsm : body_length_ucs2
    end

    def body_length_gsm
      GSMEncoder.encode(body).length
    end

    def body_length_ucs2
      body.encode('UCS-2BE').bytes.size.to_f / 2
    rescue StandardError
      body.length
    end
  end
end
