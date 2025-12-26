# frozen_string_literal: true

Rails.application.routes.draw do
  # HTML routes for Turbo Native
  resources :conversations, only: %i[index show new create] do
    resources :messages, only: [:create]
    resource :context, only: [:show], controller: 'context'
  end

  root 'conversations#index'

  namespace :api do
    namespace :v1 do
      resources :conversations do
        member do
          get :status
        end

        resources :messages, only: %i[index create show]

        resource :context, only: [:show], controller: 'context' do
          post :trigger_director
        end
      end
    end
  end

  # Sidekiq web UI (optional, for monitoring)
  # require 'sidekiq/web'
  # mount Sidekiq::Web => '/sidekiq'

  get '/health', to: proc { [200, {}, ['OK']] }
end
