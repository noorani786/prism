Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  resources :analysis_reports, only: %i[index show new create]

  root "analysis_reports#index"
end
