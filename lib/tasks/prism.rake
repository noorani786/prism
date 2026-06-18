# frozen_string_literal: true

require_relative "../prism/google_ads/oauth_helper"

namespace :prism do
  desc "Run a full Google Ads analysis and output recommendations"
  task analyze: :environment do
    $stdout.sync = true
    customer_id = ENV["GOOGLE_ADS_CUSTOMER_ID"]
    lookback_days = ENV.fetch("ANALYSIS_LOOKBACK_DAYS", 30).to_i

    puts "PRISM — Starting analysis for customer #{customer_id} (#{lookback_days} day lookback)..."

    report = Prism::Engine::Orchestrator.new(
      customer_id: customer_id,
      lookback_days: lookback_days
    ).run!

    puts "\n✓ Analysis complete (Report ##{report.id})"
    puts "  Spend: $#{report.summary['account_spend']}"
    puts "  Conversions: #{report.summary['account_conversions']}"
    puts "  HubSpot leads → subscriptions: #{report.summary['lead_to_sub_rate']}%"
    puts "  Recommendations: #{report.summary['total_recommendations']} (#{report.summary['high_priority_count']} high priority)"
    puts "\nTop actions:"
    report.recommendations.by_priority.limit(10).each do |rec|
      puts "  [#{rec.priority.upcase}] #{rec.title}"
    end
  end

  desc "Generate a Google Ads OAuth refresh token (opens browser)"
  task google_ads_auth: :environment do
    $stdout.sync = true
    Prism::GoogleAds::OAuthHelper.authorize!
  rescue Prism::GoogleAds::OAuthHelper::Error => e
    warn "\n✗ #{e.message}"
    exit 1
  end

  desc "Diagnose which Google Ads accounts your OAuth user can access"
  task google_ads_access: :environment do
    $stdout.sync = true
    client = Prism::GoogleAds::Client.new
    target = client.customer_id.to_s.gsub("-", "")
    login = ENV["GOOGLE_ADS_LOGIN_CUSTOMER_ID"].to_s.gsub("-", "")

    puts "Developer token: #{ENV['GOOGLE_ADS_DEVELOPER_TOKEN'].present? ? 'set' : 'MISSING'}"
    puts "OAuth credentials: #{ENV['GOOGLE_ADS_REFRESH_TOKEN'].present? ? 'set' : 'MISSING'}"
    puts "Target customer ID: #{target}"
    puts "Login customer ID (MCC): #{login.presence || 'not set'}"
    puts

    response = client.list_accessible_customers
    ids = response.resource_names.map { |name| name.split("/").last }

    if ids.empty?
      puts "✗ OAuth user has access to 0 Google Ads accounts via this developer token."
      puts
      puts "This usually means one of:"
      puts "  1. You authorized the wrong Google account — re-run: bin/rails prism:google_ads_auth"
      puts "     (Use the email that manages customer #{target} in ads.google.com)"
      puts "  2. Developer token is from a different manager account than your Ads account"
      puts "     (Token must be created in the MCC that owns/links customer #{target})"
      puts "  3. Developer token only has Test Access — apply for Basic Access at:"
      puts "     https://ads.google.com/aw/apicenter"
      exit 1
    end

    puts "✓ OAuth user can access #{ids.size} account(s):"
    ids.each { |id| puts "  - #{id}" }
    puts

    if ids.include?(target)
      puts "✓ Target customer #{target} is in the accessible list."
    else
      puts "✗ Target customer #{target} is NOT accessible to this OAuth user."
      puts "  Pick a customer ID from the list above, or re-authorize with the correct Google account."
      exit 1
    end

    if login.present? && !ids.include?(login)
      puts
      puts "Note: GOOGLE_ADS_LOGIN_CUSTOMER_ID (#{login}) is not in the accessible list."
      puts "It should be your manager (MCC) account ID that links to customer #{target}."
    end
  rescue Prism::GoogleAds::Client::Error, ::Google::Ads::GoogleAds::Errors::GoogleAdsError, GRPC::BadStatus => e
    warn "\n✗ #{e.message}"
    exit 1
  end

  desc "Verify Google Ads API connectivity and credentials"
  task verify_google_ads: :environment do
    $stdout.sync = true
    puts "Checking OAuth token refresh..."
    client = Prism::GoogleAds::Client.new
    oauth = Signet::OAuth2::Client.new(
      token_credential_uri: "https://www.googleapis.com/oauth2/v3/token",
      client_id: ENV.fetch("GOOGLE_ADS_CLIENT_ID"),
      client_secret: ENV.fetch("GOOGLE_ADS_CLIENT_SECRET"),
      refresh_token: ENV.fetch("GOOGLE_ADS_REFRESH_TOKEN"),
      scope: "https://www.googleapis.com/auth/adwords"
    )
    connection = Faraday.new do |f|
      f.options.open_timeout = 15
      f.options.timeout = 15
    end
    oauth.fetch_access_token!(connection: connection)
    puts "  ✓ OAuth access token obtained"

    puts "Querying Google Ads API (customer #{client.customer_id})..."
    query = "SELECT campaign.id, campaign.name FROM campaign WHERE campaign.status = 'ENABLED' LIMIT 1"
    rows = 0
    client.search_stream(customer_id: client.customer_id, query: query).each do |response|
      rows += response.results.size
    end
    puts "  ✓ Google Ads API OK (#{rows} row(s) returned)"
  rescue Prism::GoogleAds::Client::Error, Signet::AuthorizationError, ::Google::Ads::GoogleAds::Errors::GoogleAdsError, GRPC::BadStatus => e
    warn "\n✗ #{e.message}"
    exit 1
  end
end
