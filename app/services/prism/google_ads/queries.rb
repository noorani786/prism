# frozen_string_literal: true

module Prism
  module GoogleAds
    module Queries
      module_function

      def active_campaigns(lookback_days:)
        <<~GAQL
          SELECT
            campaign.id,
            campaign.name,
            campaign.status,
            campaign.advertising_channel_type,
            campaign.bidding_strategy_type,
            campaign_budget.amount_micros,
            metrics.impressions,
            metrics.clicks,
            metrics.cost_micros,
            metrics.conversions,
            metrics.conversions_value,
            metrics.cost_per_conversion,
            metrics.ctr,
            metrics.average_cpc,
            metrics.search_impression_share,
            metrics.search_budget_lost_impression_share,
            metrics.search_rank_lost_impression_share
          FROM campaign
          WHERE campaign.status = 'ENABLED'
            AND segments.date DURING LAST_#{lookback_days}_DAYS
          ORDER BY metrics.cost_micros DESC
        GAQL
      end

      def ad_groups(campaign_id:, lookback_days:)
        <<~GAQL
          SELECT
            ad_group.id,
            ad_group.name,
            ad_group.status,
            campaign.id,
            campaign.name,
            metrics.impressions,
            metrics.clicks,
            metrics.cost_micros,
            metrics.conversions,
            metrics.conversions_value,
            metrics.ctr,
            metrics.average_cpc
          FROM ad_group
          WHERE campaign.id = #{campaign_id}
            AND ad_group.status != 'REMOVED'
            AND segments.date DURING LAST_#{lookback_days}_DAYS
          ORDER BY metrics.cost_micros DESC
        GAQL
      end

      def search_terms(lookback_days:)
        <<~GAQL
          SELECT
            search_term_view.search_term,
            campaign.id,
            campaign.name,
            ad_group.id,
            ad_group.name,
            metrics.impressions,
            metrics.clicks,
            metrics.cost_micros,
            metrics.conversions,
            metrics.ctr
          FROM search_term_view
          WHERE segments.date DURING LAST_#{lookback_days}_DAYS
            AND campaign.status = 'ENABLED'
          ORDER BY metrics.cost_micros DESC
          LIMIT 500
        GAQL
      end

      def landing_pages(lookback_days:)
        <<~GAQL
          SELECT
            landing_page_view.unexpanded_final_url,
            campaign.id,
            campaign.name,
            metrics.impressions,
            metrics.clicks,
            metrics.cost_micros,
            metrics.conversions,
            metrics.conversions_value,
            metrics.mobile_friendly_clicks_percentage,
            metrics.speed_score
          FROM landing_page_view
          WHERE segments.date DURING LAST_#{lookback_days}_DAYS
            AND campaign.status = 'ENABLED'
          ORDER BY metrics.cost_micros DESC
          LIMIT 100
        GAQL
      end

      def auction_insights(lookback_days:)
        <<~GAQL
          SELECT
            campaign.id,
            campaign.name,
            metrics.search_impression_share,
            metrics.search_budget_lost_impression_share,
            metrics.search_rank_lost_impression_share,
            metrics.search_top_impression_share,
            metrics.search_absolute_top_impression_share
          FROM campaign
          WHERE campaign.status = 'ENABLED'
            AND campaign.advertising_channel_type = 'SEARCH'
            AND segments.date DURING LAST_#{lookback_days}_DAYS
          ORDER BY metrics.impressions DESC
        GAQL
      end

      def ads(lookback_days:)
        <<~GAQL
          SELECT
            ad_group_ad.ad.id,
            ad_group_ad.ad.type,
            ad_group_ad.ad.responsive_search_ad.headlines,
            ad_group_ad.ad.responsive_search_ad.descriptions,
            ad_group_ad.ad.final_urls,
            campaign.id,
            campaign.name,
            ad_group.id,
            ad_group.name,
            metrics.impressions,
            metrics.clicks,
            metrics.cost_micros,
            metrics.conversions,
            metrics.ctr
          FROM ad_group_ad
          WHERE ad_group_ad.status = 'ENABLED'
            AND campaign.status = 'ENABLED'
            AND segments.date DURING LAST_#{lookback_days}_DAYS
          ORDER BY metrics.cost_micros DESC
          LIMIT 200
        GAQL
      end
    end
  end
end
