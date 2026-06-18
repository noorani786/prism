# frozen_string_literal: true

module Prism
  module Engine
    class RecommendationEngine
      def initialize(campaign_analysis:, landing_page_analysis:, competitive_analysis:, company_analysis:, hubspot_analysis:)
        @campaign = campaign_analysis
        @landing_pages = landing_page_analysis
        @competitive = competitive_analysis
        @company = company_analysis
        @hubspot = hubspot_analysis
      end

      def generate
        recommendations = []
        recommendations.concat(budget_recommendations)
        recommendations.concat(keyword_recommendations)
        recommendations.concat(landing_page_recommendations)
        recommendations.concat(competitive_recommendations)
        recommendations.concat(ad_copy_recommendations)
        recommendations.concat(attribution_recommendations)
        recommendations.concat(company_recommendations)
        recommendations.sort_by { |r| priority_score(r[:priority]) }
      end

      private

      def budget_recommendations
        (@campaign[:budget_constraints] || []).map do |item|
          build_rec(
            category: "budget",
            priority: item[:budget_lost_impression_share] > 25 ? "high" : "medium",
            title: "Increase budget for #{item[:campaign_name]}",
            description: item[:recommendation],
            entity_type: "campaign",
            entity_id: item[:campaign_id],
            entity_name: item[:campaign_name],
            metrics: { budget_lost_is: item[:budget_lost_impression_share], current_budget: item[:current_budget] },
            suggested_actions: [
              "Increase daily budget by 15-25%",
              "Monitor impression share for 7 days",
              "Set budget alert if CPA exceeds target"
            ]
          )
        end
      end

      def keyword_recommendations
        (@campaign[:wasted_spend] || []).first(10).map do |term|
          build_rec(
            category: "keywords",
            priority: term[:cost] > 50 ? "high" : "medium",
            title: "Add negative keyword: \"#{term[:search_term]}\"",
            description: "Spent $#{term[:cost].round(2)} with zero conversions in #{term[:campaign_name]}",
            entity_type: "search_term",
            entity_name: term[:search_term],
            metrics: { cost: term[:cost], clicks: term[:clicks] },
            suggested_actions: [
              "Add as campaign-level or account-level negative keyword",
              "Review search term report weekly"
            ]
          )
        end
      end

      def landing_page_recommendations
        (@landing_pages[:pages] || []).filter_map do |page|
          next if page[:issues].empty?

          build_rec(
            category: "landing_page",
            priority: page[:cost] > 100 ? "high" : "medium",
            title: "Fix landing page issues: #{page[:url]}",
            description: "Issues found: #{page[:issues].join(', ')}. Conversion rate: #{page[:conversion_rate]}%",
            entity_type: "landing_page",
            entity_name: page[:url],
            metrics: { cost: page[:cost], conversions: page[:conversions], issues: page[:issues] },
            suggested_actions: landing_page_actions(page[:issues])
          )
        end
      end

      def competitive_recommendations
        (@competitive[:competitive_pressure] || []).map do |item|
          build_rec(
            category: "competitive",
            priority: item[:severity] == "high" ? "high" : "medium",
            title: "Address competitive pressure in #{item[:campaign_name]}",
            description: item[:insight],
            entity_type: "campaign",
            entity_name: item[:campaign_name],
            metrics: { rank_lost_is: item[:rank_lost_impression_share] },
            suggested_actions: [
              "Review competitor ad copy and positioning",
              "Improve ad relevance and landing page experience",
              "Consider increasing bids on high-intent keywords"
            ]
          )
        end
      end

      def ad_copy_recommendations
        (@campaign[:ad_copy_issues] || []).map do |ad|
          build_rec(
            category: "ad_copy",
            priority: "medium",
            title: "Improve ad copy in #{ad[:ad_group_name]}",
            description: "Issues: #{ad[:issues].join(', ')}. CTR: #{(ad[:ctr].to_f * 100).round(2)}%",
            entity_type: "ad",
            entity_id: ad[:ad_id],
            entity_name: ad[:ad_group_name],
            metrics: { ctr: ad[:ctr], issues: ad[:issues] },
            suggested_actions: [
              "Add more headline variations (target 8-15)",
              "Test benefit-driven vs feature-driven copy",
              "Include social proof in descriptions"
            ]
          )
        end
      end

      def attribution_recommendations
        recs = []
        by_campaign = @hubspot[:by_campaign] || {}

        by_campaign.each do |campaign_name, stats|
          next if campaign_name == "unknown"

          if stats[:conversion_rate] < 2.0 && stats[:leads] > 10
            recs << build_rec(
              category: "attribution",
              priority: "high",
              title: "Low lead-to-subscription rate for #{campaign_name}",
              description: "#{stats[:conversion_rate]}% of Google leads convert to subscriptions (#{stats[:subscriptions]}/#{stats[:leads]})",
              entity_type: "campaign",
              entity_name: campaign_name,
              metrics: stats,
              suggested_actions: [
                "Review landing page alignment with ad messaging",
                "Check lead quality and targeting for this campaign",
                "Consider reducing spend until conversion funnel is fixed"
              ]
            )
          end

          if stats[:avg_tenure_days].to_f < 30 && stats[:subscriptions] > 3
            recs << build_rec(
              category: "attribution",
              priority: "medium",
              title: "Short subscriber tenure from #{campaign_name}",
              description: "Average tenure is #{stats[:avg_tenure_days]} days — leads may not match ICP",
              entity_type: "campaign",
              entity_name: campaign_name,
              metrics: stats,
              suggested_actions: [
                "Tighten audience targeting",
                "Review onboarding for this traffic source",
                "Add negative keywords for low-intent searches"
              ]
            )
          end
        end

        recs
      end

      def company_recommendations
        return [] if @company[:alignment_score].to_i >= 70

        build_rec(
          category: "landing_page",
          priority: "medium",
          title: "Improve company website alignment",
          description: "Website alignment score is #{@company[:alignment_score]}/100. Trust level: #{@company.dig(:messaging, :trust_level)}",
          entity_type: "company",
          entity_name: @company[:company_name],
          metrics: { alignment_score: @company[:alignment_score] },
          suggested_actions: [
            "Add customer testimonials and trust badges",
            "Ensure clear value proposition above the fold",
            "Add pricing or free trial CTA"
          ]
        ).then { |rec| [rec] }
      end

      def landing_page_actions(issues)
        actions = []
        actions << "Improve page load speed (target < 3s)" if issues.include?("slow_load") || issues.include?("low_speed_score")
        actions << "Add or improve meta description for ad relevance" if issues.include?("missing_meta_description")
        actions << "Add clear H1 matching ad copy" if issues.include?("no_h1")
        actions << "Add prominent CTA button" if issues.include?("no_cta")
        actions << "Optimize for mobile experience" if issues.include?("poor_mobile")
        actions.presence || ["Review landing page against ad messaging"]
      end

      def build_rec(attrs)
        {
          category: attrs[:category],
          priority: attrs[:priority],
          title: attrs[:title],
          description: attrs[:description],
          rationale: attrs[:rationale],
          entity_type: attrs[:entity_type],
          entity_id: attrs[:entity_id],
          entity_name: attrs[:entity_name],
          metrics: attrs[:metrics] || {},
          suggested_actions: attrs[:suggested_actions] || []
        }
      end

      def priority_score(priority)
        { "critical" => 0, "high" => 1, "medium" => 2, "low" => 3 }[priority] || 4
      end
    end
  end
end
