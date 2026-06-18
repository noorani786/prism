# frozen_string_literal: true

module Prism
  module GoogleAds
    class CampaignFetcher
      def initialize(client: Client.new, lookback_days: nil)
        @client = client
        @lookback_days = lookback_days || Rails.application.config.prism["lookback_days"]
      end

      def fetch_all
        fetch_steps = {
          campaigns: :fetch_campaigns,
          search_terms: :fetch_search_terms,
          landing_pages: :fetch_landing_pages,
          auction_insights: :fetch_auction_insights,
          ads: :fetch_ads
        }

        fetch_steps.transform_values do |method|
          log_progress("Fetching Google Ads #{method.to_s.delete_prefix('fetch_')}...")
          started_at = Process.clock_gettime(Process::CLOCK_MONOTONIC)
          rows = public_send(method)
          elapsed = (Process.clock_gettime(Process::CLOCK_MONOTONIC) - started_at).round(1)
          log_progress("  → #{rows.size} rows (#{elapsed}s)")
          rows
        end
      end

      def fetch_campaigns
        stream_to_hashes(
          @client.search_stream(
            customer_id: @client.customer_id,
            query: Queries.active_campaigns(lookback_days: @lookback_days)
          )
        ) { |row| campaign_row(row) }
      end

      def fetch_search_terms
        stream_to_hashes(
          @client.search_stream(
            customer_id: @client.customer_id,
            query: Queries.search_terms(lookback_days: @lookback_days)
          )
        ) { |row| search_term_row(row) }
      end

      def fetch_landing_pages
        stream_to_hashes(
          @client.search_stream(
            customer_id: @client.customer_id,
            query: Queries.landing_pages(lookback_days: @lookback_days)
          )
        ) { |row| landing_page_row(row) }
      end

      def fetch_auction_insights
        stream_to_hashes(
          @client.search_stream(
            customer_id: @client.customer_id,
            query: Queries.auction_insights(lookback_days: @lookback_days)
          )
        ) { |row| auction_insight_row(row) }
      end

      def fetch_ads
        stream_to_hashes(
          @client.search_stream(
            customer_id: @client.customer_id,
            query: Queries.ads(lookback_days: @lookback_days)
          )
        ) { |row| ad_row(row) }
      end

      private

      def stream_to_hashes(stream)
        results = []
        stream.each do |response|
          response.results.each do |row|
            results << yield(row)
          end
        end
        results
      end

      def micros_to_currency(micros)
        return 0.0 if micros.nil?

        micros.to_f / 1_000_000
      end

      def campaign_row(row)
        {
          id: row.campaign.id.to_s,
          name: row.campaign.name,
          status: row.campaign.status.to_s,
          channel_type: row.campaign.advertising_channel_type.to_s,
          bidding_strategy: row.campaign.bidding_strategy_type.to_s,
          budget: micros_to_currency(row.campaign_budget&.amount_micros),
          impressions: row.metrics.impressions,
          clicks: row.metrics.clicks,
          cost: micros_to_currency(row.metrics.cost_micros),
          conversions: row.metrics.conversions,
          conversion_value: row.metrics.conversions_value,
          cost_per_conversion: micros_to_currency(row.metrics.cost_per_conversion),
          ctr: row.metrics.ctr,
          average_cpc: micros_to_currency(row.metrics.average_cpc),
          search_impression_share: row.metrics.search_impression_share,
          budget_lost_is: row.metrics.search_budget_lost_impression_share,
          rank_lost_is: row.metrics.search_rank_lost_impression_share
        }
      end

      def search_term_row(row)
        {
          search_term: row.search_term_view.search_term,
          campaign_id: row.campaign.id.to_s,
          campaign_name: row.campaign.name,
          ad_group_id: row.ad_group.id.to_s,
          ad_group_name: row.ad_group.name,
          impressions: row.metrics.impressions,
          clicks: row.metrics.clicks,
          cost: micros_to_currency(row.metrics.cost_micros),
          conversions: row.metrics.conversions,
          ctr: row.metrics.ctr
        }
      end

      def landing_page_row(row)
        {
          url: row.landing_page_view.unexpanded_final_url,
          campaign_id: row.campaign.id.to_s,
          campaign_name: row.campaign.name,
          impressions: row.metrics.impressions,
          clicks: row.metrics.clicks,
          cost: micros_to_currency(row.metrics.cost_micros),
          conversions: row.metrics.conversions,
          conversion_value: row.metrics.conversions_value,
          mobile_friendly_pct: row.metrics.mobile_friendly_clicks_percentage,
          speed_score: row.metrics.speed_score
        }
      end

      def auction_insight_row(row)
        {
          campaign_id: row.campaign.id.to_s,
          campaign_name: row.campaign.name,
          impression_share: row.metrics.search_impression_share,
          budget_lost_is: row.metrics.search_budget_lost_impression_share,
          rank_lost_is: row.metrics.search_rank_lost_impression_share,
          top_is: row.metrics.search_top_impression_share,
          absolute_top_is: row.metrics.search_absolute_top_impression_share
        }
      end

      def ad_row(row)
        headlines = extract_ad_texts(row.ad_group_ad.ad.responsive_search_ad&.headlines)
        descriptions = extract_ad_texts(row.ad_group_ad.ad.responsive_search_ad&.descriptions)

        {
          ad_id: row.ad_group_ad.ad.id.to_s,
          ad_type: row.ad_group_ad.ad.type.to_s,
          headlines: headlines,
          descriptions: descriptions,
          final_urls: row.ad_group_ad.ad.final_urls.to_a,
          campaign_id: row.campaign.id.to_s,
          campaign_name: row.campaign.name,
          ad_group_id: row.ad_group.id.to_s,
          ad_group_name: row.ad_group.name,
          impressions: row.metrics.impressions,
          clicks: row.metrics.clicks,
          cost: micros_to_currency(row.metrics.cost_micros),
          conversions: row.metrics.conversions,
          ctr: row.metrics.ctr
        }
      end

      def extract_ad_texts(items)
        return [] if items.nil?

        items.map { |item| item.respond_to?(:text) ? item.text : item.to_s }
      end

      def log_progress(message)
        Rails.logger.info(message)
        $stdout.puts(message) if $stdout.tty?
      end
    end
  end
end
