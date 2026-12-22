# frozen_string_literal: true

# What another ATOM does at boot (UIRA-063, UIRA-064): registers a RailsAdmin action from a
# lib/root_actions file, and RailsAdmin configuration through the public hook.
Rails.application.config.after_initialize do
  require Rails.root.join('lib/root_actions/other_atom_probe').to_s
  ThecoreUiRailsAdmin.configure_rails_admin { |config| config.label_methods << :other_atom_label }
end
