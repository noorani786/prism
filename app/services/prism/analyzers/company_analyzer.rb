# frozen_string_literal: true

module Prism
  module Analyzers
    class CompanyAnalyzer
      TIMEOUT = 10

      def initialize
        @config = Rails.application.config.prism
        @website = @config["company_website"]
        @company_name = @config["company_name"]
        @industry = @config["company_industry"]
      end

      def analyze
        {
          company_name: @company_name,
          industry: @industry,
          website: @website,
          website_analysis: analyze_website,
          messaging: analyze_messaging,
          alignment_score: calculate_alignment_score
        }
      end

      private

      def analyze_website
        return { error: "No company website configured" } if @website.blank?

        response = Faraday.get(@website) do |req|
          req.options.timeout = TIMEOUT
          req.headers["User-Agent"] = "PRISM-CompanyAnalyzer/1.0"
        end

        doc = Nokogiri::HTML(response.body)

        {
          status_code: response.status,
          title: doc.at("title")&.text&.strip,
          meta_description: doc.at('meta[name="description"]')&.[]("content"),
          h1: doc.at("h1")&.text&.strip,
          has_pricing_page: detect_pricing_page(doc),
          has_testimonials: doc.css('[class*="testimonial"], [class*="review"]').any?,
          has_trust_signals: detect_trust_signals(doc),
          social_proof_count: doc.css('[class*="logo"], [class*="client"], [class*="partner"]').size
        }
      rescue Faraday::Error, SocketError => e
        { error: e.message }
      end

      def analyze_messaging
        website = analyze_website
        return {} if website[:error]

        {
          value_proposition: website[:h1] || website[:title],
          has_clear_cta: website[:has_pricing_page] || website[:has_trust_signals],
          trust_level: trust_level(website)
        }
      end

      def calculate_alignment_score
        website = analyze_website
        return 0 if website[:error]

        score = 0
        score += 20 if website[:title].present?
        score += 20 if website[:meta_description].present?
        score += 15 if website[:h1].present?
        score += 15 if website[:has_pricing_page]
        score += 15 if website[:has_testimonials]
        score += 15 if website[:has_trust_signals]
        score
      end

      def detect_pricing_page(doc)
        doc.css("a").any? { |a| a.text.downcase.match?(/pricing|plans|get started|free trial/) }
      end

      def detect_trust_signals(doc)
        doc.text.downcase.match?(/trusted by|customers|reviews|rated|award|certified|soc 2|gdpr/)
      end

      def trust_level(website)
        signals = [
          website[:has_testimonials],
          website[:has_trust_signals],
          website[:social_proof_count].to_i > 3
        ].count(true)

        case signals
        when 3 then "strong"
        when 2 then "moderate"
        when 1 then "weak"
        else "minimal"
        end
      end
    end
  end
end
