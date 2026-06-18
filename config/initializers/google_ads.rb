# frozen_string_literal: true

Rails.application.config.after_initialize do
  require "google/ads/google_ads"
end
