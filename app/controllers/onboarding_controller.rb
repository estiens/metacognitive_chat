# frozen_string_literal: true

class OnboardingController < ApplicationController
  skip_before_action :check_onboarding

  def show
    redirect_to root_path if current_user.onboarding_completed?
    @user = current_user
  end

  def update
    @user = current_user

    # Update preferences
    current_prefs = @user.preferences || {}
    new_prefs = current_prefs.merge(onboarding_params.to_h).merge('onboarding_completed' => true)
    @user.preferences = new_prefs

    if @user.save
      redirect_to root_path, notice: 'Welcome to MetaCog! Your preferences have been saved.'
    else
      flash.now[:alert] = 'There was an error saving your preferences.'
      render :show, status: :unprocessable_content
    end
  end

  def skip
    current_user.update!(
      preferences: (current_user.preferences || {}).merge('onboarding_completed' => true)
    )
    redirect_to root_path, notice: 'Welcome to MetaCog!'
  end

  private

  def onboarding_params
    params.permit(
      :default_model,
      :default_director_model,
      :default_chat_type,
      :parallel_models_preset
    )
  end
end
