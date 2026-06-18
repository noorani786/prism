# frozen_string_literal: true

module Prism
  module Engine
    class Orchestrator
      def initialize(customer_id: nil, lookback_days: nil)
        @customer_id = customer_id || Rails.application.config.prism.dig("google_ads", "customer_id")
        @lookback_days = lookback_days || Rails.application.config.prism["lookback_days"]
      end

      def run!(report: nil)
        report ||= AnalysisReport.create!(customer_id: @customer_id, lookback_days: @lookback_days)
        report.running!

        log_progress("Fetching Google Ads data...")
        campaign_data = fetch_campaign_data

        log_progress("Fetching HubSpot attribution...")
        hubspot_data = fetch_hubspot_data

        log_progress("Running analyzers...")
        campaign_analysis = Analyzers::CampaignAnalyzer.new(
          campaign_data: campaign_data,
          hubspot_data: hubspot_data
        ).analyze

        landing_page_analysis = Analyzers::LandingPageAnalyzer.new(
          landing_page_data: campaign_data[:landing_pages]
        ).analyze

        competitive_analysis = Analyzers::CompetitiveAnalyzer.new(
          auction_insights: campaign_data[:auction_insights],
          campaigns: campaign_data[:campaigns]
        ).analyze

        company_analysis = Analyzers::CompanyAnalyzer.new.analyze

        log_progress("Generating recommendations...")
        recommendations = RecommendationEngine.new(
          campaign_analysis: campaign_analysis,
          landing_page_analysis: landing_page_analysis,
          competitive_analysis: competitive_analysis,
          company_analysis: company_analysis,
          hubspot_analysis: hubspot_data
        ).generate

        log_progress("Saving results...")
        report.update!(
          campaign_data: campaign_data,
          landing_page_data: landing_page_analysis,
          competitive_data: competitive_analysis,
          company_data: company_analysis,
          hubspot_data: hubspot_data
        )

        persist_recommendations(report, recommendations)

        summary = build_summary(campaign_analysis, hubspot_data, recommendations)
        report.complete!(summary: summary)

        report
      rescue StandardError => e
        report&.fail!(e.message)
        raise
      end

      private

      def fetch_campaign_data
        Prism::GoogleAds::CampaignFetcher.new(lookback_days: @lookback_days).fetch_all
      end

      def fetch_hubspot_data
        Prism::Hubspot::SubscriptionAttributor.new.analyze
      rescue Prism::Hubspot::Client::Error => e
        Rails.logger.warn("HubSpot data unavailable: #{e.message}")
        {}
      end

      def persist_recommendations(report, recommendations)
        recommendations.each do |rec|
          report.recommendations.create!(rec)
        end
      end

      def log_progress(message)
        Rails.logger.info(message)
        $stdout.puts(message) if $stdout.tty?
      end

      def build_summary(campaign_analysis, hubspot_data, recommendations)
        {
          total_recommendations: recommendations.size,
          critical_count: recommendations.count { |r| r[:priority] == "critical" },
          high_priority_count: recommendations.count { |r| r[:priority] == "high" },
          account_spend: campaign_analysis.dig(:overview, :total_spend),
          account_conversions: campaign_analysis.dig(:overview, :total_conversions),
          hubspot_leads: hubspot_data[:total_leads],
          hubspot_subscriptions: hubspot_data[:total_subscriptions],
          lead_to_sub_rate: hubspot_data[:conversion_rate],
          top_actions: recommendations.first(5).map { |r| r[:title] }
        }
      end
    end
  end
end
