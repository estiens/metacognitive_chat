# frozen_string_literal: true

class UsageLog < ApplicationRecord
  belongs_to :conversation
end
