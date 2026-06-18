# frozen_string_literal: true

module Prism
  module GoogleAds
    class Client
      class Error < StandardError; end

      DEFAULT_REQUEST_TIMEOUT = 120

      def initialize
        @request_timeout = ENV.fetch("GOOGLE_ADS_REQUEST_TIMEOUT", DEFAULT_REQUEST_TIMEOUT).to_f

        @client = ::Google::Ads::GoogleAds::GoogleAdsClient.new do |config|
          config.developer_token = ENV.fetch("GOOGLE_ADS_DEVELOPER_TOKEN")
          config.client_id = ENV.fetch("GOOGLE_ADS_CLIENT_ID")
          config.client_secret = ENV.fetch("GOOGLE_ADS_CLIENT_SECRET")
          config.refresh_token = ENV.fetch("GOOGLE_ADS_REFRESH_TOKEN")
          config.login_customer_id = ENV["GOOGLE_ADS_LOGIN_CUSTOMER_ID"] if ENV["GOOGLE_ADS_LOGIN_CUSTOMER_ID"].present?
          config.logger = Rails.logger
        end
      end

      def search_stream(customer_id:, query:)
        normalized_id = customer_id.to_s.gsub("-", "")

        stream = @client.service.google_ads.search_stream(
          request: { customer_id: normalized_id, query: query },
          options: { timeout: @request_timeout }
        )

        Stream.new(stream, client: self)
      end

      def list_accessible_customers
        @client.service.customer.list_accessible_customers
      rescue StandardError => e
        handle_api_error(e)
      end

      def customer_id
        Rails.application.config.prism.dig("google_ads", "customer_id") ||
          ENV.fetch("GOOGLE_ADS_CUSTOMER_ID")
      end

      def handle_api_error(error)
        grpc_error = grpc_cause(error)

        case grpc_error || error
        when GRPC::PermissionDenied
          raise Error, permission_denied_message(grpc_error)
        when GRPC::DeadlineExceeded
          raise Error, "Google Ads API timed out after #{@request_timeout.to_i}s. Check network/VPN access to googleads.googleapis.com."
        when ::Google::Ads::GoogleAds::Errors::GoogleAdsError
          raise Error, "Google Ads API error: #{format_google_ads_error(error)}"
        else
          raise Error, "Google Ads API error: #{error.message}"
        end
      end

      private

      def grpc_cause(error)
        return error if error.is_a?(GRPC::BadStatus)

        cause = error.cause
        cause if cause.is_a?(GRPC::BadStatus)
      end

      def format_google_ads_error(error)
        return error.message if error.failure.nil?

        messages = error.failure.errors.filter_map do |detail|
          if detail.location.nil?
            detail.message
          else
            ::Google::Ads::GoogleAds::Errors.message(detail)
          end
        end

        messages.presence&.join("; ") || error.message
      end

      def permission_denied_message(error)
        hints = [
          "Confirm your developer token is approved for production (not just test accounts).",
          "Confirm the Google account used for OAuth has access to customer #{customer_id}."
        ]
        unless ENV["GOOGLE_ADS_LOGIN_CUSTOMER_ID"].present?
          hints << "If this account is under a manager (MCC), set GOOGLE_ADS_LOGIN_CUSTOMER_ID to your manager account ID."
        end

        "Permission denied (#{error.message}). #{hints.join(' ')}"
      end

      class Stream
        def initialize(stream, client:)
          @stream = stream
          @client = client
        end

        def each(&block)
          @stream.each(&block)
        rescue StandardError => e
          @client.handle_api_error(e)
        end
      end
    end
  end
end
