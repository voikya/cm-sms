require 'json'
require 'time'

module CmSms
  module Webhook
    # Parses an inbound CM Business Messaging status report (delivery report / DLR).
    #
    # CM delivers status reports as an HTTP POST. The documented default JSON shape
    # (https://docs.cm.com/messaging/business-messaging/status-reports) is:
    #
    #   {
    #     "messages": {
    #       "msg": {
    #         "received":  "2024-01-02T03:04:05",   # CET/CEST, no offset (see #received_at)
    #         "to":        "+8190...",              # recipient MSISDN
    #         "reference": "<your outbound reference>",
    #         "status": {
    #           "code":             2,              # 0..4; see STATUS_* constants
    #           "errorCode":        "...",          # CM status description
    #           "errorDescription": "..."           # standard error text, when in an error state
    #         },
    #         "operator": "..."
    #       }
    #     }
    #   }
    #
    # `messages.msg` may be a single object (one report) or an array (several). Use
    # `.parse` to turn a raw request body (JSON String or parsed Hash) into an array of
    # Response objects — one per message. Each Response exposes one message's status.
    #
    # Notes:
    # * The status-report layout is a CUSTOMIZABLE template on the CM side; this parser
    #   targets the documented default field names/nesting. Only JSON is handled (not XML).
    # * `status.code` arrives as a string when the template quotes the "[STATUS]" token
    #   (e.g. "code": "2"); it is coerced to an Integer here.
    class Response
      STATUS_ACCEPTED  = 0 # accepted by the operator
      STATUS_REJECTED  = 1 # rejected by CM or the operator
      STATUS_DELIVERED = 2 # delivered to the handset
      STATUS_FAILED    = 3 # failed; will not be delivered
      STATUS_READ      = 4 # read (non-SMS channels only)

      # Turn a raw status-report body into an array of Response objects, one per
      # `messages.msg` entry. Accepts a JSON String or an already-parsed Hash. Returns
      # [] when the body has no recognizable messages (malformed, empty, or wrong shape).
      def self.parse(raw)
        data = raw.is_a?(String) ? parse_json(raw) : raw
        data = stringify(data)
        return [] unless data.is_a?(Hash)

        messages = data['messages']
        msgs = messages.is_a?(Hash) ? messages['msg'] : nil

        case msgs
        when Array then msgs.map { |msg| new(msg) }
        when Hash  then [new(msgs)]
        else []
        end
      end

      def self.parse_json(raw)
        JSON.parse(raw)
      rescue JSON::ParserError
        nil
      end
      private_class_method :parse_json

      def self.stringify(obj)
        case obj
        when Hash  then obj.each_with_object({}) { |(k, v), h| h[k.to_s] = stringify(v) }
        when Array then obj.map { |e| stringify(e) }
        else obj
        end
      end
      private_class_method :stringify

      attr_reader :attributes

      # `msg` is a single status-report entry (the inner `messages.msg` object).
      def initialize(msg)
        @attributes = self.class.send(:stringify, msg.is_a?(Hash) ? msg : {})
        status = @attributes['status']
        @status = status.is_a?(Hash) ? status : {}
      end

      # Raw "received" timestamp as sent by CM (CET/CEST, no offset by default).
      def received
        attributes['received']
      end

      # Best-effort parse of #received. The default CM format carries NO timezone
      # offset (it is CET/CEST), so this returns a naive Time in the local zone — the
      # caller should localize using #received as the source of truth where the absolute
      # instant matters. Returns nil when absent or unparseable.
      def received_at
        value = received.to_s.strip
        return nil if value.empty?

        Time.parse(value)
      rescue ArgumentError
        nil
      end

      # Recipient MSISDN (PII — avoid logging).
      def recipient
        attributes['to']
      end

      # The reference supplied on the outbound message (correlation key).
      def reference
        attributes['reference']
      end

      def operator
        attributes['operator']
      end

      # Integer status code (0..4), or nil when absent/non-numeric.
      def status_code
        code = @status['code']
        return code if code.is_a?(Integer)

        value = code.to_s.strip
        return nil if value.empty?

        Integer(value, exception: false)
      end

      # CM "status description" (the status.errorCode field in the payload).
      def error_code
        @status['errorCode']
      end

      # Standard error text, present when in an error state (status.errorDescription).
      def error_description
        @status['errorDescription']
      end

      def accepted?
        status_code == STATUS_ACCEPTED
      end

      def rejected?
        status_code == STATUS_REJECTED
      end

      def delivered?
        status_code == STATUS_DELIVERED
      end

      def failed?
        status_code == STATUS_FAILED
      end

      def read?
        status_code == STATUS_READ
      end

      # A terminal, non-delivered outcome.
      def error?
        rejected? || failed?
      end

      # The message has reached a final state (delivered, failed, or rejected).
      def terminal?
        delivered? || failed? || rejected?
      end
    end
  end
end
