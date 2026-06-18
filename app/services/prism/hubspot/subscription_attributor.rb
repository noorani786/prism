# frozen_string_literal: true

module Prism
  module Hubspot
    class SubscriptionAttributor
      ACTIVE_STATUSES = %w[active subscribed paying].freeze

      def initialize(client: Client.new)
        @client = client
        @config = Rails.application.config.prism["hubspot"]
      end

      def analyze
        contacts = fetch_attributed_contacts
        subscriptions = contacts.filter { |c| subscribed?(c) }

        {
          total_leads: contacts.size,
          total_subscriptions: subscriptions.size,
          conversion_rate: safe_rate(subscriptions.size, contacts.size),
          by_campaign: group_by_campaign(contacts, subscriptions),
          retention: calculate_retention(subscriptions),
          lifetime_value: calculate_ltv(subscriptions),
          churn_risk: identify_churn_risk(subscriptions)
        }
      end

      private

      def properties
        [
          @config["utm_campaign_property"],
          @config["utm_source_property"],
          @config["subscription_status_property"],
          @config["subscription_start_property"],
          @config["subscription_end_property"],
          @config["lifetime_value_property"],
          "email",
          "createdate"
        ].compact.uniq
      end

      def fetch_attributed_contacts
        contacts = @client.fetch_all_contacts(properties: properties)
        contacts.filter do |contact|
          props = contact.properties
          props[@config["utm_source_property"]].to_s.downcase.include?("google")
        end.map { |contact| normalize_contact(contact) }
      rescue Client::Error => e
        Rails.logger.warn("HubSpot attribution unavailable: #{e.message}")
        []
      end

      def normalize_contact(contact)
        props = contact.properties
        {
          id: contact.id,
          email: props["email"],
          utm_campaign: props[@config["utm_campaign_property"]],
          utm_source: props[@config["utm_source_property"]],
          subscription_status: props[@config["subscription_status_property"]],
          subscription_start: parse_date(props[@config["subscription_start_property"]]),
          subscription_end: parse_date(props[@config["subscription_end_property"]]),
          lifetime_value: props[@config["lifetime_value_property"]].to_f,
          created_at: parse_date(props["createdate"])
        }
      end

      def subscribed?(contact)
        ACTIVE_STATUSES.include?(contact[:subscription_status].to_s.downcase)
      end

      def group_by_campaign(contacts, subscriptions)
        campaigns = contacts.group_by { |c| c[:utm_campaign].presence || "unknown" }

        campaigns.transform_values do |campaign_contacts|
          campaign_subs = subscriptions.select { |s| campaign_contacts.any? { |c| c[:id] == s[:id] } }
          {
            leads: campaign_contacts.size,
            subscriptions: campaign_subs.size,
            conversion_rate: safe_rate(campaign_subs.size, campaign_contacts.size),
            avg_ltv: average(campaign_subs.map { |s| s[:lifetime_value] }),
            avg_tenure_days: average_tenure(campaign_subs)
          }
        end
      end

      def calculate_retention(subscriptions)
        return {} if subscriptions.empty?

        tenures = subscriptions.filter_map { |s| tenure_days(s) }
        {
          avg_tenure_days: average(tenures),
          median_tenure_days: median(tenures),
          active_count: subscriptions.size
        }
      end

      def calculate_ltv(subscriptions)
        values = subscriptions.map { |s| s[:lifetime_value] }.reject(&:zero?)
        return {} if values.empty?

        {
          average: average(values),
          median: median(values),
          total: values.sum
        }
      end

      def identify_churn_risk(subscriptions)
        subscriptions.filter_map do |sub|
          tenure = tenure_days(sub)
          next unless tenure && tenure < 30 && sub[:lifetime_value] < average(subscriptions.map { |s| s[:lifetime_value] })

          {
            contact_id: sub[:id],
            email: sub[:email],
            campaign: sub[:utm_campaign],
            tenure_days: tenure,
            reason: "Short tenure with below-average LTV"
          }
        end
      end

      def tenure_days(subscription)
        return nil unless subscription[:subscription_start]

        end_date = subscription[:subscription_end] || Date.current
        (end_date - subscription[:subscription_start]).to_i
      end

      def average_tenure(subscriptions)
        tenures = subscriptions.filter_map { |s| tenure_days(s) }
        average(tenures)
      end

      def parse_date(value)
        return nil if value.blank?

        Time.zone.parse(value).to_date
      rescue ArgumentError
        nil
      end

      def safe_rate(numerator, denominator)
        return 0.0 if denominator.zero?

        (numerator.to_f / denominator * 100).round(2)
      end

      def average(values)
        return 0.0 if values.empty?

        (values.sum.to_f / values.size).round(2)
      end

      def median(values)
        return 0.0 if values.empty?

        sorted = values.sort
        mid = sorted.size / 2
        sorted.size.odd? ? sorted[mid] : (sorted[mid - 1] + sorted[mid]) / 2.0
      end
    end
  end
end
