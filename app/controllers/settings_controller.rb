# frozen_string_literal: true

class SettingsController < ApplicationController
  def show
    @user = current_user
  end

  def update
    @user = current_user

    if update_user_with_preferences
      redirect_to settings_path, notice: 'Settings updated successfully'
    else
      flash.now[:alert] = @user.errors.full_messages.join(', ')
      render :show, status: :unprocessable_content
    end
  end

  private

  def update_user_with_preferences
    # Update basic user attributes
    @user.name = user_params[:name] if user_params[:name].present?

    # Merge preference updates
    if preference_params.present?
      current_prefs = @user.preferences || {}
      @user.preferences = current_prefs.merge(preference_params.to_h)
    end

    @user.save
  end

  def user_params
    params.require(:user).permit(:name)
  end

  def preference_params
    params.require(:user).permit(
      :default_model,
      :default_director_model,
      :default_chat_type,
      :parallel_models_preset
    )
  rescue ActionController::ParameterMissing
    {}
  end
end
