# frozen_string_literal: true

class MetaAnalysis < ApplicationRecord
  belongs_to :message
  belongs_to :meta_loop

  validates :analysis_type, presence: true

  after_initialize :set_defaults, if: :new_record?

  scope :unapplied, -> { where(applied: false) }
  scope :applied, -> { where(applied: true) }
  scope :by_type, ->(type) { where(analysis_type: type) }

  def set_defaults
    self.applied = false if applied.nil?
    self.result ||= {}
  end

  def apply!
    update!(applied: true)
  end
end
