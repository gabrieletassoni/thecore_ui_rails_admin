# frozen_string_literal: true

# A root action as another ATOM registers it: a file under lib/root_actions required from its
# after_initialize (the shape thecore_generators' thecore:root_action writes). Hidden; UIRA-063 checks
# it is registered again after a development code reload.
RailsAdmin::Config::Actions.add_action 'other_atom_probe', :base, :root do
  visible false
end
