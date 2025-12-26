# frozen_string_literal: true

class PromptVersion < ApplicationRecord
  belongs_to :agent
  belongs_to :changed_by_agent, class_name: 'Agent', optional: true
  belongs_to :tool_run, optional: true

  validates :prompt_text, presence: true
  validates :version, presence: true, uniqueness: { scope: :agent_id }

  scope :chronological, -> { order(version: :asc) }
  scope :reverse_chronological, -> { order(version: :desc) }

  # Get diff from previous version
  def diff_from_previous
    previous = agent.prompt_versions.where('version < ?', version).order(version: :desc).first
    return nil unless previous

    # Simple diff - in production you'd use a proper diff library
    {
      previous_version: previous.version,
      previous_text: previous.prompt_text,
      current_text: prompt_text,
      changed_by: changed_by_agent&.name,
      reason: change_reason
    }
  end
end
