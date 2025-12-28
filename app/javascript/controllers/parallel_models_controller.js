import { Controller } from "@hotwired/stimulus"

// Handles custom model selection for parallel chat
export default class extends Controller {
  static targets = ["presetSelect", "customSection", "modelSelect", "promptOverrides"]

  connect() {
    this.toggleCustomSection()
  }

  presetChanged() {
    this.toggleCustomSection()
    this.updatePromptOverrides()
  }

  modelChanged() {
    this.updatePromptOverrides()
  }

  toggleCustomSection() {
    if (!this.hasPresetSelectTarget || !this.hasCustomSectionTarget) return

    const isCustom = this.presetSelectTarget.value === 'custom'
    this.customSectionTarget.classList.toggle('hidden', !isCustom)

    // Toggle required attribute on first two selects
    if (this.hasModelSelectTarget) {
      this.modelSelectTargets.forEach((select, i) => {
        select.required = isCustom && i < 2
      })
    }
  }

  updatePromptOverrides() {
    if (!this.hasPromptOverridesTarget) return

    const models = this.getSelectedModels()
    if (models.length === 0) {
      this.promptOverridesTarget.innerHTML = '<p class="text-xs text-base-content/50">Select models above to configure per-model prompts</p>'
      return
    }

    this.promptOverridesTarget.innerHTML = models.map((model, i) => `
      <div class="form-control">
        <label class="label py-1">
          <span class="label-text text-xs">${this.escapeHtml(model.label)}</span>
        </label>
        <textarea name="conversation[parallel_model_prompts][${this.escapeHtml(model.id)}]"
                  class="textarea textarea-bordered textarea-sm w-full"
                  rows="2"
                  placeholder="Leave blank to use shared system prompt"></textarea>
      </div>
    `).join('')
  }

  getSelectedModels() {
    const preset = this.hasPresetSelectTarget ? this.presetSelectTarget.value : null

    if (preset === 'custom' && this.hasModelSelectTarget) {
      // Get custom selected models
      const models = []
      this.modelSelectTargets.forEach(select => {
        if (select.value) {
          const label = select.options[select.selectedIndex]?.text || select.value.split('/').pop()
          models.push({ id: select.value, label: label })
        }
      })
      return models
    }

    // Return preset models (these are populated from data attribute if needed)
    return []
  }

  escapeHtml(text) {
    const div = document.createElement('div')
    div.textContent = text
    return div.innerHTML
  }
}
