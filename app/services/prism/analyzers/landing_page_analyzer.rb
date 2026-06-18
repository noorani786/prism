# frozen_string_literal: true

module Prism
  module Analyzers
    class LandingPageAnalyzer
      TIMEOUT = 10

      def initialize(landing_page_data:)
        @pages = landing_page_data || []
      end

      def analyze
        {
          pages: @pages.map { |page| analyze_page(page) },
          issues_summary: summarize_issues
        }
      end

      private

      def analyze_page(page)
        url = page[:url]
        crawl_data = crawl_page(url)

        issues = []
        issues << "low_speed_score" if page[:speed_score].to_i.positive? && page[:speed_score].to_i < 50
        issues << "poor_mobile" if page[:mobile_friendly_pct].to_f < 0.8 && page[:mobile_friendly_pct].to_f.positive?
        issues << "no_conversions" if page[:conversions].zero? && page[:cost] > 50
        issues << "missing_title" if crawl_data[:title].blank?
        issues << "missing_meta_description" if crawl_data[:meta_description].blank?
        issues << "no_h1" if crawl_data[:h1].blank?
        issues << "slow_load" if crawl_data[:load_time_ms].to_i > 3000
        issues << "no_cta" if crawl_data[:cta_count].to_i.zero?

        {
          url: url,
          campaign_name: page[:campaign_name],
          cost: page[:cost],
          conversions: page[:conversions],
          conversion_rate: safe_rate(page[:conversions], page[:clicks]),
          speed_score: page[:speed_score],
          mobile_friendly_pct: page[:mobile_friendly_pct],
          crawl: crawl_data,
          issues: issues
        }
      end

      def crawl_page(url)
        return empty_crawl unless url.present?

        start = Process.clock_gettime(Process::CLOCK_MONOTONIC)
        response = Faraday.get(url) do |req|
          req.options.timeout = TIMEOUT
          req.options.open_timeout = TIMEOUT
          req.headers["User-Agent"] = "PRISM-LandingPageAnalyzer/1.0"
        end

        load_time_ms = ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - start) * 1000).round
        doc = Nokogiri::HTML(response.body)

        {
          status_code: response.status,
          title: doc.at("title")&.text&.strip,
          meta_description: doc.at('meta[name="description"]')&.[]("content"),
          h1: doc.at("h1")&.text&.strip,
          cta_count: doc.css('a[class*="cta"], a[class*="button"], button, input[type="submit"]').size,
          load_time_ms: load_time_ms,
          has_form: doc.css("form").any?
        }
      rescue Faraday::Error, SocketError, Timeout::Error => e
        empty_crawl.merge(error: e.message)
      end

      def empty_crawl
        { status_code: nil, title: nil, meta_description: nil, h1: nil, cta_count: 0, load_time_ms: nil, has_form: false }
      end

      def summarize_issues
        all_pages = @pages.map { |page| analyze_page(page) }
        issue_counts = all_pages.flat_map { |p| p[:issues] }.tally
        { total_pages: all_pages.size, issue_counts: issue_counts }
      end

      def safe_rate(conversions, clicks)
        return 0.0 if clicks.to_i.zero?

        (conversions.to_f / clicks * 100).round(2)
      end
    end
  end
end
