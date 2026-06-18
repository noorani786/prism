# frozen_string_literal: true

module Prism
  module Analyzers
    class CompetitiveAnalyzer
      def initialize(auction_insights:, campaigns: [])
        @insights = auction_insights || []
        @campaigns = campaigns || []
      end

      def analyze
        {
          impression_share: analyze_impression_share,
          competitive_pressure: analyze_competitive_pressure,
          opportunities: identify_opportunities
        }
      end

      private

      def analyze_impression_share
        @insights.map do |insight|
          {
            campaign_id: insight[:campaign_id],
            campaign_name: insight[:campaign_name],
            impression_share: pct(insight[:impression_share]),
            top_impression_share: pct(insight[:top_is]),
            absolute_top_is: pct(insight[:absolute_top_is]),
            budget_lost: pct(insight[:budget_lost_is]),
            rank_lost: pct(insight[:rank_lost_is])
          }
        end
      end

      def analyze_competitive_pressure
        @insights.filter_map do |insight|
          rank_lost = insight[:rank_lost_is].to_f
          next if rank_lost < 0.10

          {
            campaign_name: insight[:campaign_name],
            rank_lost_impression_share: pct(rank_lost),
            severity: rank_lost > 0.30 ? "high" : "medium",
            insight: "Competitors are outranking you on #{(rank_lost * 100).round(0)}% of eligible auctions"
          }
        end
      end

      def identify_opportunities
        opportunities = []

        @insights.each do |insight|
          budget_lost = insight[:budget_lost_is].to_f
          rank_lost = insight[:rank_lost_is].to_f
          impression_share = insight[:impression_share].to_f

          if budget_lost > 0.15 && impression_share < 0.50
            opportunities << {
              campaign_name: insight[:campaign_name],
              type: "budget_expansion",
              detail: "Low impression share (#{pct(impression_share)}) primarily due to budget constraints"
            }
          end

          if rank_lost > 0.20 && budget_lost < 0.10
            opportunities << {
              campaign_name: insight[:campaign_name],
              type: "bid_quality_improvement",
              detail: "Rank loss is the primary constraint — focus on Quality Score and bid strategy"
            }
          end

          if impression_share > 0.70 && rank_lost < 0.10
            opportunities << {
              campaign_name: insight[:campaign_name],
              type: "market_leader",
              detail: "Strong position — consider expanding keywords or testing new ad formats"
            }
          end
        end

        opportunities
      end

      def pct(value)
        return 0.0 if value.nil?

        (value.to_f * 100).round(1)
      end
    end
  end
end
