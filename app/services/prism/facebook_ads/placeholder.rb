# frozen_string_literal: true

# Placeholder for future Facebook Ads integration.
# Will mirror the Google Ads analyzer structure:
#   Prism::FacebookAds::Client
#   Prism::FacebookAds::CampaignFetcher
#   Prism::Analyzers::FacebookCampaignAnalyzer
module Prism
  module FacebookAds
    class Placeholder
      def self.raise_not_implemented!
        raise NotImplementedError, "Facebook Ads integration coming soon. Currently PRISM supports Google Ads only."
      end
    end
  end
end
