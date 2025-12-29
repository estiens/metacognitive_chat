# frozen_string_literal: true

# ServiceResult - A standardized result object for service operations
#
# Provides a clean pattern for returning success/failure from services,
# replacing brittle hash-based returns with explicit result types.
#
# Usage:
#   # Success case
#   ServiceResult.success(user_message: msg, response: content)
#
#   # Failure case
#   ServiceResult.failure('Rate limited', retry_after: 30)
#
#   # Handling results
#   if result.success?
#     render json: result.value
#   else
#     render json: { error: result.error }, status: :unprocessable_content
#   end
#
class ServiceResult
  attr_reader :value, :error, :metadata

  def initialize(success:, value: nil, error: nil, metadata: {})
    @success = success
    @value = value
    @error = error
    @metadata = metadata
  end

  def self.success(value, metadata = {})
    new(success: true, value: value, metadata: metadata)
  end

  def self.failure(error, metadata = {})
    new(success: false, error: error, metadata: metadata)
  end

  def success?
    @success
  end

  def failure?
    !@success
  end

  # Allow hash-like access for backward compatibility during migration
  def [](key)
    case key
    when :success
      @success
    when :error
      @error
    else
      @value.is_a?(Hash) ? @value[key] : nil
    end
  end

  # Convert to hash for JSON serialization
  def to_h
    if success?
      { success: true, **(@value.is_a?(Hash) ? @value : { value: @value }), **metadata }
    else
      { success: false, error: @error, **metadata }
    end
  end
end
