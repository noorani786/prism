# frozen_string_literal: true

module Prism
  module Hubspot
    class Client
      class Error < StandardError; end

      def initialize(access_token: ENV.fetch("HUBSPOT_ACCESS_TOKEN"))
        @client = ::Hubspot::Client.new(access_token: access_token)
      end

      def search_contacts(properties:, filters: [], limit: 100)
        body = {
          filterGroups: [{ filters: filters }],
          properties: properties,
          limit: limit
        }

        @client.crm.contacts.search_api.do_search(public_object_search_request: body)
      rescue StandardError => e
        raise Error, "HubSpot API error: #{e.message}"
      end

      def fetch_all_contacts(properties:)
        @client.crm.contacts.basic_api.get_all(properties: properties)
      rescue StandardError => e
        raise Error, "HubSpot API error: #{e.message}"
      end
    end
  end
end
