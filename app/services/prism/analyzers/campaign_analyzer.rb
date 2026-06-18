# frozen_string_literal: true

module Prism
  module Analyzers
    class CampaignAnalyzer
      def initialize(campaign_data:, hubspot_data: {}, min_impressions: nil)
        @campaigns = campaign_data[:campaigns] || []
        @search_terms = campaign_data[:search_terms] || []
        @ads = campaign_data[:ads] || []
        @hubspot_data = hubspot_data
        @min_impressions = min_impressions || Rails.application.config.prism["min_impressions_threshold"]
      end

      def analyze
        {
          overview: account_overview,
          underperformers: find_underperformers,
          budget_constraints: find_budget_constraints,
          wasted_spend: find_wasted_search_terms,
          ad_copy_issues: find_ad_copy_issues,
          quality_issues: find_quality_issues
        }
      end

      private

      def account_overview
        {
          total_campaigns: @campaigns.size,
          total_spend: @campaigns.sum { |c| c[:cost] }.round(2),
          total_conversions: @campaigns.sum { |c| c[:conversions] }.round(2),
          total_clicks: @campaigns.sum { |c| c[:clicks] },
          avg_ctr: average(@campaigns.map { |c| c[:ctr] }),
          avg_cpc: average(@campaigns.map { |c| c[:average_cpc] })
        }
      end

      def find_underperformers
        return [] if @campaigns.empty?

        avg_cpa = weighted_avg_cpa
        @campaigns.filter_map do |campaign|
          next if campaign[:impressions] < @min_impressions
          next unless campaign[:conversions].zero? || (avg_cpa.positive? && campaign[:cost_per_conversion] > avg_cpa * 1.5)

          {
            campaign_id: campaign[:id],
            campaign_name: campaign[:name],
            cost: campaign[:cost],
            conversions: campaign[:conversions],
            cost_per_conversion: campaign[:cost_per_conversion],
            issue: campaign[:conversions].zero? ? "zero_conversions" : "high_cpa"
          }
        end
      end

      def find_budget_constraints
        @campaigns.filter_map do |campaign|
          next unless campaign[:budget_lost_is].to_f > 0.15

          {
            campaign_id: campaign[:id],
            campaign_name: campaign[:name],
            budget_lost_impression_share: (campaign[:budget_lost_is].to_f * 100).round(1),
            current_budget: campaign[:budget],
            recommendation: "Increase budget — losing #{(campaign[:budget_lost_is].to_f * 100).round(0)}% impression share to budget"
          }
        end
      end

      def find_wasted_search_terms
        @search_terms.filter_map do |term|
          next if term[:impressions] < 10
          next unless term[:conversions].zero? && term[:cost] > 5

          {
            search_term: term[:search_term],
            campaign_name: term[:campaign_name],
            cost: term[:cost],
            clicks: term[:clicks],
            recommendation: "Add as negative keyword"
          }
        end.first(20)
      end

      def find_ad_copy_issues
        @ads.filter_map do |ad|
          issues = []
          issues << "low_ctr" if ad[:ctr].to_f < 0.02 && ad[:impressions] > @min_impressions
          issues << "no_conversions" if ad[:conversions].zero? && ad[:cost] > 20
          issues << "thin_copy" if ad[:headlines].size < 3

          next if issues.empty?

          {
            ad_id: ad[:ad_id],
            campaign_name: ad[:campaign_name],
            ad_group_name: ad[:ad_group_name],
            ctr: ad[:ctr],
            issues: issues
          }
        end
      end

      def find_quality_issues
        @campaigns.filter_map do |campaign|
          next unless campaign[:rank_lost_is].to_f > 0.20

          {
            campaign_id: campaign[:id],
            campaign_name: campaign[:name],
            rank_lost_impression_share: (campaign[:rank_lost_is].to_f * 100).round(1),
            recommendation: "Improve Quality Score — ad relevance, landing page experience, or expected CTR"
          }
        end
      end

      def weighted_avg_cpa
        total_cost = @campaigns.sum { |c| c[:cost] }
        total_conversions = @campaigns.sum { |c| c[:conversions] }
        return 0.0 if total_conversions.zero?

        total_cost / total_conversions
      end

      def average(values)
        filtered = values.compact.reject(&:zero?)
        return 0.0 if filtered.empty?

        (filtered.sum.to_f / filtered.size).round(4)
      end
    end
  end
end
